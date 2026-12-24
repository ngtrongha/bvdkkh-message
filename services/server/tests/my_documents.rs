use axum::{
    body::Body,
    http::{Request, StatusCode},
};
use base64::{Engine as _, engine::general_purpose::STANDARD};
use hospital_chat_server::{
    build_router,
    config::AppConfig,
    state::{AppState, SecurityContext},
    store::MemoryStore,
};
use http_body_util::BodyExt;
use sha2::{Digest, Sha256};
use shared_protocol::auth::{
    ActivateAccountRequest, AuthResponse, DeviceRegistration, LoginRequest, ProvisionUserResponse,
    UserRole,
};
use shared_protocol::documents::DEFAULT_STORAGE_QUOTA_BYTES;
use tower::ServiceExt;
use uuid::Uuid;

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

async fn setup_app() -> (axum::Router, AuthResponse, Uuid) {
    let security = SecurityContext::from_config(&AppConfig::default()).unwrap();
    let mem = MemoryStore::new();
    mem.seed_dev_defaults(&security.envelope).await.unwrap();
    let state = AppState::new_memory(AppConfig::default(), mem, security);
    let app = build_router(state);

    let (st, body) = json_call(
        &app,
        "POST",
        "/api/v1/auth/login",
        None,
        Some(serde_json::to_value(LoginRequest {
            employee_code: "ADMIN001".to_string(),
            password: "Admin#2026!".to_string(),
            totp_code: None,
            device: DeviceRegistration {
                device_id: Uuid::now_v7(),
                machine_name: "ADMIN-PC".to_string(),
                os_platform: "windows".to_string(),
                app_version: "0.2.2".to_string(),
            },
        }).unwrap()),
    )
    .await;
    assert_eq!(st, StatusCode::OK, "admin login failed: {body}");
    let admin: AuthResponse = serde_json::from_value(body).unwrap();

    let (st, depts) = json_call(&app, "GET", "/api/v1/org/departments", Some(&admin.access_token), None).await;
    assert_eq!(st, StatusCode::OK);
    let dept_id: Uuid = serde_json::from_value(depts[0]["id"].clone()).unwrap();

    (app, admin, dept_id)
}

async fn provision_and_activate(
    app: &axum::Router,
    admin_token: &str,
    dept_id: Uuid,
    emp_code: &str,
    full_name: &str,
) -> AuthResponse {
    let (st, prov_json) = json_call(
        app,
        "POST",
        "/api/v1/admin/users",
        Some(admin_token),
        Some(serde_json::json!({
            "employee_code": emp_code,
            "full_name": full_name,
            "title": "Bác sĩ",
            "department_id": dept_id,
            "role": UserRole::Doctor,
        })),
    )
    .await;
    assert_eq!(st, StatusCode::OK, "provision failed: {prov_json}");
    let prov: ProvisionUserResponse = serde_json::from_value(prov_json).unwrap();

    let (st, act_json) = json_call(
        app,
        "POST",
        "/api/v1/auth/activate",
        None,
        Some(serde_json::to_value(ActivateAccountRequest {
            employee_code: emp_code.to_string(),
            activation_code: prov.activation_code,
            new_password: "Staff#2026!".to_string(),
            device: DeviceRegistration {
                device_id: Uuid::now_v7(),
                machine_name: format!("{emp_code}-PC"),
                os_platform: "windows".to_string(),
                app_version: "0.2.2".to_string(),
            },
        }).unwrap()),
    )
    .await;
    assert_eq!(st, StatusCode::OK, "activate failed: {act_json}");
    serde_json::from_value(act_json).unwrap()
}

fn sha256_hex(bytes: &[u8]) -> String {
    hex::encode(Sha256::digest(bytes))
}

fn sample_pdf(size: usize) -> Vec<u8> {
    let mut b = b"%PDF-1.7\n".to_vec();
    b.resize(size.max(b.len()), b'A');
    b
}

#[tokio::test]
async fn default_quota_and_folder_tree_rules() {
    let (app, admin, dept_id) = setup_app().await;
    let user_a = provision_and_activate(&app, &admin.access_token, dept_id, "BS100", "BS. An").await;

    // Default quota is strictly 100 MiB (104,857,600 bytes)
    let (st, quota) = json_call(&app, "GET", "/api/v1/documents/quota", Some(&user_a.access_token), None).await;
    assert_eq!(st, StatusCode::OK);
    assert_eq!(quota["quota_bytes"].as_u64().unwrap(), DEFAULT_STORAGE_QUOTA_BYTES);
    assert_eq!(quota["used_bytes"].as_u64().unwrap(), 0);

    // Create 3-level hierarchy
    let (st, f1) = json_call(
        &app,
        "POST",
        "/api/v1/documents/folders",
        Some(&user_a.access_token),
        Some(serde_json::json!({ "parent_id": null, "name": "Hồ sơ trực" })),
    )
    .await;
    assert_eq!(st, StatusCode::OK, "{f1}");
    let f1_id = f1["id"].as_str().unwrap().to_string();

    // Duplicate sibling rejected (case-insensitive)
    let (st, _) = json_call(
        &app,
        "POST",
        "/api/v1/documents/folders",
        Some(&user_a.access_token),
        Some(serde_json::json!({ "parent_id": null, "name": "hồ sơ trực" })),
    )
    .await;
    assert_eq!(st, StatusCode::CONFLICT);

    let (st, f2) = json_call(
        &app,
        "POST",
        "/api/v1/documents/folders",
        Some(&user_a.access_token),
        Some(serde_json::json!({ "parent_id": f1_id, "name": "Năm 2026" })),
    )
    .await;
    assert_eq!(st, StatusCode::OK);
    let f2_id = f2["id"].as_str().unwrap().to_string();

    let (st, f3) = json_call(
        &app,
        "POST",
        "/api/v1/documents/folders",
        Some(&user_a.access_token),
        Some(serde_json::json!({ "parent_id": f2_id, "name": "Tháng 12" })),
    )
    .await;
    assert_eq!(st, StatusCode::OK);
    let f3_id = f3["id"].as_str().unwrap().to_string();

    // Cycle check: cannot move parent folder f1 into its descendant f3
    let (st, _) = json_call(
        &app,
        "PUT",
        &format!("/api/v1/documents/folders/{f1_id}"),
        Some(&user_a.access_token),
        Some(serde_json::json!({ "name": "Hồ sơ trực", "parent_id": f3_id })),
    )
    .await;
    assert_eq!(st, StatusCode::BAD_REQUEST);

    // Depth limit check (MAX_FOLDER_DEPTH = 10)
    let mut parent = f3_id.clone();
    for depth in 4..=10 {
        let (st, fn_json) = json_call(
            &app,
            "POST",
            "/api/v1/documents/folders",
            Some(&user_a.access_token),
            Some(serde_json::json!({ "parent_id": parent, "name": format!("Level {depth}") })),
        )
        .await;
        assert_eq!(st, StatusCode::OK, "depth {depth} failed: {fn_json}");
        parent = fn_json["id"].as_str().unwrap().to_string();
    }
    let (st, _) = json_call(
        &app,
        "POST",
        "/api/v1/documents/folders",
        Some(&user_a.access_token),
        Some(serde_json::json!({ "parent_id": parent, "name": "Level 11" })),
    )
    .await;
    assert_eq!(st, StatusCode::BAD_REQUEST);

    // Upload into nested folder then cascade delete parent frees quota
    let pdf = sample_pdf(256);
    let (st, doc) = json_call(
        &app,
        "POST",
        "/api/v1/documents/upload",
        Some(&user_a.access_token),
        Some(serde_json::json!({
            "folder_id": f3_id,
            "filename": "bao_cao_truc.pdf",
            "content_base64": STANDARD.encode(&pdf),
        })),
    )
    .await;
    assert_eq!(st, StatusCode::OK, "{doc}");

    let (st, after_del) = json_call(
        &app,
        "DELETE",
        &format!("/api/v1/documents/folders/{f1_id}"),
        Some(&user_a.access_token),
        None,
    )
    .await;
    assert_eq!(st, StatusCode::OK, "{after_del}");
    assert_eq!(after_del["used_bytes"].as_u64().unwrap(), 0);
    assert_eq!(after_del["file_count"].as_u64().unwrap(), 0);
    assert_eq!(after_del["folder_count"].as_u64().unwrap(), 0);
}

#[tokio::test]
async fn magic_bytes_extensions_and_blocked_rename() {
    let (app, admin, dept_id) = setup_app().await;
    let user = provision_and_activate(&app, &admin.access_token, dept_id, "BS101", "BS. Bình").await;

    let ole2: Vec<u8> = vec![0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1, 0, 0, 0, 0];
    let rar5: Vec<u8> = b"Rar!\x1A\x07\x01\x00test".to_vec();
    let seven_z: Vec<u8> = vec![0x37, 0x7A, 0xBC, 0xAF, 0x27, 0x1C, 0x00, 0x04];

    for (name, bytes) in [
        ("phac_do.doc", ole2.clone()),
        ("bang_luong.xls", ole2.clone()),
        ("trinh_chieu.ppt", ole2),
        ("ho_so.rar", rar5),
        ("sao_luu.7z", seven_z),
    ] {
        let (st, body) = json_call(
            &app,
            "POST",
            "/api/v1/documents/upload",
            Some(&user.access_token),
            Some(serde_json::json!({
                "folder_id": null,
                "filename": name,
                "content_base64": STANDARD.encode(&bytes),
            })),
        )
        .await;
        assert_eq!(st, StatusCode::OK, "expected {name} to succeed: {body}");
    }

    // Executable blocked
    let (st, _) = json_call(
        &app,
        "POST",
        "/api/v1/documents/upload",
        Some(&user.access_token),
        Some(serde_json::json!({
            "folder_id": null,
            "filename": "virus.exe",
            "content_base64": STANDARD.encode(b"MZfakepe"),
        })),
    )
    .await;
    assert_eq!(st, StatusCode::BAD_REQUEST);

    // Disguised PE inside .pdf blocked
    let (st, _) = json_call(
        &app,
        "POST",
        "/api/v1/documents/upload",
        Some(&user.access_token),
        Some(serde_json::json!({
            "folder_id": null,
            "filename": "trojan.pdf",
            "content_base64": STANDARD.encode(b"MZ\x90\x00fakepe"),
        })),
    )
    .await;
    assert_eq!(st, StatusCode::BAD_REQUEST);

    // Upload valid pdf then reject rename to .exe
    let (st, doc) = json_call(
        &app,
        "POST",
        "/api/v1/documents/upload",
        Some(&user.access_token),
        Some(serde_json::json!({
            "folder_id": null,
            "filename": "valid.pdf",
            "content_base64": STANDARD.encode(sample_pdf(64)),
        })),
    )
    .await;
    assert_eq!(st, StatusCode::OK);
    let doc_id = doc["id"].as_str().unwrap();

    let (st, _) = json_call(
        &app,
        "PUT",
        &format!("/api/v1/documents/{doc_id}"),
        Some(&user.access_token),
        Some(serde_json::json!({ "name": "evil.exe", "folder_id": null })),
    )
    .await;
    assert_eq!(st, StatusCode::BAD_REQUEST);
}

#[tokio::test]
async fn quota_enforcement_and_admin_updates() {
    let (app, admin, dept_id) = setup_app().await;
    let user = provision_and_activate(&app, &admin.access_token, dept_id, "BS102", "BS. Chi").await;

    // Non-admin cannot change quota
    let (st, _) = json_call(
        &app,
        "PUT",
        &format!("/api/v1/admin/users/{}/storage-quota", user.user_id),
        Some(&user.access_token),
        Some(serde_json::json!({ "storage_quota_bytes": 500_000_000u64 })),
    )
    .await;
    assert_eq!(st, StatusCode::FORBIDDEN);

    // Admin sets quota to 1024 bytes
    let (st, q_resp) = json_call(
        &app,
        "PUT",
        &format!("/api/v1/admin/users/{}/storage-quota", user.user_id),
        Some(&admin.access_token),
        Some(serde_json::json!({ "storage_quota_bytes": 1024u64 })),
    )
    .await;
    assert_eq!(st, StatusCode::OK, "{q_resp}");

    // Upload 800 bytes -> OK
    let (st, doc1) = json_call(
        &app,
        "POST",
        "/api/v1/documents/upload",
        Some(&user.access_token),
        Some(serde_json::json!({
            "folder_id": null,
            "filename": "file1.pdf",
            "content_base64": STANDARD.encode(sample_pdf(800)),
        })),
    )
    .await;
    assert_eq!(st, StatusCode::OK, "{doc1}");
    let doc1_id = doc1["id"].as_str().unwrap().to_string();

    // Upload 300 more -> 507 storage_quota_exceeded
    let (st, err) = json_call(
        &app,
        "POST",
        "/api/v1/documents/upload",
        Some(&user.access_token),
        Some(serde_json::json!({
            "folder_id": null,
            "filename": "file2.pdf",
            "content_base64": STANDARD.encode(sample_pdf(300)),
        })),
    )
    .await;
    assert_eq!(st, StatusCode::INSUFFICIENT_STORAGE, "{err}");
    assert_eq!(err["error"]["code"].as_str().unwrap(), "storage_quota_exceeded");

    // Admin lowers quota to 500 bytes (< 800 used) -> old file still downloadable, new upload blocked
    let (st, _) = json_call(
        &app,
        "PUT",
        &format!("/api/v1/admin/users/{}/storage-quota", user.user_id),
        Some(&admin.access_token),
        Some(serde_json::json!({ "storage_quota_bytes": 500u64 })),
    )
    .await;
    assert_eq!(st, StatusCode::OK);

    let (st, dl) = json_call(
        &app,
        "GET",
        &format!("/api/v1/documents/{doc1_id}/download"),
        Some(&user.access_token),
        None,
    )
    .await;
    assert_eq!(st, StatusCode::OK, "{dl}");

    let (st, _) = json_call(
        &app,
        "POST",
        "/api/v1/documents/upload",
        Some(&user.access_token),
        Some(serde_json::json!({
            "folder_id": null,
            "filename": "tiny.pdf",
            "content_base64": STANDARD.encode(sample_pdf(20)),
        })),
    )
    .await;
    assert_eq!(st, StatusCode::INSUFFICIENT_STORAGE);

    // Admin raises quota to 2048 -> upload succeeds
    let (st, _) = json_call(
        &app,
        "PUT",
        &format!("/api/v1/admin/users/{}/storage-quota", user.user_id),
        Some(&admin.access_token),
        Some(serde_json::json!({ "storage_quota_bytes": 2048u64 })),
    )
    .await;
    assert_eq!(st, StatusCode::OK);

    let (st, _) = json_call(
        &app,
        "POST",
        "/api/v1/documents/upload",
        Some(&user.access_token),
        Some(serde_json::json!({
            "folder_id": null,
            "filename": "file3.pdf",
            "content_base64": STANDARD.encode(sample_pdf(300)),
        })),
    )
    .await;
    assert_eq!(st, StatusCode::OK);
}

#[tokio::test]
async fn owner_isolation_and_two_way_chat_integration() {
    let (app, admin, dept_id) = setup_app().await;
    let user_a = provision_and_activate(&app, &admin.access_token, dept_id, "BS201", "BS. A").await;
    let user_b = provision_and_activate(&app, &admin.access_token, dept_id, "BS202", "BS. B").await;
    let user_c = provision_and_activate(&app, &admin.access_token, dept_id, "BS203", "BS. C").await;

    // A uploads personal document
    let pdf = sample_pdf(150);
    let (st, doc_a) = json_call(
        &app,
        "POST",
        "/api/v1/documents/upload",
        Some(&user_a.access_token),
        Some(serde_json::json!({
            "folder_id": null,
            "filename": "tai_lieu_rieng.pdf",
            "content_base64": STANDARD.encode(&pdf),
        })),
    )
    .await;
    assert_eq!(st, StatusCode::OK);
    let doc_a_id = doc_a["id"].as_str().unwrap().to_string();

    // B cannot access A's document
    for (method, path, body) in [
        ("GET", format!("/api/v1/documents/{doc_a_id}/download"), None),
        (
            "PUT",
            format!("/api/v1/documents/{doc_a_id}"),
            Some(serde_json::json!({ "name": "hack.pdf", "folder_id": null })),
        ),
        ("DELETE", format!("/api/v1/documents/{doc_a_id}"), None),
    ] {
        let (st, _) = json_call(&app, method, &path, Some(&user_b.access_token), body).await;
        assert_eq!(st, StatusCode::NOT_FOUND, "B should not access A via {method} {path}");
    }

    // A converts personal doc -> chat attachment, sends in room with B, then deletes personal doc
    let (st, att_from_doc) = json_call(
        &app,
        "POST",
        &format!("/api/v1/documents/{doc_a_id}/to-attachment"),
        Some(&user_a.access_token),
        None,
    )
    .await;
    assert_eq!(st, StatusCode::OK, "{att_from_doc}");
    let shared_att_id = att_from_doc["attachment_id"].as_str().unwrap().to_string();

    // Delete original personal document -> attachment MUST remain downloadable!
    let (st, _) = json_call(
        &app,
        "DELETE",
        &format!("/api/v1/documents/{doc_a_id}"),
        Some(&user_a.access_token),
        None,
    )
    .await;
    assert_eq!(st, StatusCode::OK);

    let (st, dl_att) = json_call(
        &app,
        "GET",
        &format!("/api/v1/media/{shared_att_id}/download"),
        Some(&user_a.access_token),
        None,
    )
    .await;
    assert_eq!(st, StatusCode::OK, "shared attachment must survive doc deletion: {dl_att}");
    assert_eq!(STANDARD.decode(dl_att["content_base64"].as_str().unwrap()).unwrap(), pdf);

    // Chat -> My Document: A uploads attachment into a group room with B (C is outsider)
    let (st, conv) = json_call(
        &app,
        "POST",
        "/api/v1/conversations",
        Some(&user_a.access_token),
        Some(serde_json::json!({
            "conv_type": "group",
            "title": "Nhóm hội chẩn",
            "member_ids": [user_b.user_id],
            "department_id": null,
            "is_e2ee": false,
        })),
    )
    .await;
    assert_eq!(st, StatusCode::OK, "{conv}");
    let conv_id = conv["id"].as_str().unwrap().to_string();

    let chat_bytes = sample_pdf(220);
    let chat_sha = sha256_hex(&chat_bytes);
    let (st, init_att) = json_call(
        &app,
        "POST",
        "/api/v1/media/init",
        Some(&user_a.access_token),
        Some(serde_json::json!({
            "filename": "ket_qua_xn.pdf",
            "size_bytes": chat_bytes.len(),
            "sha256": chat_sha,
            "header_base64": STANDARD.encode(&chat_bytes[..32]),
        })),
    )
    .await;
    assert_eq!(st, StatusCode::OK);
    let chat_att_id = init_att["attachment_id"].as_str().unwrap().to_string();

    let (st, _) = json_call(
        &app,
        "PUT",
        &format!("/api/v1/media/{chat_att_id}/upload"),
        Some(&user_a.access_token),
        Some(serde_json::json!({ "content_base64": STANDARD.encode(&chat_bytes) })),
    )
    .await;
    assert_eq!(st, StatusCode::OK);

    let msg_body = serde_json::json!({
        "attachment_id": chat_att_id,
        "file_name": "ket_qua_xn.pdf",
        "mime_type": "application/pdf",
        "size_bytes": chat_bytes.len(),
        "sha256": chat_sha,
    });
    let (st, _) = json_call(
        &app,
        "POST",
        &format!("/api/v1/conversations/{conv_id}/messages"),
        Some(&user_a.access_token),
        Some(serde_json::json!({
            "client_msg_id": Uuid::now_v7(),
            "kind": "file",
            "body": msg_body.to_string(),
            "is_urgent": false,
        })),
    )
    .await;
    assert_eq!(st, StatusCode::OK);

    // Outsider C forbidden from saving chat attachment
    let (st, _) = json_call(
        &app,
        "POST",
        "/api/v1/documents/from-attachment",
        Some(&user_c.access_token),
        Some(serde_json::json!({ "attachment_id": chat_att_id, "folder_id": null })),
    )
    .await;
    assert_eq!(st, StatusCode::FORBIDDEN);

    // Member B saves chat attachment into My Document -> succeeds & counts toward B's quota
    let (st, saved) = json_call(
        &app,
        "POST",
        "/api/v1/documents/from-attachment",
        Some(&user_b.access_token),
        Some(serde_json::json!({ "attachment_id": chat_att_id, "folder_id": null })),
    )
    .await;
    assert_eq!(st, StatusCode::OK, "{saved}");
    assert_eq!(saved["size_bytes"].as_u64().unwrap(), chat_bytes.len() as u64);

    let (st, q_b) = json_call(&app, "GET", "/api/v1/documents/quota", Some(&user_b.access_token), None).await;
    assert_eq!(st, StatusCode::OK);
    assert_eq!(q_b["used_bytes"].as_u64().unwrap(), chat_bytes.len() as u64);
}
