use axum::{
    body::Body,
    http::{Request, StatusCode},
};
use base64::{
    Engine as _,
    engine::general_purpose::{STANDARD, URL_SAFE_NO_PAD},
};
use hmac::{Hmac, Mac};
use hospital_chat_server::{
    build_router,
    config::AppConfig,
    modules::gc::run_gc_once,
    state::{AppState, SecurityContext},
    store::bootstrap_postgres_if_empty,
};
use http_body_util::BodyExt;
use sha2::{Digest, Sha256};
use shared_protocol::auth::AuthResponse;
use sqlx::postgres::PgPoolOptions;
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

#[tokio::test]
async fn postgres_e2e_security_idempotency_and_audit_chain() {
    let Ok(database_url) = std::env::var("DATABASE_URL") else {
        eprintln!("SKIPPING postgres_e2e: DATABASE_URL is not set");
        return;
    };

    let pool = PgPoolOptions::new()
        .max_connections(10)
        .connect(&database_url)
        .await
        .expect("connect postgres");
    sqlx::migrate!("./migrations")
        .run(&pool)
        .await
        .expect("run migrations");

    let config = AppConfig {
        database_url: Some(database_url),
        livekit_url: Some("wss://chat.bvdkkh.local/livekit".to_string()),
        livekit_api_key: Some("pg-lk-key".to_string()),
        livekit_api_secret: Some("pg-lk-secret-32-bytes-minimum-key!".to_string()),
        ..AppConfig::default()
    };
    let security = SecurityContext::from_config(&config).expect("security context");
    bootstrap_postgres_if_empty(&pool, "Admin#2026!", &security.envelope)
        .await
        .expect("bootstrap empty postgres");

    let app_state = AppState::new_postgres(config, pool.clone(), security);
    let app = build_router(app_state.clone());

    // 1. Admin login
    let dev_id = Uuid::now_v7();
    let (st, login_json) = json_call(
        &app,
        "POST",
        "/api/v1/auth/login",
        None,
        Some(serde_json::json!({
            "employee_code": "ADMIN001",
            "password": "Admin#2026!",
            "device": {
                "device_id": dev_id,
                "machine_name": "PG-E2E",
                "os_platform": "linux",
                "app_version": "0.3.0"
            }
        })),
    )
    .await;
    assert_eq!(st, StatusCode::OK, "admin login failed: {login_json}");
    let admin: AuthResponse = serde_json::from_value(login_json).unwrap();

    // 2. Refresh token rotation
    let (ref_st, ref_json) = json_call(
        &app,
        "POST",
        "/api/v1/auth/refresh",
        None,
        Some(serde_json::json!({
            "device_id": dev_id,
            "refresh_token": admin.refresh_token
        })),
    )
    .await;
    assert_eq!(ref_st, StatusCode::OK);
    let refreshed: AuthResponse = serde_json::from_value(ref_json).unwrap();
    assert_ne!(refreshed.refresh_token, admin.refresh_token);

    // 3. Create group conversation & verify message idempotency (no seq gap / phantom id)
    let (_, convs) = json_call(
        &app,
        "GET",
        "/api/v1/conversations",
        Some(&refreshed.access_token),
        None,
    )
    .await;
    let conv_id = convs[0]["id"].as_str().unwrap();
    let client_msg_id = Uuid::now_v7();

    let (m1_st, m1) = json_call(
        &app,
        "POST",
        &format!("/api/v1/conversations/{conv_id}/messages"),
        Some(&refreshed.access_token),
        Some(serde_json::json!({
            "client_msg_id": client_msg_id,
            "kind": "text",
            "body": "Hội chẩn Postgres idempotency",
            "is_urgent": false
        })),
    )
    .await;
    assert_eq!(m1_st, StatusCode::OK);

    let (m2_st, m2) = json_call(
        &app,
        "POST",
        &format!("/api/v1/conversations/{conv_id}/messages"),
        Some(&refreshed.access_token),
        Some(serde_json::json!({
            "client_msg_id": client_msg_id,
            "kind": "text",
            "body": "Hội chẩn Postgres idempotency",
            "is_urgent": false
        })),
    )
    .await;
    assert_eq!(m2_st, StatusCode::OK);
    assert_eq!(m1["id"], m2["id"]);
    assert_eq!(m1["seq_id"], m2["seq_id"]);

    // 4. IDOR guards on Postgres branch (call token + reaction)
    let random_conv = Uuid::now_v7();
    let (call_idor_st, _) = json_call(
        &app,
        "POST",
        "/api/v1/calls/token",
        Some(&refreshed.access_token),
        Some(serde_json::json!({
            "conversation_id": random_conv,
            "media_type": "video"
        })),
    )
    .await;
    assert_eq!(call_idor_st, StatusCode::FORBIDDEN);

    let (react_idor_st, _) = json_call(
        &app,
        "POST",
        &format!("/api/v1/conversations/{random_conv}/messages/{}/reactions", m1["id"].as_str().unwrap()),
        Some(&refreshed.access_token),
        Some(serde_json::json!({ "reaction": "👍" })),
    )
    .await;
    assert_eq!(react_idor_st, StatusCode::FORBIDDEN);

    // 5. LiveKit webhook requires valid JWT signature
    let wb_bytes = serde_json::to_vec(&serde_json::json!({
        "event": "room_finished",
        "room": { "name": format!("conv-{conv_id}") }
    }))
    .unwrap();
    let (wb_bad, _) = json_call(
        &app,
        "POST",
        "/api/v1/calls/livekit-webhook",
        None,
        Some(serde_json::from_slice(&wb_bytes).unwrap()),
    )
    .await;
    assert_eq!(wb_bad, StatusCode::UNAUTHORIZED);

    let jwt = sign_webhook_jwt("pg-lk-key", "pg-lk-secret-32-bytes-minimum-key!", &wb_bytes);
    let wb_ok = app
        .clone()
        .oneshot(
            Request::builder()
                .method("POST")
                .uri("/api/v1/calls/livekit-webhook")
                .header("authorization", format!("Bearer {jwt}"))
                .header("content-type", "application/json")
                .body(Body::from(wb_bytes))
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(wb_ok.status(), StatusCode::OK);

    // 6. Paginated audit chain verification passes on Postgres
    let (ver_st, ver_json) = json_call(
        &app,
        "GET",
        "/api/v1/admin/audit-logs/verify",
        Some(&refreshed.access_token),
        None,
    )
    .await;
    assert_eq!(ver_st, StatusCode::OK);
    assert_eq!(ver_json["valid"], true, "audit chain invalid: {ver_json}");

    // 6b. Urgent ack & before_seq_id pagination & admin metrics on Postgres
    let msg_id = m1["id"].as_str().unwrap();
    let (ack_st, _) = json_call(
        &app,
        "POST",
        &format!("/api/v1/conversations/{conv_id}/messages/{msg_id}/ack"),
        Some(&refreshed.access_token),
        None,
    )
    .await;
    assert_eq!(ack_st, StatusCode::OK);
    let (acks_st, acks_json) = json_call(
        &app,
        "GET",
        &format!("/api/v1/conversations/{conv_id}/messages/{msg_id}/acks"),
        Some(&refreshed.access_token),
        None,
    )
    .await;
    assert_eq!(acks_st, StatusCode::OK);
    assert_eq!(acks_json.as_array().unwrap().len(), 1);

    let (met_st, met_json) = json_call(
        &app,
        "GET",
        "/api/v1/health/metrics",
        Some(&refreshed.access_token),
        None,
    )
    .await;
    assert_eq!(met_st, StatusCode::OK);
    assert!(met_json["db_pool_size"].as_u64().unwrap() >= 1);

    // 6c. Background GC removes stale pending attachments (>24h) and expired activation codes (>7d)
    let stale_att_id = Uuid::now_v7();
    let stale_act_id = Uuid::now_v7();
    sqlx::query(
        r#"
        INSERT INTO attachments (id, uploader_id, original_filename, mime_type, size_bytes, sha256, object_key, scan_status, created_at)
        VALUES ($1, $2, 'stale.png', 'image/png', 100, $3, $4, 'pending', NOW() - INTERVAL '25 hours')
        "#,
    )
    .bind(stale_att_id)
    .bind(admin.user_id)
    .bind("a".repeat(64))
    .bind(format!("attachments/{stale_att_id}/stale.png"))
    .execute(&pool)
    .await
    .expect("insert stale pending attachment");
    sqlx::query(
        r#"
        INSERT INTO activation_codes (id, user_id, code_hash, expires_at, created_by)
        VALUES ($1, $2, 'expiredhash', NOW() - INTERVAL '8 days', $2)
        "#,
    )
    .bind(stale_act_id)
    .bind(admin.user_id)
    .execute(&pool)
    .await
    .expect("insert expired activation code");

    let gc_stats = run_gc_once(&app_state).await;
    assert!(gc_stats.deleted_pending_attachments >= 1);
    assert!(gc_stats.deleted_expired_activations >= 1);

    // 7. Immediate revocation after logout blocks subsequent requests with old access token
    let (logout_st, _) = json_call(
        &app,
        "POST",
        "/api/v1/auth/logout",
        Some(&refreshed.access_token),
        None,
    )
    .await;
    assert_eq!(logout_st, StatusCode::OK);

    let (after_st, _) = json_call(
        &app,
        "GET",
        "/api/v1/auth/me",
        Some(&refreshed.access_token),
        None,
    )
    .await;
    assert_eq!(after_st, StatusCode::UNAUTHORIZED);
}
