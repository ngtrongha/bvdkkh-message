use axum::{
    body::Body,
    http::{Request, StatusCode},
};
use futures_util::{SinkExt, StreamExt};
use hospital_chat_server::{
    build_router,
    config::AppConfig,
    state::{AppState, SecurityContext},
    store::MemoryStore,
};
use http_body_util::BodyExt;
use shared_protocol::auth::{
    ActivateAccountRequest, AuthResponse, DeviceRegistration, LoginRequest, ProvisionUserRequest,
    ProvisionUserResponse, RefreshTokenRequest, UserRole,
};
use shared_protocol::messaging::{
    ClientWsEvent, ConversationSummaryDto, ConversationType, CreateConversationRequest,
    MessageKind, ServerWsEvent, SyncMessageItem,
};
use shared_protocol::org::DepartmentDto;
use tokio::net::TcpListener;
use tokio_tungstenite::connect_async;
use tokio_tungstenite::tungstenite::Message as WsMessage;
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
    let resp = app.clone().oneshot(builder.body(req_body).unwrap()).await.unwrap();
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
async fn full_hospital_realtime_auth_chat_call_and_audit_flow() {
    let config = AppConfig {
        livekit_url: Some("wss://chat.bvdkkh.local/livekit".to_string()),
        livekit_api_key: Some("testkey".to_string()),
        livekit_api_secret: Some("testsecret_at_least_32_bytes_long".to_string()),
        max_body_bytes: 1024 * 1024,
        ..AppConfig::default()
    };
    let security = SecurityContext::from_config(&config).unwrap();
    let mem = MemoryStore::new();
    mem.seed_dev_defaults(&security.envelope).await.unwrap();
    let app = build_router(AppState::new_memory(config, mem, security));

    let listener = TcpListener::bind("127.0.0.1:0").await.unwrap();
    let addr = listener.local_addr().unwrap();
    let server_app = app.clone();
    let server_task = tokio::spawn(async move {
        let _ = axum::serve(listener, server_app).await;
    });

    // 1. Bootstrap Admin login
    let admin_device = DeviceRegistration {
        device_id: Uuid::now_v7(),
        machine_name: "IT-PC-01".to_string(),
        os_platform: "windows".to_string(),
        app_version: "0.1.0".to_string(),
    };
    let (status, json) = json_call(
        &app,
        "POST",
        "/api/v1/auth/login",
        None,
        Some(
            serde_json::to_value(LoginRequest {
                employee_code: "ADMIN001".to_string(),
                password: "Admin#2026!".to_string(),
                totp_code: None,
                device: admin_device,
            })
            .unwrap(),
        ),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    let admin_auth: AuthResponse = serde_json::from_value(json).unwrap();

    // 2. Admin creates a department & provisions doctor
    let (status, dept_json) = json_call(
        &app,
        "POST",
        "/api/v1/admin/departments",
        Some(&admin_auth.access_token),
        Some(serde_json::json!({
            "code": "TIM",
            "name": "Khoa Tim mạch",
            "sort_order": 10
        })),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    let dept: DepartmentDto = serde_json::from_value(dept_json).unwrap();

    let (status, prov_json) = json_call(
        &app,
        "POST",
        "/api/v1/admin/users",
        Some(&admin_auth.access_token),
        Some(
            serde_json::to_value(ProvisionUserRequest {
                employee_code: "BS0042".to_string(),
                full_name: "BS. Trần Văn Hùng".to_string(),
                title: "Bác sĩ Tim mạch".to_string(),
                department_id: dept.id,
                role: UserRole::Doctor,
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
    assert_eq!(status, StatusCode::OK);
    let prov: ProvisionUserResponse = serde_json::from_value(prov_json).unwrap();

    // 3. Doctor activates once (and cannot reuse activation code)
    let doc_device_id = Uuid::now_v7();
    let doc_device = DeviceRegistration {
        device_id: doc_device_id,
        machine_name: "TIM-PC-02".to_string(),
        os_platform: "windows".to_string(),
        app_version: "0.1.0".to_string(),
    };
    let (status, act_json) = json_call(
        &app,
        "POST",
        "/api/v1/auth/activate",
        None,
        Some(
            serde_json::to_value(ActivateAccountRequest {
                employee_code: "BS0042".to_string(),
                activation_code: prov.activation_code.clone(),
                new_password: "Doctor#Password9".to_string(),
                device: doc_device.clone(),
            })
            .unwrap(),
        ),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    let doc_auth: AuthResponse = serde_json::from_value(act_json).unwrap();

    let (reuse_status, _) = json_call(
        &app,
        "POST",
        "/api/v1/auth/activate",
        None,
        Some(
            serde_json::to_value(ActivateAccountRequest {
                employee_code: "BS0042".to_string(),
                activation_code: prov.activation_code,
                new_password: "Another#Password9".to_string(),
                device: doc_device,
            })
            .unwrap(),
        ),
    )
    .await;
    assert_eq!(reuse_status, StatusCode::UNAUTHORIZED);

    // 4. Refresh token rotation
    let (status, ref_json) = json_call(
        &app,
        "POST",
        "/api/v1/auth/refresh",
        None,
        Some(
            serde_json::to_value(RefreshTokenRequest {
                refresh_token: doc_auth.refresh_token.clone(),
                device_id: doc_device_id,
            })
            .unwrap(),
        ),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    let refreshed: AuthResponse = serde_json::from_value(ref_json).unwrap();

    // 5. Create group conversation with Admin & Doctor
    let (status, conv_json) = json_call(
        &app,
        "POST",
        "/api/v1/conversations",
        Some(&admin_auth.access_token),
        Some(
            serde_json::to_value(CreateConversationRequest {
                conv_type: ConversationType::Group,
                title: Some("Hội chẩn Tim mạch".to_string()),
                member_ids: vec![doc_auth.user_id],
                department_id: Some(dept.id),
                is_e2ee: false,
            })
            .unwrap(),
        ),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    let conv: ConversationSummaryDto = serde_json::from_value(conv_json).unwrap();

    // 6. Connect TWO real WebSocket clients & verify live fan-out
    let (mut admin_ws, _) =
        connect_async(format!("ws://{addr}/api/v1/ws?token={}", admin_auth.access_token))
            .await
            .unwrap();
    let (mut doc_ws, _) =
        connect_async(format!("ws://{addr}/api/v1/ws?token={}", refreshed.access_token))
            .await
            .unwrap();

    let client_msg_id = Uuid::now_v7();
    let send_event = ClientWsEvent::SendMessage {
        conversation_id: conv.id,
        client_msg_id,
        kind: MessageKind::UrgentAlert,
        body: "Hội chẩn ca đột quỵ phòng 302".to_string(),
        reply_to_id: None,
        is_urgent: true,
    };
    admin_ws
        .send(WsMessage::Text(
            serde_json::to_string(&send_event).unwrap().into(),
        ))
        .await
        .unwrap();

    let mut doc_received_msg: Option<SyncMessageItem> = None;
    for _ in 0..8 {
        if let Some(Ok(WsMessage::Text(txt))) = doc_ws.next().await
            && let Ok(ServerWsEvent::NewMessage(item)) = serde_json::from_str::<ServerWsEvent>(&txt)
        {
            doc_received_msg = Some(item);
            break;
        }
    }
    let received = doc_received_msg.expect("doctor must receive NewMessage over WebSocket");
    assert_eq!(received.seq_id, 1);
    assert!(received.is_urgent);

    // 7. Accent-insensitive Vietnamese search
    let (status, search_json) = json_call(
        &app,
        "GET",
        "/api/v1/messages/search?q=hoi%20chan%20dot%20quy",
        Some(&refreshed.access_token),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    let hits: Vec<SyncMessageItem> = serde_json::from_value(search_json).unwrap();
    assert_eq!(hits.len(), 1);
    assert_eq!(hits[0].id, received.id);

    // 8. Recall message
    let (status, _) = json_call(
        &app,
        "POST",
        &format!("/api/v1/conversations/{}/messages/{}/recall", conv.id, received.id),
        Some(&admin_auth.access_token),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::OK);

    // 9. Request LiveKit HS256 JWT token
    let (status, lk_json) = json_call(
        &app,
        "POST",
        "/api/v1/calls/token",
        Some(&refreshed.access_token),
        Some(serde_json::json!({
            "conversation_id": conv.id,
            "media_type": "video"
        })),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    let token = lk_json["token"].as_str().unwrap();
    assert_eq!(token.split('.').count(), 3);

    // 10. Admin revokes doctor sessions -> doctor WS gets ForceLogout
    let (status, _) = json_call(
        &app,
        "POST",
        &format!("/api/v1/admin/users/{}/revoke-sessions", doc_auth.user_id),
        Some(&admin_auth.access_token),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::OK);

    let mut got_force_logout = false;
    for _ in 0..8 {
        if let Some(Ok(WsMessage::Text(txt))) = doc_ws.next().await
            && matches!(
                serde_json::from_str::<ServerWsEvent>(&txt),
                Ok(ServerWsEvent::ForceLogout { .. })
            )
        {
            got_force_logout = true;
            break;
        }
    }
    assert!(got_force_logout, "doctor WS must receive ForceLogout event");

    // 11. Audit logs recorded provisioning, activation, recall, and revocation
    let (status, audit_json) = json_call(
        &app,
        "GET",
        "/api/v1/admin/audit-logs?limit=50",
        Some(&admin_auth.access_token),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    let actions: Vec<String> = audit_json
        .as_array()
        .unwrap()
        .iter()
        .map(|v| v["action"].as_str().unwrap().to_string())
        .collect();
    assert!(actions.contains(&"admin.provision_user".to_string()));
    assert!(actions.contains(&"auth.activate".to_string()));
    assert!(actions.contains(&"chat.recall_message".to_string()));
    assert!(actions.contains(&"admin.revoke_sessions".to_string()));

    // 12. Old refresh token reuse revokes session
    let (reuse_refresh_status, _) = json_call(
        &app,
        "POST",
        "/api/v1/auth/refresh",
        None,
        Some(
            serde_json::to_value(RefreshTokenRequest {
                refresh_token: doc_auth.refresh_token,
                device_id: doc_device_id,
            })
            .unwrap(),
        ),
    )
    .await;
    assert_eq!(reuse_refresh_status, StatusCode::UNAUTHORIZED);

    server_task.abort();
}
