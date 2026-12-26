use axum::{
    Router,
    body::{Body, Bytes},
    extract::Path,
    http::{HeaderMap, Request, StatusCode, header::CONTENT_TYPE},
    response::IntoResponse,
    routing::{head, put},
};
use base64::{
    Engine as _,
    engine::general_purpose::{STANDARD, URL_SAFE_NO_PAD},
};
use hmac::{Hmac, Mac};
use hospital_chat_server::{
    build_router,
    config::AppConfig,
    infra::{ClamAvClient, InfraContext, MinioClient},
    state::{AppState, SecurityContext},
    store::MemoryStore,
};
use http_body_util::BodyExt;
use sha2::{Digest, Sha256};
use shared_protocol::auth::{AuthResponse, DeviceRegistration, LoginRequest};
use std::collections::HashMap;
use std::sync::Arc;
use tokio::io::{AsyncReadExt, AsyncWriteExt};
use tokio::net::TcpListener;
use tokio::sync::RwLock;
use tower::ServiceExt;
use uuid::Uuid;

fn sign_webhook_jwt(api_key: &str, api_secret: &str, raw_body: &[u8]) -> String {
    type HmacSha256 = Hmac<Sha256>;
    let header = URL_SAFE_NO_PAD.encode(br#"{"alg":"HS256","typ":"JWT"}"#);
    let body_sha = STANDARD.encode(Sha256::digest(raw_body));
    let claims = serde_json::json!({
        "iss": api_key,
        "exp": chrono::Utc::now().timestamp() + 300,
        "sha256": body_sha,
    });
    let payload = URL_SAFE_NO_PAD.encode(serde_json::to_vec(&claims).unwrap());
    let signing_input = format!("{header}.{payload}");
    let mut mac = HmacSha256::new_from_slice(api_secret.as_bytes()).unwrap();
    mac.update(signing_input.as_bytes());
    let sig = URL_SAFE_NO_PAD.encode(mac.finalize().into_bytes());
    format!("{signing_input}.{sig}")
}

async fn json_call(
    app: &axum::Router,
    method: &str,
    uri: &str,
    token: Option<&str>,
    body: Option<serde_json::Value>,
) -> (StatusCode, serde_json::Value) {
    let mut builder = Request::builder().method(method).uri(uri);
    if let Some(tok) = token {
        builder = builder.header("authorization", format!("Bearer {tok}"));
    }
    let req_body = if let Some(b) = body {
        builder = builder.header("content-type", "application/json");
        Body::from(serde_json::to_vec(&b).unwrap())
    } else {
        Body::empty()
    };
    let resp = app
        .clone()
        .oneshot(builder.body(req_body).unwrap())
        .await
        .unwrap();
    let status = resp.status();
    let bytes = resp.into_body().collect().await.unwrap().to_bytes();
    let json = if bytes.is_empty() {
        serde_json::Value::Null
    } else {
        serde_json::from_slice(&bytes).unwrap_or(serde_json::Value::Null)
    };
    (status, json)
}

type MockBucketStore = Arc<RwLock<HashMap<String, (String, Vec<u8>)>>>;

async fn spawn_mock_minio() -> (String, tokio::task::JoinHandle<()>) {
    let store: MockBucketStore = Arc::default();
    let s_put = store.clone();
    let s_get = store.clone();
    let s_del = store.clone();

    let app = Router::new()
        .route("/{bucket}", head(|| async { StatusCode::OK }).put(|| async { StatusCode::OK }))
        .route(
            "/{bucket}/{*key}",
            put(move |Path((_b, key)): Path<(String, String)>, headers: HeaderMap, body: Bytes| {
                let s = s_put.clone();
                async move {
                    let ct = headers
                        .get(CONTENT_TYPE)
                        .and_then(|v| v.to_str().ok())
                        .unwrap_or("application/octet-stream")
                        .to_string();
                    s.write().await.insert(key, (ct, body.to_vec()));
                    StatusCode::OK
                }
            })
            .get(move |Path((_b, key)): Path<(String, String)>| {
                let s = s_get.clone();
                async move {
                    match s.read().await.get(&key).cloned() {
                        Some((ct, data)) => {
                            (StatusCode::OK, [(CONTENT_TYPE, ct)], data).into_response()
                        }
                        None => StatusCode::NOT_FOUND.into_response(),
                    }
                }
            })
            .delete(move |Path((_b, key)): Path<(String, String)>| {
                let s = s_del.clone();
                async move {
                    s.write().await.remove(&key);
                    StatusCode::NO_CONTENT
                }
            }),
        );

    let listener = TcpListener::bind("127.0.0.1:0").await.unwrap();
    let addr = format!("http://{}", listener.local_addr().unwrap());
    let task = tokio::spawn(async move {
        let _ = axum::serve(listener, app).await;
    });
    (addr, task)
}

async fn spawn_mock_clamd() -> String {
    let listener = TcpListener::bind("127.0.0.1:0").await.unwrap();
    let addr = listener.local_addr().unwrap().to_string();
    tokio::spawn(async move {
        loop {
            let Ok((mut sock, _)) = listener.accept().await else {
                break;
            };
            tokio::spawn(async move {
                let mut cmd = Vec::new();
                let mut b = [0u8; 1];
                while sock.read(&mut b).await.unwrap_or(0) == 1 {
                    if b[0] == 0 {
                        break;
                    }
                    cmd.push(b[0]);
                }
                if cmd == b"zPING" {
                    let _ = sock.write_all(b"PONG\0").await;
                } else if cmd == b"zINSTREAM" {
                    let mut data = Vec::new();
                    loop {
                        let mut len_buf = [0u8; 4];
                        if sock.read_exact(&mut len_buf).await.is_err() {
                            break;
                        }
                        let len = u32::from_be_bytes(len_buf) as usize;
                        if len == 0 {
                            break;
                        }
                        let mut chunk = vec![0u8; len];
                        if sock.read_exact(&mut chunk).await.is_err() {
                            break;
                        }
                        data.extend_from_slice(&chunk);
                    }
                    if data.windows(5).any(|w| w == b"EICAR") {
                        let _ = sock
                            .write_all(b"stream: Eicar-Test-Signature FOUND\0")
                            .await;
                    } else {
                        let _ = sock.write_all(b"stream: OK\0").await;
                    }
                }
            });
        }
    });
    addr
}

#[tokio::test]
async fn minio_clamav_turn_call_history_health_and_rate_limit_flow() {
    let (minio_url, minio_task) = spawn_mock_minio().await;
    let clamav_addr = spawn_mock_clamd().await;

    let minio = Arc::new(
        MinioClient::new(&minio_url, "test", "secret", "hospital-media", "us-east-1").unwrap(),
    );
    let clamav = Arc::new(ClamAvClient::new(&clamav_addr, true));

    let config = AppConfig {
        minio_endpoint: Some(minio_url),
        minio_access_key: Some("test".to_string()),
        minio_secret_key: Some("secret".to_string()),
        clamav_addr: Some(clamav_addr),
        clamav_required: true,
        livekit_url: Some("wss://chat.bvdkkh.local/livekit".to_string()),
        livekit_api_key: Some("lkkey".to_string()),
        livekit_api_secret: Some("lksecret_32_bytes_minimum_length_123".to_string()),
        turn_url: Some("turn:chat.bvdkkh.local:3478".to_string()),
        turn_shared_secret: Some("turn_secret_test".to_string()),
        ..AppConfig::default()
    };
    let security = SecurityContext::from_config(&config).unwrap();
    let mem = MemoryStore::new();
    mem.seed_dev_defaults(&security.envelope).await.unwrap();
    let mut infra = InfraContext::empty();
    infra.minio = Some(minio);
    infra.clamav = Some(clamav);
    let app = build_router(AppState::new_memory(config, mem, security).with_infra(infra));

    // 1. Health reports all components
    let (st, health) = json_call(&app, "GET", "/api/v1/health", None, None).await;
    assert_eq!(st, StatusCode::OK);
    assert_eq!(health["components"]["database"], "memory");
    assert_eq!(health["components"]["minio"], "ok");
    assert_eq!(health["components"]["clamav"], "ok");
    assert_eq!(health["components"]["livekit"], "configured");
    assert_eq!(health["components"]["coturn"], "configured");
    assert_eq!(health["components"]["valkey"], "not_configured");

    // 2. Login admin
    let (st, auth_json) = json_call(
        &app,
        "POST",
        "/api/v1/auth/login",
        None,
        Some(
            serde_json::to_value(LoginRequest {
                employee_code: "ADMIN001".to_string(),
                password: "Admin#2026!".to_string(),
                totp_code: None,
                device: DeviceRegistration {
                    device_id: Uuid::now_v7(),
                    machine_name: "IT-TEST".to_string(),
                    os_platform: "windows".to_string(),
                    app_version: "0.1.0".to_string(),
                },
            })
            .unwrap(),
        ),
    )
    .await;
    assert_eq!(st, StatusCode::OK);
    let admin: AuthResponse = serde_json::from_value(auth_json).unwrap();

    // 3. Avatar upload goes to MinIO & ClamAV blocks infected PNG
    let clean_png = vec![0x89, b'P', b'N', b'G', 0x0D, 0x0A, 0x1A, 0x0A, 1, 2, 3, 4];
    let (st, meta) = json_call(
        &app,
        "PUT",
        "/api/v1/users/me/avatar",
        Some(&admin.access_token),
        Some(serde_json::json!({
            "filename": "me.png",
            "content_base64": STANDARD.encode(&clean_png)
        })),
    )
    .await;
    assert_eq!(st, StatusCode::OK);
    assert_eq!(meta["avatar_version"], 1);

    let (st, fetched) = json_call(
        &app,
        "GET",
        &format!("/api/v1/users/{}/avatar", admin.user_id),
        Some(&admin.access_token),
        None,
    )
    .await;
    assert_eq!(st, StatusCode::OK);
    assert_eq!(fetched["content_base64"], STANDARD.encode(&clean_png));

    let mut infected_png = vec![0x89, b'P', b'N', b'G', 0x0D, 0x0A, 0x1A, 0x0A];
    infected_png.extend_from_slice(b"EICAR");
    let (inf_st, _) = json_call(
        &app,
        "PUT",
        "/api/v1/users/me/avatar",
        Some(&admin.access_token),
        Some(serde_json::json!({
            "filename": "bad.png",
            "content_base64": STANDARD.encode(&infected_png)
        })),
    )
    .await;
    assert_eq!(inf_st, StatusCode::BAD_REQUEST);

    // 4. Media init -> upload (MinIO) -> download -> SHA-256 dedup
    let pdf_bytes = b"%PDF-1.7\nKet qua xet nghiem mau".to_vec();
    let pdf_sha = hex::encode(Sha256::digest(&pdf_bytes));
    let (st, init_json) = json_call(
        &app,
        "POST",
        "/api/v1/media/init",
        Some(&admin.access_token),
        Some(serde_json::json!({
            "filename": "xetnghiem.pdf",
            "size_bytes": pdf_bytes.len(),
            "sha256": pdf_sha,
            "header_base64": STANDARD.encode(&pdf_bytes[..16])
        })),
    )
    .await;
    assert_eq!(st, StatusCode::OK);
    assert_eq!(init_json["deduplicated"], false);
    let att_id = init_json["attachment_id"].as_str().unwrap();

    let (st, up_json) = json_call(
        &app,
        "PUT",
        &format!("/api/v1/media/{att_id}/upload"),
        Some(&admin.access_token),
        Some(serde_json::json!({
            "content_base64": STANDARD.encode(&pdf_bytes)
        })),
    )
    .await;
    assert_eq!(st, StatusCode::OK);
    assert_eq!(up_json["storage"], "minio");
    assert_eq!(up_json["scan_status"], "clean");

    let (st, dl_json) = json_call(
        &app,
        "GET",
        &format!("/api/v1/media/{att_id}/download"),
        Some(&admin.access_token),
        None,
    )
    .await;
    assert_eq!(st, StatusCode::OK);
    assert_eq!(dl_json["content_base64"], STANDARD.encode(&pdf_bytes));

    // Second init with same SHA-256 must NOT pre-link before possession proof
    let (st, dedup_init) = json_call(
        &app,
        "POST",
        "/api/v1/media/init",
        Some(&admin.access_token),
        Some(serde_json::json!({
            "filename": "copy.pdf",
            "size_bytes": pdf_bytes.len(),
            "sha256": pdf_sha,
            "header_base64": STANDARD.encode(&pdf_bytes[..16])
        })),
    )
    .await;
    assert_eq!(st, StatusCode::OK);
    assert_eq!(dedup_init["deduplicated"], false);
    assert_eq!(dedup_init["scan_status"], "pending");
    let copy_att_id = dedup_init["attachment_id"].as_str().unwrap();

    // Download before uploading bytes must NOT leak the existing object
    let (pre_dl_st, _) = json_call(
        &app,
        "GET",
        &format!("/api/v1/media/{copy_att_id}/download"),
        Some(&admin.access_token),
        None,
    )
    .await;
    assert_eq!(pre_dl_st, StatusCode::NOT_FOUND);

    // After uploading verified bytes, server deduplicates to the existing object_key
    let (dedup_up_st, dedup_up_json) = json_call(
        &app,
        "PUT",
        &format!("/api/v1/media/{copy_att_id}/upload"),
        Some(&admin.access_token),
        Some(serde_json::json!({
            "content_base64": STANDARD.encode(&pdf_bytes)
        })),
    )
    .await;
    assert_eq!(dedup_up_st, StatusCode::OK);
    assert_eq!(dedup_up_json["object_key"], up_json["object_key"]);
    assert_eq!(dedup_up_json["scan_status"], "clean");

    // 5. Call token returns TURN ICE servers, logs call session & webhook updates status
    let (_, convs) = json_call(
        &app,
        "GET",
        "/api/v1/conversations",
        Some(&admin.access_token),
        None,
    )
    .await;
    let conv_id = convs[0]["id"].as_str().unwrap();
    let (st, call_json) = json_call(
        &app,
        "POST",
        "/api/v1/calls/token",
        Some(&admin.access_token),
        Some(serde_json::json!({
            "conversation_id": conv_id,
            "media_type": "video"
        })),
    )
    .await;
    assert_eq!(st, StatusCode::OK);
    assert!(!call_json["ice_servers"].as_array().unwrap().is_empty());
    let room_name = call_json["room_name"].as_str().unwrap();

    // Non-member call token must be rejected (IDOR guard)
    let (idor_st, _) = json_call(
        &app,
        "POST",
        "/api/v1/calls/token",
        Some(&admin.access_token),
        Some(serde_json::json!({
            "conversation_id": Uuid::now_v7(),
            "media_type": "video"
        })),
    )
    .await;
    assert_eq!(idor_st, StatusCode::FORBIDDEN);

    let webhook_body = serde_json::json!({
        "event": "room_finished",
        "room": { "name": room_name }
    });
    let webhook_bytes = serde_json::to_vec(&webhook_body).unwrap();

    // Unsigned webhook must be rejected with 401
    let (unsigned_st, _) = json_call(
        &app,
        "POST",
        "/api/v1/calls/livekit-webhook",
        None,
        Some(webhook_body.clone()),
    )
    .await;
    assert_eq!(unsigned_st, StatusCode::UNAUTHORIZED);

    // Validly signed LiveKit webhook succeeds
    let webhook_jwt =
        sign_webhook_jwt("lkkey", "lksecret_32_bytes_minimum_length_123", &webhook_bytes);
    let resp = app
        .clone()
        .oneshot(
            Request::builder()
                .method("POST")
                .uri("/api/v1/calls/livekit-webhook")
                .header("authorization", format!("Bearer {webhook_jwt}"))
                .header("content-type", "application/json")
                .body(Body::from(webhook_bytes))
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(resp.status(), StatusCode::OK);

    let (st, hist) = json_call(
        &app,
        "GET",
        "/api/v1/calls/history",
        Some(&admin.access_token),
        None,
    )
    .await;
    assert_eq!(st, StatusCode::OK);
    assert_eq!(hist[0]["status"], "ended");

    // 6. Auth rate limiting: 10 bad attempts -> 11th returns 429
    for i in 0..10 {
        let (bad_st, _) = json_call(
            &app,
            "POST",
            "/api/v1/auth/login",
            None,
            Some(serde_json::json!({
                "employee_code": "LOCKME01",
                "password": format!("wrong-{i}"),
                "totp_code": null,
                "device": {
                    "device_id": Uuid::now_v7(),
                    "machine_name": "TEST",
                    "os_platform": "windows",
                    "app_version": "0.1.0"
                }
            })),
        )
        .await;
        assert_eq!(bad_st, StatusCode::UNAUTHORIZED);
    }
    let (rl_st, _) = json_call(
        &app,
        "POST",
        "/api/v1/auth/login",
        None,
        Some(serde_json::json!({
            "employee_code": "LOCKME01",
            "password": "still-wrong",
            "totp_code": null,
            "device": {
                "device_id": Uuid::now_v7(),
                "machine_name": "TEST",
                "os_platform": "windows",
                "app_version": "0.1.0"
            }
        })),
    )
    .await;
    assert_eq!(rl_st, StatusCode::TOO_MANY_REQUESTS);

    minio_task.abort();
}

#[tokio::test]
async fn profile_password_update_and_cross_member_media_download() {
    let config = AppConfig::default();
    let security = SecurityContext::from_config(&config).unwrap();
    let mem = MemoryStore::new();
    mem.seed_dev_defaults(&security.envelope).await.unwrap();
    let app = build_router(AppState::new_memory(config, mem, security));

    let dev_id = Uuid::now_v7();
    let (_, auth_json) = json_call(
        &app,
        "POST",
        "/api/v1/auth/login",
        None,
        Some(serde_json::json!({
            "employee_code": "ADMIN001",
            "password": "Admin#2026!",
            "totp_code": null,
            "device": {
                "device_id": dev_id,
                "machine_name": "IT",
                "os_platform": "windows",
                "app_version": "0.1.0"
            }
        })),
    )
    .await;
    let admin: AuthResponse = serde_json::from_value(auth_json).unwrap();

    // Update personal profile
    let (st, prof) = json_call(
        &app,
        "PUT",
        "/api/v1/users/me/profile",
        Some(&admin.access_token),
        Some(serde_json::json!({
            "full_name": "ThS. Nguyễn Hải",
            "title": "Phó trưởng phòng CNTT"
        })),
    )
    .await;
    assert_eq!(st, StatusCode::OK);
    assert_eq!(prof["full_name"], "ThS. Nguyễn Hải");
    assert_eq!(prof["title"], "Phó trưởng phòng CNTT");

    // Wrong current password rejected
    let (bad_pw, _) = json_call(
        &app,
        "PUT",
        "/api/v1/users/me/password",
        Some(&admin.access_token),
        Some(serde_json::json!({
            "current_password": "WrongPassword!",
            "new_password": "NewPassword#2026!"
        })),
    )
    .await;
    assert_eq!(bad_pw, StatusCode::UNAUTHORIZED);

    // Change password succeeds & new password logs in
    let (ok_pw, _) = json_call(
        &app,
        "PUT",
        "/api/v1/users/me/password",
        Some(&admin.access_token),
        Some(serde_json::json!({
            "current_password": "Admin#2026!",
            "new_password": "NewPassword#2026!"
        })),
    )
    .await;
    assert_eq!(ok_pw, StatusCode::OK);

    let (login_new, _) = json_call(
        &app,
        "POST",
        "/api/v1/auth/login",
        None,
        Some(serde_json::json!({
            "employee_code": "ADMIN001",
            "password": "NewPassword#2026!",
            "totp_code": null,
            "device": {
                "device_id": dev_id,
                "machine_name": "IT",
                "os_platform": "windows",
                "app_version": "0.1.0"
            }
        })),
    )
    .await;
    assert_eq!(login_new, StatusCode::OK);

    // Provision a second user (non-admin) in same department and activate
    let (_, depts) = json_call(
        &app,
        "GET",
        "/api/v1/org/departments",
        Some(&admin.access_token),
        None,
    )
    .await;
    let dept_id = depts[0]["id"].as_str().unwrap();
    let (_, prov) = json_call(
        &app,
        "POST",
        "/api/v1/admin/users",
        Some(&admin.access_token),
        Some(serde_json::json!({
            "employee_code": "BS9001",
            "full_name": "BS. Trần An",
            "title": "Bác sĩ",
            "department_id": dept_id,
            "role": "doctor"
        })),
    )
    .await;
    let act_code = prov["activation_code"].as_str().unwrap();
    let (_, doc_auth) = json_call(
        &app,
        "POST",
        "/api/v1/auth/activate",
        None,
        Some(serde_json::json!({
            "employee_code": "BS9001",
            "activation_code": act_code,
            "new_password": "DocPassword#123",
            "device": {
                "device_id": Uuid::now_v7(),
                "machine_name": "WARD",
                "os_platform": "windows",
                "app_version": "0.1.0"
            }
        })),
    )
    .await;
    let doc: AuthResponse = serde_json::from_value(doc_auth).unwrap();

    // Admin creates a group with doctor and sends a WAV voice attachment + TXT note
    let (_, conv) = json_call(
        &app,
        "POST",
        "/api/v1/conversations",
        Some(&admin.access_token),
        Some(serde_json::json!({
            "conv_type": "group",
            "title": "Nhóm media test",
            "member_ids": [doc.user_id],
            "department_id": null,
            "is_e2ee": false
        })),
    )
    .await;
    let conv_id = conv["id"].as_str().unwrap();

    let mut wav_bytes = b"RIFF\x24\x00\x00\x00WAVEfmt ".to_vec();
    wav_bytes.extend_from_slice(&[0u8; 28]);
    let wav_sha = hex::encode(Sha256::digest(&wav_bytes));
    let (st, init_wav) = json_call(
        &app,
        "POST",
        "/api/v1/media/init",
        Some(&admin.access_token),
        Some(serde_json::json!({
            "filename": "note.wav",
            "size_bytes": wav_bytes.len(),
            "sha256": wav_sha,
            "header_base64": STANDARD.encode(&wav_bytes[..16])
        })),
    )
    .await;
    assert_eq!(st, StatusCode::OK);
    let wav_att_id = init_wav["attachment_id"].as_str().unwrap();

    let (st, _) = json_call(
        &app,
        "PUT",
        &format!("/api/v1/media/{wav_att_id}/upload"),
        Some(&admin.access_token),
        Some(serde_json::json!({
            "content_base64": STANDARD.encode(&wav_bytes)
        })),
    )
    .await;
    assert_eq!(st, StatusCode::OK);

    // Before sending message, doctor cannot download
    let (pre_dl, _) = json_call(
        &app,
        "GET",
        &format!("/api/v1/media/{wav_att_id}/download"),
        Some(&doc.access_token),
        None,
    )
    .await;
    assert_eq!(pre_dl, StatusCode::FORBIDDEN);

    // Send voice message linking attachment_id
    let (st, _) = json_call(
        &app,
        "POST",
        &format!("/api/v1/conversations/{conv_id}/messages"),
        Some(&admin.access_token),
        Some(serde_json::json!({
            "client_msg_id": Uuid::now_v7(),
            "kind": "voice",
            "body": serde_json::json!({
                "attachment_id": wav_att_id,
                "file_name": "note.wav",
                "mime_type": "audio/wav",
                "size_bytes": wav_bytes.len(),
                "sha256": wav_sha,
                "duration_seconds": 3
            }).to_string(),
            "reply_to_id": null,
            "is_urgent": false
        })),
    )
    .await;
    assert_eq!(st, StatusCode::OK);

    // After sending message, doctor in same room CAN download
    let (post_dl, dl_body) = json_call(
        &app,
        "GET",
        &format!("/api/v1/media/{wav_att_id}/download"),
        Some(&doc.access_token),
        None,
    )
    .await;
    assert_eq!(post_dl, StatusCode::OK);
    assert_eq!(dl_body["content_base64"], STANDARD.encode(&wav_bytes));

    // Also verify txt & mp3 magic-byte validation
    let txt = b"Ghi chu ca truc noi bo".to_vec();
    let (txt_st, _) = json_call(
        &app,
        "POST",
        "/api/v1/media/init",
        Some(&admin.access_token),
        Some(serde_json::json!({
            "filename": "note.txt",
            "size_bytes": txt.len(),
            "sha256": hex::encode(Sha256::digest(&txt)),
            "header_base64": STANDARD.encode(&txt)
        })),
    )
    .await;
    assert_eq!(txt_st, StatusCode::OK);

    let mp3 = b"ID3\x04\x00\x00\x00\x00\x00\x00frame".to_vec();
    let (mp3_st, _) = json_call(
        &app,
        "POST",
        "/api/v1/media/init",
        Some(&admin.access_token),
        Some(serde_json::json!({
            "filename": "clip.mp3",
            "size_bytes": mp3.len(),
            "sha256": hex::encode(Sha256::digest(&mp3)),
            "header_base64": STANDARD.encode(&mp3)
        })),
    )
    .await;
    assert_eq!(mp3_st, StatusCode::OK);
}

#[tokio::test]
async fn shared_device_refresh_rotates_for_latest_user_and_rejects_reuse() {
    let config = AppConfig::default();
    let security = SecurityContext::from_config(&config).unwrap();
    let mem = MemoryStore::new();
    mem.seed_dev_defaults(&security.envelope).await.unwrap();
    let app = build_router(AppState::new_memory(config, mem, security));

    let shared_device_id = Uuid::now_v7();

    // User A logs in on shared PC
    let (st_a, auth_a_json) = json_call(
        &app,
        "POST",
        "/api/v1/auth/login",
        None,
        Some(serde_json::json!({
            "employee_code": "ADMIN001",
            "password": "Admin#2026!",
            "totp_code": null,
            "device": {
                "device_id": shared_device_id,
                "machine_name": "SHARED-PC",
                "os_platform": "windows",
                "app_version": "0.1.0"
            }
        })),
    )
    .await;
    assert_eq!(st_a, StatusCode::OK);
    let auth_a: AuthResponse = serde_json::from_value(auth_a_json).unwrap();

    // Admin provisions User B
    let (_, depts) = json_call(
        &app,
        "GET",
        "/api/v1/org/departments",
        Some(&auth_a.access_token),
        None,
    )
    .await;
    let dept_id = depts[0]["id"].as_str().unwrap();
    let (st_prov, prov) = json_call(
        &app,
        "POST",
        "/api/v1/admin/users",
        Some(&auth_a.access_token),
        Some(serde_json::json!({
            "employee_code": "BS9001",
            "full_name": "BS. Nguyen Shared",
            "title": "Bac si truc",
            "department_id": dept_id,
            "role": "doctor"
        })),
    )
    .await;
    assert_eq!(st_prov, StatusCode::OK);
    let activation_code = prov["activation_code"].as_str().unwrap();

    // User A logs out
    let (st_out, _) = json_call(
        &app,
        "POST",
        "/api/v1/auth/logout",
        Some(&auth_a.access_token),
        None,
    )
    .await;
    assert_eq!(st_out, StatusCode::OK);

    // User B activates & logs in on the SAME device_id
    let (st_b, auth_b_json) = json_call(
        &app,
        "POST",
        "/api/v1/auth/activate",
        None,
        Some(serde_json::json!({
            "employee_code": "BS9001",
            "activation_code": activation_code,
            "new_password": "Doctor#2026!",
            "device": {
                "device_id": shared_device_id,
                "machine_name": "SHARED-PC",
                "os_platform": "windows",
                "app_version": "0.1.0"
            }
        })),
    )
    .await;
    assert_eq!(st_b, StatusCode::OK);
    let auth_b: AuthResponse = serde_json::from_value(auth_b_json).unwrap();

    // Refresh for User B on shared_device_id must succeed and rotate token
    let (st_ref, ref_json) = json_call(
        &app,
        "POST",
        "/api/v1/auth/refresh",
        None,
        Some(serde_json::json!({
            "device_id": shared_device_id,
            "refresh_token": auth_b.refresh_token
        })),
    )
    .await;
    assert_eq!(st_ref, StatusCode::OK);
    let rotated: AuthResponse = serde_json::from_value(ref_json).unwrap();
    assert_eq!(rotated.employee_code, "BS9001");
    assert_ne!(rotated.refresh_token, auth_b.refresh_token);

    // Reusing User B's old refresh token must return 401
    let (st_reuse, _) = json_call(
        &app,
        "POST",
        "/api/v1/auth/refresh",
        None,
        Some(serde_json::json!({
            "device_id": shared_device_id,
            "refresh_token": auth_b.refresh_token
        })),
    )
    .await;
    assert_eq!(st_reuse, StatusCode::UNAUTHORIZED);
}

#[tokio::test]
async fn self_direct_message_is_rejected() {
    let config = AppConfig::default();
    let security = SecurityContext::from_config(&config).unwrap();
    let mem = MemoryStore::new();
    mem.seed_dev_defaults(&security.envelope).await.unwrap();
    let app = build_router(AppState::new_memory(config, mem, security));

    let (st_login, auth_json) = json_call(
        &app,
        "POST",
        "/api/v1/auth/login",
        None,
        Some(serde_json::json!({
            "employee_code": "ADMIN001",
            "password": "Admin#2026!",
            "totp_code": null,
            "device": {
                "device_id": Uuid::now_v7(),
                "machine_name": "IT-PC",
                "os_platform": "windows",
                "app_version": "0.1.0"
            }
        })),
    )
    .await;
    assert_eq!(st_login, StatusCode::OK);
    let admin: AuthResponse = serde_json::from_value(auth_json).unwrap();

    // Direct message to self must return 400
    let (st_self, _) = json_call(
        &app,
        "POST",
        "/api/v1/conversations",
        Some(&admin.access_token),
        Some(serde_json::json!({
            "conv_type": "direct",
            "title": "Self",
            "member_ids": [admin.user_id],
            "is_e2ee": false
        })),
    )
    .await;
    assert_eq!(st_self, StatusCode::BAD_REQUEST);

    // Direct message with empty members must return 400
    let (st_empty, _) = json_call(
        &app,
        "POST",
        "/api/v1/conversations",
        Some(&admin.access_token),
        Some(serde_json::json!({
            "conv_type": "direct",
            "title": "Empty",
            "member_ids": [],
            "is_e2ee": false
        })),
    )
    .await;
    assert_eq!(st_empty, StatusCode::BAD_REQUEST);

    // Secret E2EE with only self must return 400
    let (st_e2ee, _) = json_call(
        &app,
        "POST",
        "/api/v1/conversations",
        Some(&admin.access_token),
        Some(serde_json::json!({
            "conv_type": "secret_e2ee",
            "title": "Self E2EE",
            "member_ids": [admin.user_id],
            "is_e2ee": true
        })),
    )
    .await;
    assert_eq!(st_e2ee, StatusCode::BAD_REQUEST);
}

#[tokio::test]
async fn group_conversation_members_add_list_remove_and_direct_guard() {
    let config = AppConfig::default();
    let security = SecurityContext::from_config(&config).unwrap();
    let mem = MemoryStore::new();
    mem.seed_dev_defaults(&security.envelope).await.unwrap();
    let app = build_router(AppState::new_memory(config, mem, security));

    let (_, auth_json) = json_call(
        &app,
        "POST",
        "/api/v1/auth/login",
        None,
        Some(serde_json::json!({
            "employee_code": "ADMIN001",
            "password": "Admin#2026!",
            "totp_code": null,
            "device": {
                "device_id": Uuid::now_v7(),
                "machine_name": "IT",
                "os_platform": "windows",
                "app_version": "0.1.0"
            }
        })),
    )
    .await;
    let admin: AuthResponse = serde_json::from_value(auth_json).unwrap();
    let (_, depts) = json_call(
        &app,
        "GET",
        "/api/v1/org/departments",
        Some(&admin.access_token),
        None,
    )
    .await;
    let dept_id = depts[0]["id"].as_str().unwrap();

    // Provision 2 users
    let (_, p1) = json_call(
        &app,
        "POST",
        "/api/v1/admin/users",
        Some(&admin.access_token),
        Some(serde_json::json!({
            "employee_code": "GRP001",
            "full_name": "BS. One",
            "title": "Bac si",
            "department_id": dept_id,
            "role": "doctor"
        })),
    )
    .await;
    let (_, p2) = json_call(
        &app,
        "POST",
        "/api/v1/admin/users",
        Some(&admin.access_token),
        Some(serde_json::json!({
            "employee_code": "GRP002",
            "full_name": "BS. Two",
            "title": "Dieu duong",
            "department_id": dept_id,
            "role": "nurse"
        })),
    )
    .await;
    let u1 = p1["user_id"].as_str().unwrap();
    let u2 = p2["user_id"].as_str().unwrap();

    // Create group with u1 initially
    let (st, group) = json_call(
        &app,
        "POST",
        "/api/v1/conversations",
        Some(&admin.access_token),
        Some(serde_json::json!({
            "conv_type": "group",
            "title": "Hoi chan Cap cuu",
            "member_ids": [u1],
            "is_e2ee": false
        })),
    )
    .await;
    assert_eq!(st, StatusCode::OK);
    let gid = group["id"].as_str().unwrap();

    let (st, members) = json_call(
        &app,
        "GET",
        &format!("/api/v1/conversations/{gid}/members"),
        Some(&admin.access_token),
        None,
    )
    .await;
    assert_eq!(st, StatusCode::OK);
    assert_eq!(members.as_array().unwrap().len(), 2);

    // Add u2
    let (st, after_add) = json_call(
        &app,
        "POST",
        &format!("/api/v1/conversations/{gid}/members"),
        Some(&admin.access_token),
        Some(serde_json::json!({ "member_ids": [u2] })),
    )
    .await;
    assert_eq!(st, StatusCode::OK);
    assert_eq!(after_add.as_array().unwrap().len(), 3);

    // Remove u1
    let (st, after_rm) = json_call(
        &app,
        "DELETE",
        &format!("/api/v1/conversations/{gid}/members/{u1}"),
        Some(&admin.access_token),
        None,
    )
    .await;
    assert_eq!(st, StatusCode::OK);
    assert_eq!(after_rm.as_array().unwrap().len(), 2);

    // Direct chat rejects adding members
    let (st, dm) = json_call(
        &app,
        "POST",
        "/api/v1/conversations",
        Some(&admin.access_token),
        Some(serde_json::json!({
            "conv_type": "direct",
            "title": "BS. One",
            "member_ids": [u1],
            "is_e2ee": false
        })),
    )
    .await;
    assert_eq!(st, StatusCode::OK);
    let dmid = dm["id"].as_str().unwrap();
    let (st_dm_add, _) = json_call(
        &app,
        "POST",
        &format!("/api/v1/conversations/{dmid}/members"),
        Some(&admin.access_token),
        Some(serde_json::json!({ "member_ids": [u2] })),
    )
    .await;
    assert_eq!(st_dm_add, StatusCode::BAD_REQUEST);
}

#[tokio::test]
async fn streaming_upload_download_urgent_ack_pagination_and_metrics() {
    let config = AppConfig::default();
    let security = SecurityContext::from_config(&config).unwrap();
    let mem = MemoryStore::new();
    mem.seed_dev_defaults(&security.envelope).await.unwrap();
    let app = build_router(AppState::new_memory(config, mem, security));

    let (_, admin_json) = json_call(
        &app,
        "POST",
        "/api/v1/auth/login",
        None,
        Some(serde_json::json!({
            "employee_code": "ADMIN001",
            "password": "Admin#2026!",
            "device": {
                "device_id": Uuid::now_v7(),
                "machine_name": "TEST-STREAM",
                "os_platform": "windows",
                "app_version": "0.3.0"
            }
        })),
    )
    .await;
    let admin: AuthResponse = serde_json::from_value(admin_json).unwrap();

    // 1. Raw binary upload & stream download
    let pdf = b"%PDF-1.7\nStreaming binary test content".to_vec();
    let sha = hex::encode(Sha256::digest(&pdf));
    let (st, init_json) = json_call(
        &app,
        "POST",
        "/api/v1/media/init",
        Some(&admin.access_token),
        Some(serde_json::json!({
            "filename": "stream.pdf",
            "size_bytes": pdf.len(),
            "sha256": sha,
            "header_base64": STANDARD.encode(&pdf[..16])
        })),
    )
    .await;
    assert_eq!(st, StatusCode::OK);
    let att_id = init_json["attachment_id"].as_str().unwrap();

    let raw_up = app
        .clone()
        .oneshot(
            Request::builder()
                .method("PUT")
                .uri(format!("/api/v1/media/{att_id}/upload-raw"))
                .header("authorization", format!("Bearer {}", admin.access_token))
                .header("content-type", "application/pdf")
                .body(Body::from(pdf.clone()))
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(raw_up.status(), StatusCode::OK);

    let stream_resp = app
        .clone()
        .oneshot(
            Request::builder()
                .method("GET")
                .uri(format!("/api/v1/media/{att_id}/stream"))
                .header("authorization", format!("Bearer {}", admin.access_token))
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(stream_resp.status(), StatusCode::OK);
    let streamed_bytes = stream_resp.into_body().collect().await.unwrap().to_bytes();
    assert_eq!(streamed_bytes.as_ref(), pdf.as_slice());

    // 2. before_seq_id pagination & urgent ack
    let (_, convs) = json_call(
        &app,
        "GET",
        "/api/v1/conversations",
        Some(&admin.access_token),
        None,
    )
    .await;
    let conv_id = convs[0]["id"].as_str().unwrap();
    let mut msg_ids = Vec::new();
    for i in 0..4 {
        let (ms, mj) = json_call(
            &app,
            "POST",
            &format!("/api/v1/conversations/{conv_id}/messages"),
            Some(&admin.access_token),
            Some(serde_json::json!({
                "client_msg_id": Uuid::now_v7(),
                "kind": if i == 3 { "urgent_alert" } else { "text" },
                "body": format!("Tin nhan so {i}"),
                "is_urgent": i == 3
            })),
        )
        .await;
        assert_eq!(ms, StatusCode::OK);
        msg_ids.push((mj["id"].as_str().unwrap().to_string(), mj["seq_id"].as_i64().unwrap()));
    }
    let last_seq = msg_ids.last().unwrap().1;
    let (pag_st, older) = json_call(
        &app,
        "GET",
        &format!("/api/v1/conversations/{conv_id}/messages?before_seq_id={last_seq}&limit=2"),
        Some(&admin.access_token),
        None,
    )
    .await;
    assert_eq!(pag_st, StatusCode::OK);
    assert_eq!(older.as_array().unwrap().len(), 2);

    let urgent_id = &msg_ids.last().unwrap().0;
    let (ack_st, _) = json_call(
        &app,
        "POST",
        &format!("/api/v1/conversations/{conv_id}/messages/{urgent_id}/ack"),
        Some(&admin.access_token),
        None,
    )
    .await;
    assert_eq!(ack_st, StatusCode::OK);
    let (acks_st, acks) = json_call(
        &app,
        "GET",
        &format!("/api/v1/conversations/{conv_id}/messages/{urgent_id}/acks"),
        Some(&admin.access_token),
        None,
    )
    .await;
    assert_eq!(acks_st, StatusCode::OK);
    assert_eq!(acks.as_array().unwrap().len(), 1);

    // 3. Admin metrics endpoint works
    let (met_st, met) = json_call(
        &app,
        "GET",
        "/api/v1/health/metrics",
        Some(&admin.access_token),
        None,
    )
    .await;
    assert_eq!(met_st, StatusCode::OK);
    assert!(met["uptime_seconds"].is_number());
    assert!(met["online_users"].is_number());
}
