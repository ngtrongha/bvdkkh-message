use axum::{
    body::Body,
    http::{Request, StatusCode},
};
use hospital_chat_server::{
    build_router,
    config::AppConfig,
    state::{AppState, SecurityContext},
    store::MemoryStore,
};
use http_body_util::BodyExt;
use shared_protocol::auth::{
    ActivateAccountRequest, AuthResponse, DeviceRegistration, LoginRequest, ProvisionUserRequest,
    ProvisionUserResponse, UserRole,
};
use tower::ServiceExt;
use uuid::Uuid;

async fn setup_app() -> (axum::Router, AuthResponse, Uuid) {
    let config = AppConfig {
        max_body_bytes: 2 * 1024 * 1024,
        ..AppConfig::default()
    };
    let security = SecurityContext::from_config(&config).expect("security context");
    let mem = MemoryStore::new();
    mem.seed_dev_defaults(&security.envelope)
        .await
        .expect("seed dev defaults");
    let dept_id = mem.list_departments(false).await[0].id;
    let app = build_router(AppState::new_memory(config, mem, security));

    let login_body = serde_json::to_vec(&LoginRequest {
        employee_code: "ADMIN001".to_string(),
        password: "Admin#2026!".to_string(),
        totp_code: None,
        device: DeviceRegistration {
            device_id: Uuid::now_v7(),
            machine_name: "IT-WORKSTATION-01".to_string(),
            os_platform: "windows".to_string(),
            app_version: "0.1.0".to_string(),
        },
    })
    .unwrap();

    let resp = app
        .clone()
        .oneshot(
            Request::builder()
                .method("POST")
                .uri("/api/v1/auth/login")
                .header("content-type", "application/json")
                .header("x-forwarded-for", "10.0.2.50, 172.18.0.1")
                .header("user-agent", "BVDKKH-TestClient/0.1.0")
                .header("x-request-id", "req-admin-login-001")
                .body(Body::from(login_body))
                .unwrap(),
        )
        .await
        .unwrap();

    assert_eq!(resp.status(), StatusCode::OK);
    assert_eq!(
        resp.headers()
            .get("x-request-id")
            .and_then(|v| v.to_str().ok()),
        Some("req-admin-login-001")
    );
    let bytes = resp.into_body().collect().await.unwrap().to_bytes();
    let admin_auth: AuthResponse = serde_json::from_slice(&bytes).unwrap();
    (app, admin_auth, dept_id)
}

async fn send_json(
    app: &axum::Router,
    method: &str,
    uri: &str,
    token: Option<&str>,
    extra_headers: &[(&str, &str)],
    body: Option<serde_json::Value>,
) -> (StatusCode, axum::http::HeaderMap, String) {
    let mut builder = Request::builder().method(method).uri(uri);
    if let Some(tok) = token {
        builder = builder.header("authorization", format!("Bearer {tok}"));
    }
    for (k, v) in extra_headers {
        builder = builder.header(*k, *v);
    }
    let req_body = if let Some(b) = body {
        builder = builder.header("content-type", "application/json");
        Body::from(serde_json::to_vec(&b).unwrap())
    } else {
        Body::empty()
    };
    let resp = app.clone().oneshot(builder.body(req_body).unwrap()).await.unwrap();
    let status = resp.status();
    let headers = resp.headers().clone();
    let text = String::from_utf8(
        resp.into_body()
            .collect()
            .await
            .unwrap()
            .to_bytes()
            .to_vec(),
    )
    .unwrap();
    (status, headers, text)
}

#[tokio::test]
async fn request_id_header_and_error_envelope_work() {
    let (app, _, _) = setup_app().await;

    // Missing token -> 401 with auto-generated request_id matching header & JSON body
    let (status, headers, text) = send_json(
        &app,
        "GET",
        "/api/v1/admin/audit-logs/search",
        None,
        &[],
        None,
    )
    .await;
    assert_eq!(status, StatusCode::UNAUTHORIZED);
    let header_req_id = headers
        .get("x-request-id")
        .and_then(|v| v.to_str().ok())
        .expect("x-request-id header must be present");
    let json: serde_json::Value = serde_json::from_str(&text).unwrap();
    assert_eq!(json["error"]["request_id"].as_str(), Some(header_req_id));
}

#[tokio::test]
async fn audit_chain_search_security_events_verify_and_export() {
    let (app, admin_auth, dept_id) = setup_app().await;
    let admin_tok = admin_auth.access_token.as_str();

    // 1. Trigger failed login
    let (login_fail_status, _, _) = send_json(
        &app,
        "POST",
        "/api/v1/auth/login",
        None,
        &[
            ("x-real-ip", "10.0.2.88"),
            ("user-agent", "AttackerProbe/1.0"),
            ("x-request-id", "req-fail-login-1"),
        ],
        Some(serde_json::json!({
            "employee_code": "ADMIN001",
            "password": "WrongPassword#123",
            "device": {
                "device_id": Uuid::now_v7(),
                "machine_name": "UNKNOWN-PC",
                "os_platform": "windows",
                "app_version": "0.1.0"
            }
        })),
    )
    .await;
    assert_eq!(login_fail_status, StatusCode::UNAUTHORIZED);

    // 2. Provision and activate a regular nurse account
    let (prov_status, _, prov_text) = send_json(
        &app,
        "POST",
        "/api/v1/admin/users",
        Some(admin_tok),
        &[],
        Some(
            serde_json::to_value(ProvisionUserRequest {
                employee_code: "DD9001".to_string(),
                full_name: "ĐD. Trần Thị Kiểm Toán".to_string(),
                title: "Điều dưỡng".to_string(),
                department_id: dept_id,
                role: UserRole::Nurse,
                activation_ttl_hours: Some(24),
                position_id: None,
                visibility_scope_override: None,
                visible_department_ids_override: None,
                storage_quota_bytes: None,
            })
            .unwrap(),
        ),
    )
    .await;
    assert_eq!(prov_status, StatusCode::OK);
    let prov: ProvisionUserResponse = serde_json::from_str(&prov_text).unwrap();

    let (act_status, _, act_text) = send_json(
        &app,
        "POST",
        "/api/v1/auth/activate",
        None,
        &[],
        Some(
            serde_json::to_value(ActivateAccountRequest {
                employee_code: "DD9001".to_string(),
                activation_code: prov.activation_code,
                new_password: "NursePassword#2026".to_string(),
                device: DeviceRegistration {
                    device_id: Uuid::now_v7(),
                    machine_name: "NURSE-PC-01".to_string(),
                    os_platform: "windows".to_string(),
                    app_version: "0.1.0".to_string(),
                },
            })
            .unwrap(),
        ),
    )
    .await;
    assert_eq!(act_status, StatusCode::OK);
    let nurse_auth: AuthResponse = serde_json::from_str(&act_text).unwrap();

    // 3. Nurse tries to view audit logs -> 403 + security.permission_denied audit event
    let (perm_status, _, _) = send_json(
        &app,
        "GET",
        "/api/v1/admin/audit-logs/search",
        Some(&nurse_auth.access_token),
        &[],
        None,
    )
    .await;
    assert_eq!(perm_status, StatusCode::FORBIDDEN);

    // 4. Nurse tries to init blocked .exe upload -> 400 + media.upload_blocked audit event
    let (media_status, _, _) = send_json(
        &app,
        "POST",
        "/api/v1/media/init",
        Some(&nurse_auth.access_token),
        &[],
        Some(serde_json::json!({
            "filename": "trojan.exe",
            "size_bytes": 128,
            "sha256": "a".repeat(64),
            "header_base64": "TVqQAAMAAAA="
        })),
    )
    .await;
    assert_eq!(media_status, StatusCode::BAD_REQUEST);

    // 5. Search audit logs with summary & filters
    let (search_status, _, search_text) = send_json(
        &app,
        "GET",
        "/api/v1/admin/audit-logs/search?limit=20",
        Some(admin_tok),
        &[],
        None,
    )
    .await;
    assert_eq!(search_status, StatusCode::OK);
    let page: serde_json::Value = serde_json::from_str(&search_text).unwrap();
    let items = page["items"].as_array().unwrap();
    assert!(page["summary"]["total_24h"].as_i64().unwrap() >= 6);
    assert!(page["summary"]["warning_24h"].as_i64().unwrap() >= 3);
    assert!(page["summary"]["failure_24h"].as_i64().unwrap() >= 3);

    // Verify admin login captured rightmost proxy-appended IP, user-agent, and request_id
    let admin_login_event = items
        .iter()
        .find(|e| e["request_id"] == "req-admin-login-001")
        .expect("admin login audit event with request_id");
    assert_eq!(admin_login_event["actor_ip"], "172.18.0.1");
    assert_eq!(admin_login_event["user_agent"], "BVDKKH-TestClient/0.1.0");
    assert_eq!(admin_login_event["actor_employee_code"], "ADMIN001");
    assert_eq!(admin_login_event["entry_hash"].as_str().unwrap().len(), 64);

    // Verify filtered query for denied security events
    let (sec_status, _, sec_text) = send_json(
        &app,
        "GET",
        "/api/v1/admin/audit-logs/search?category=security&outcome=denied",
        Some(admin_tok),
        &[],
        None,
    )
    .await;
    assert_eq!(sec_status, StatusCode::OK);
    let sec_page: serde_json::Value = serde_json::from_str(&sec_text).unwrap();
    assert_eq!(sec_page["items"].as_array().unwrap().len(), 1);
    assert_eq!(
        sec_page["items"][0]["action"],
        "security.permission_denied"
    );

    // 6. Verify hash chain integrity
    let (verify_status, _, verify_text) = send_json(
        &app,
        "GET",
        "/api/v1/admin/audit-logs/verify",
        Some(admin_tok),
        &[],
        None,
    )
    .await;
    assert_eq!(verify_status, StatusCode::OK);
    let verify: serde_json::Value = serde_json::from_str(&verify_text).unwrap();
    assert_eq!(verify["valid"], true);
    assert!(verify["checked_count"].as_i64().unwrap() >= 6);

    // 7. Export CSV (UTF-8 BOM) and JSON, and ensure self-audit recorded
    let (csv_status, csv_headers, csv_text) = send_json(
        &app,
        "GET",
        "/api/v1/admin/audit-logs/export?format=csv",
        Some(admin_tok),
        &[],
        None,
    )
    .await;
    assert_eq!(csv_status, StatusCode::OK);
    assert!(csv_text.starts_with('\u{FEFF}'));
    assert!(csv_text.contains("auth.login_failed"));
    assert!(
        csv_headers
            .get("content-type")
            .and_then(|v| v.to_str().ok())
            .unwrap_or_default()
            .contains("text/csv")
    );

    let (json_exp_status, _, json_exp_text) = send_json(
        &app,
        "GET",
        "/api/v1/admin/audit-logs/export?format=json",
        Some(admin_tok),
        &[],
        None,
    )
    .await;
    assert_eq!(json_exp_status, StatusCode::OK);
    let exported: Vec<serde_json::Value> = serde_json::from_str(&json_exp_text).unwrap();
    assert!(exported.iter().any(|e| e["action"] == "admin.export_audit_logs"));

    // 8. Legacy endpoint still returns a raw JSON array
    let (legacy_status, _, legacy_text) = send_json(
        &app,
        "GET",
        "/api/v1/admin/audit-logs?limit=20",
        Some(admin_tok),
        &[],
        None,
    )
    .await;
    assert_eq!(legacy_status, StatusCode::OK);
    let legacy_arr: Vec<serde_json::Value> = serde_json::from_str(&legacy_text).unwrap();
    assert!(!legacy_arr.is_empty());
}
