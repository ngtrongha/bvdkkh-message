use axum::{
    body::Body,
    http::{Request, StatusCode},
};
use base64::{Engine as _, engine::general_purpose::STANDARD};
use futures_util::{SinkExt, StreamExt};
use hospital_chat_server::{
    build_router,
    config::AppConfig,
    state::{AppState, SecurityContext},
    store::MemoryStore,
};
use http_body_util::BodyExt;
use shared_protocol::auth::{
    ActivateAccountRequest, AuthResponse, DeviceRegistration, LoginRequest, Permission,
    PositionDto, ProvisionUserRequest, ProvisionUserResponse, UserRole, VisibilityScope,
};
use shared_protocol::messaging::{
    ClientWsEvent, ConversationSummaryDto, ConversationType, CreateConversationRequest,
    ServerWsEvent,
};
use shared_protocol::org::{DepartmentDto, DepartmentUnitType, PresenceStatus, StaffProfileDto};
use std::time::Duration;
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

async fn spawn_test_server() -> (axum::Router, std::net::SocketAddr, tokio::task::JoinHandle<()>) {
    let config = AppConfig {
        max_body_bytes: 5 * 1024 * 1024,
        ..AppConfig::default()
    };
    let security = SecurityContext::from_config(&config).unwrap();
    let mem = MemoryStore::new();
    mem.seed_dev_defaults(&security.envelope).await.unwrap();
    let app = build_router(AppState::new_memory(config, mem, security));

    let listener = TcpListener::bind("127.0.0.1:0").await.unwrap();
    let addr = listener.local_addr().unwrap();
    let server_app = app.clone();
    let task = tokio::spawn(async move {
        let _ = axum::serve(listener, server_app).await;
    });
    (app, addr, task)
}

async fn login_admin(app: &axum::Router) -> AuthResponse {
    let (status, json) = json_call(
        app,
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
                    machine_name: "IT-ADMIN".to_string(),
                    os_platform: "windows".to_string(),
                    app_version: "0.1.0".to_string(),
                },
            })
            .unwrap(),
        ),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    serde_json::from_value(json).unwrap()
}

#[allow(clippy::too_many_arguments)]
async fn provision_and_activate(
    app: &axum::Router,
    admin_token: &str,
    code: &str,
    full_name: &str,
    department_id: Uuid,
    role: UserRole,
    position_id: Option<Uuid>,
    vis_override: Option<VisibilityScope>,
    vis_depts: Option<Vec<Uuid>>,
) -> AuthResponse {
    let (status, prov_json) = json_call(
        app,
        "POST",
        "/api/v1/admin/users",
        Some(admin_token),
        Some(
            serde_json::to_value(ProvisionUserRequest {
                employee_code: code.to_string(),
                full_name: full_name.to_string(),
                title: "Nhân viên test".to_string(),
                department_id,
                role,
                activation_ttl_hours: Some(24),
                position_id,
                visibility_scope_override: vis_override,
                visible_department_ids_override: vis_depts,
                storage_quota_bytes: None,
            })
            .unwrap(),
        ),
    )
    .await;
    assert_eq!(status, StatusCode::OK, "provision failed: {prov_json}");
    let prov: ProvisionUserResponse = serde_json::from_value(prov_json).unwrap();

    let (act_status, act_json) = json_call(
        app,
        "POST",
        "/api/v1/auth/activate",
        None,
        Some(
            serde_json::to_value(ActivateAccountRequest {
                employee_code: code.to_string(),
                activation_code: prov.activation_code,
                new_password: "Hospital#Password9".to_string(),
                device: DeviceRegistration {
                    device_id: Uuid::now_v7(),
                    machine_name: format!("PC-{code}"),
                    os_platform: "windows".to_string(),
                    app_version: "0.1.0".to_string(),
                },
            })
            .unwrap(),
        ),
    )
    .await;
    assert_eq!(act_status, StatusCode::OK, "activate failed: {act_json}");
    serde_json::from_value(act_json).unwrap()
}

#[tokio::test]
async fn presence_avatar_org_crud_rbac_and_visibility_flow() {
    let (app, addr, server_task) = spawn_test_server().await;
    let admin = login_admin(&app).await;
    assert_eq!(admin.effective_visibility_scope, VisibilityScope::AllHospital);
    assert!(admin.permissions.contains(&Permission::ManagePositions));

    // 1. Org unit CRUD: create Khoa/Phong/Trung tam + parent-child + auto chat room
    let (st, root_json) = json_call(
        &app,
        "POST",
        "/api/v1/admin/departments",
        Some(&admin.access_token),
        Some(serde_json::json!({
            "code": "KHOI_NOI",
            "name": "Trung tâm Nội khoa",
            "unit_type": "trung_tam",
            "description": "Khối chuyên khoa nội",
            "sort_order": 20,
            "auto_create_room": true
        })),
    )
    .await;
    assert_eq!(st, StatusCode::OK);
    let center: DepartmentDto = serde_json::from_value(root_json).unwrap();
    assert_eq!(center.unit_type, DepartmentUnitType::TrungTam);

    let (st, child_json) = json_call(
        &app,
        "POST",
        "/api/v1/admin/departments",
        Some(&admin.access_token),
        Some(serde_json::json!({
            "parent_id": center.id,
            "code": "NOI_TIM",
            "name": "Khoa Nội Tim mạch",
            "unit_type": "khoa",
            "sort_order": 21
        })),
    )
    .await;
    assert_eq!(st, StatusCode::OK);
    let child_dept: DepartmentDto = serde_json::from_value(child_json).unwrap();

    let (st, other_json) = json_call(
        &app,
        "POST",
        "/api/v1/admin/departments",
        Some(&admin.access_token),
        Some(serde_json::json!({
            "code": "PHONG_TC",
            "name": "Phòng Tài chính",
            "unit_type": "phong",
            "sort_order": 22
        })),
    )
    .await;
    assert_eq!(st, StatusCode::OK);
    let other_dept: DepartmentDto = serde_json::from_value(other_json).unwrap();

    // Cycle check: cannot make center a child of its own child
    let (cycle_st, _) = json_call(
        &app,
        "PUT",
        &format!("/api/v1/admin/departments/{}", center.id),
        Some(&admin.access_token),
        Some(serde_json::json!({
            "parent_id": child_dept.id,
            "code": "KHOI_NOI",
            "name": "Trung tâm Nội khoa",
            "unit_type": "trung_tam"
        })),
    )
    .await;
    assert_eq!(cycle_st, StatusCode::BAD_REQUEST);

    // Delete center with child -> 409 Conflict
    let (del_child_conflict, _) = json_call(
        &app,
        "DELETE",
        &format!("/api/v1/admin/departments/{}", center.id),
        Some(&admin.access_token),
        None,
    )
    .await;
    assert_eq!(del_child_conflict, StatusCode::CONFLICT);

    // Create & delete empty temp department
    let (st, temp_json) = json_call(
        &app,
        "POST",
        "/api/v1/admin/departments",
        Some(&admin.access_token),
        Some(serde_json::json!({
            "code": "TEMP_UNIT",
            "name": "Tổ trực tạm",
            "unit_type": "to_truc",
            "auto_create_room": false
        })),
    )
    .await;
    assert_eq!(st, StatusCode::OK);
    let temp_dept: DepartmentDto = serde_json::from_value(temp_json).unwrap();
    let (del_ok, _) = json_call(
        &app,
        "DELETE",
        &format!("/api/v1/admin/departments/{}", temp_dept.id),
        Some(&admin.access_token),
        None,
    )
    .await;
    assert_eq!(del_ok, StatusCode::OK);

    // 2. Dynamic Position RBAC
    let (st, pos_list_json) = json_call(
        &app,
        "GET",
        "/api/v1/admin/positions",
        Some(&admin.access_token),
        None,
    )
    .await;
    assert_eq!(st, StatusCode::OK);
    let system_positions: Vec<PositionDto> = serde_json::from_value(pos_list_json).unwrap();
    assert!(system_positions.len() >= 8);

    // System position cannot be deleted
    let (del_sys, _) = json_call(
        &app,
        "DELETE",
        &format!("/api/v1/admin/positions/{}", shared_protocol::auth::POS_DOCTOR),
        Some(&admin.access_token),
        None,
    )
    .await;
    assert_eq!(del_sys, StatusCode::BAD_REQUEST);

    // Custom position with manage_departments ONLY (no manage_users)
    let (st, custom_pos_json) = json_call(
        &app,
        "POST",
        "/api/v1/admin/positions",
        Some(&admin.access_token),
        Some(serde_json::json!({
            "code": "ORG_COORD",
            "name": "Điều phối đơn vị",
            "description": "Chỉ quản lý Khoa/Phòng/Trung tâm",
            "level": 35,
            "permissions": ["manage_departments", "create_group_chat"],
            "default_visibility_scope": "department_tree"
        })),
    )
    .await;
    assert_eq!(st, StatusCode::OK);
    let custom_pos: PositionDto = serde_json::from_value(custom_pos_json).unwrap();

    // Provision users
    let coord = provision_and_activate(
        &app,
        &admin.access_token,
        "DP001",
        "Trần Điều Phối",
        center.id,
        UserRole::Staff,
        Some(custom_pos.id),
        None,
        None,
    )
    .await;
    let doc_child = provision_and_activate(
        &app,
        &admin.access_token,
        "BS010",
        "BS. Tim Mạch",
        child_dept.id,
        UserRole::Doctor,
        None,
        None,
        None,
    )
    .await;
    let doc_peer_child = provision_and_activate(
        &app,
        &admin.access_token,
        "BS011",
        "BS. Tim Mạch 2",
        child_dept.id,
        UserRole::Doctor,
        None,
        None,
        None,
    )
    .await;
    let staff_other = provision_and_activate(
        &app,
        &admin.access_token,
        "TC001",
        "Nguyễn Tài Chính",
        other_dept.id,
        UserRole::Staff,
        None,
        None,
        None,
    )
    .await;

    // Coordinator can manage departments (200) but NOT manage users (403)
    let (coord_dept_st, _) = json_call(
        &app,
        "GET",
        "/api/v1/admin/departments",
        Some(&coord.access_token),
        None,
    )
    .await;
    assert_eq!(coord_dept_st, StatusCode::OK);
    let (coord_users_st, _) = json_call(
        &app,
        "GET",
        "/api/v1/admin/users",
        Some(&coord.access_token),
        None,
    )
    .await;
    assert_eq!(coord_users_st, StatusCode::FORBIDDEN);

    // 3. Visibility scoping on /org/staff and POST /conversations
    // Coordinator has department_tree from center -> sees self + doc_child + doc_peer_child, NOT staff_other
    let (st, staff_json) = json_call(
        &app,
        "GET",
        "/api/v1/org/staff",
        Some(&coord.access_token),
        None,
    )
    .await;
    assert_eq!(st, StatusCode::OK);
    let coord_visible: Vec<StaffProfileDto> = serde_json::from_value(staff_json).unwrap();
    let coord_ids: Vec<Uuid> = coord_visible.iter().map(|s| s.id).collect();
    assert!(coord_ids.contains(&doc_child.user_id));
    assert!(coord_ids.contains(&doc_peer_child.user_id));
    assert!(!coord_ids.contains(&staff_other.user_id));

    // doc_child has same_department -> sees doc_peer_child, NOT coord, NOT staff_other
    let (_, doc_staff_json) = json_call(
        &app,
        "GET",
        "/api/v1/org/staff",
        Some(&doc_child.access_token),
        None,
    )
    .await;
    let doc_visible: Vec<StaffProfileDto> = serde_json::from_value(doc_staff_json).unwrap();
    let doc_ids: Vec<Uuid> = doc_visible.iter().map(|s| s.id).collect();
    assert!(doc_ids.contains(&doc_peer_child.user_id));
    assert!(!doc_ids.contains(&staff_other.user_id));
    assert!(!doc_ids.contains(&coord.user_id));

    // Blocked from creating direct chat with user outside visibility scope
    let (blocked_chat_st, _) = json_call(
        &app,
        "POST",
        "/api/v1/conversations",
        Some(&doc_child.access_token),
        Some(
            serde_json::to_value(CreateConversationRequest {
                conv_type: ConversationType::Direct,
                title: Some("Chat ngoài phạm vi".to_string()),
                member_ids: vec![staff_other.user_id],
                department_id: None,
                is_e2ee: false,
            })
            .unwrap(),
        ),
    )
    .await;
    assert_eq!(blocked_chat_st, StatusCode::FORBIDDEN);

    // Still allowed to read shared hospital announcement room
    let (st, convs_json) = json_call(
        &app,
        "GET",
        "/api/v1/conversations",
        Some(&doc_child.access_token),
        None,
    )
    .await;
    assert_eq!(st, StatusCode::OK);
    let doc_convs: Vec<ConversationSummaryDto> = serde_json::from_value(convs_json).unwrap();
    assert!(doc_convs.iter().any(|c| c.title.as_deref() == Some("Thông báo toàn viện")));
    assert!(doc_convs.iter().any(|c| c.department_id == Some(child_dept.id)));

    // Per-user override: grant doc_child selected_departments = [other_dept]
    let (st, _) = json_call(
        &app,
        "PUT",
        &format!("/api/v1/admin/users/{}", doc_child.user_id),
        Some(&admin.access_token),
        Some(serde_json::json!({
            "full_name": "BS. Tim Mạch",
            "title": "Bác sĩ điều trị",
            "department_id": child_dept.id,
            "role": "doctor",
            "visibility_scope_override": "selected_departments",
            "visible_department_ids_override": [other_dept.id]
        })),
    )
    .await;
    assert_eq!(st, StatusCode::OK);
    let (_, doc_after_ov) = json_call(
        &app,
        "GET",
        "/api/v1/org/staff",
        Some(&doc_child.access_token),
        None,
    )
    .await;
    let ov_list: Vec<StaffProfileDto> = serde_json::from_value(doc_after_ov).unwrap();
    let ov_ids: Vec<Uuid> = ov_list.iter().map(|s| s.id).collect();
    assert!(ov_ids.contains(&staff_other.user_id));
    assert!(ov_ids.contains(&doc_child.user_id));
    assert!(!ov_ids.contains(&doc_peer_child.user_id));

    // Reset doc_child override back to default (same_department)
    let (st, _) = json_call(
        &app,
        "PUT",
        &format!("/api/v1/admin/users/{}", doc_child.user_id),
        Some(&admin.access_token),
        Some(serde_json::json!({
            "full_name": "BS. Tim Mạch",
            "title": "Bác sĩ điều trị",
            "department_id": child_dept.id,
            "role": "doctor",
            "visibility_scope_override": null,
            "visible_department_ids_override": null
        })),
    )
    .await;
    assert_eq!(st, StatusCode::OK);

    // 4. Realtime Presence Snapshot + Update + Visibility filtering
    let (mut peer_ws, _) =
        connect_async(format!("ws://{addr}/api/v1/ws?token={}", doc_peer_child.access_token))
            .await
            .unwrap();
    let (mut other_ws, _) =
        connect_async(format!("ws://{addr}/api/v1/ws?token={}", staff_other.access_token))
            .await
            .unwrap();
    let (mut doc_ws, _) =
        connect_async(format!("ws://{addr}/api/v1/ws?token={}", doc_child.access_token))
            .await
            .unwrap();

    // doc_child should receive PresenceSnapshot containing doc_peer_child, NOT staff_other
    let snap_frame = tokio::time::timeout(Duration::from_secs(2), doc_ws.next())
        .await
        .unwrap()
        .unwrap()
        .unwrap();
    let ServerWsEvent::PresenceSnapshot { statuses } =
        serde_json::from_str::<ServerWsEvent>(&snap_frame.into_text().unwrap()).unwrap()
    else {
        panic!("expected PresenceSnapshot");
    };
    let snap_ids: Vec<Uuid> = statuses.iter().map(|s| s.user_id).collect();
    assert!(snap_ids.contains(&doc_peer_child.user_id));
    assert!(!snap_ids.contains(&staff_other.user_id));

    // doc_child sets presence to OnDuty -> peer receives PresenceUpdate(OnDuty)
    let set_ev = serde_json::to_string(&ClientWsEvent::SetPresence {
        presence: PresenceStatus::OnDuty,
    })
    .unwrap();
    doc_ws.send(WsMessage::Text(set_ev.into())).await.unwrap();

    let mut peer_saw_on_duty = false;
    for _ in 0..6 {
        if let Ok(Some(Ok(WsMessage::Text(txt)))) =
            tokio::time::timeout(Duration::from_secs(1), peer_ws.next()).await
            && let Ok(ServerWsEvent::PresenceUpdate { user_id, presence }) =
                serde_json::from_str::<ServerWsEvent>(&txt)
            && user_id == doc_child.user_id
            && presence == PresenceStatus::OnDuty
        {
            peer_saw_on_duty = true;
            break;
        }
    }
    assert!(peer_saw_on_duty, "peer must see OnDuty presence update");

    // staff_other must NOT receive doc_child's PresenceUpdate
    let other_got_doc_presence = tokio::time::timeout(Duration::from_millis(200), async {
        while let Some(Ok(WsMessage::Text(txt))) = other_ws.next().await {
            if let Ok(ServerWsEvent::PresenceUpdate { user_id, .. }) =
                serde_json::from_str::<ServerWsEvent>(&txt)
                && user_id == doc_child.user_id
            {
                return true;
            }
        }
        false
    })
    .await
    .unwrap_or(false);
    assert!(!other_got_doc_presence, "unauthorized user must not receive presence update");

    // 5. Avatar upload validation, fetch, broadcast & delete
    let valid_png = vec![0x89, b'P', b'N', b'G', 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 0, 1, 2, 3, 4];
    let b64_png = STANDARD.encode(&valid_png);

    // Reject disguised executable
    let (bad_st, _) = json_call(
        &app,
        "PUT",
        "/api/v1/users/me/avatar",
        Some(&doc_child.access_token),
        Some(serde_json::json!({
            "filename": "fake.png",
            "content_base64": STANDARD.encode(b"MZ\x90\x00\x03\x00\x00\x00")
        })),
    )
    .await;
    assert_eq!(bad_st, StatusCode::BAD_REQUEST);

    // Reject PDF as avatar
    let (pdf_st, _) = json_call(
        &app,
        "PUT",
        "/api/v1/users/me/avatar",
        Some(&doc_child.access_token),
        Some(serde_json::json!({
            "filename": "report.pdf",
            "content_base64": STANDARD.encode(b"%PDF-1.7\n")
        })),
    )
    .await;
    assert_eq!(pdf_st, StatusCode::BAD_REQUEST);

    // Reject > 2 MiB avatar
    let mut big = vec![0x89, b'P', b'N', b'G', 0x0D, 0x0A, 0x1A, 0x0A];
    big.resize(2 * 1024 * 1024 + 16, 0);
    let (big_st, _) = json_call(
        &app,
        "PUT",
        "/api/v1/users/me/avatar",
        Some(&doc_child.access_token),
        Some(serde_json::json!({
            "filename": "big.png",
            "content_base64": STANDARD.encode(&big)
        })),
    )
    .await;
    assert_eq!(big_st, StatusCode::PAYLOAD_TOO_LARGE);

    // Valid upload succeeds
    let (ok_st, av_meta) = json_call(
        &app,
        "PUT",
        "/api/v1/users/me/avatar",
        Some(&doc_child.access_token),
        Some(serde_json::json!({
            "filename": "avatar.png",
            "content_base64": b64_png
        })),
    )
    .await;
    assert_eq!(ok_st, StatusCode::OK);
    assert_eq!(av_meta["avatar_version"], 1);

    // Same-department peer fetches avatar OK; outside user gets 403
    let (peer_av_st, peer_av_json) = json_call(
        &app,
        "GET",
        &format!("/api/v1/users/{}/avatar", doc_child.user_id),
        Some(&doc_peer_child.access_token),
        None,
    )
    .await;
    assert_eq!(peer_av_st, StatusCode::OK);
    assert_eq!(peer_av_json["content_base64"], b64_png);

    let (other_av_st, _) = json_call(
        &app,
        "GET",
        &format!("/api/v1/users/{}/avatar", doc_child.user_id),
        Some(&staff_other.access_token),
        None,
    )
    .await;
    assert_eq!(other_av_st, StatusCode::FORBIDDEN);

    // Peer also receives AvatarUpdated WS event
    let mut peer_saw_avatar = false;
    for _ in 0..6 {
        if let Ok(Some(Ok(WsMessage::Text(txt)))) =
            tokio::time::timeout(Duration::from_secs(1), peer_ws.next()).await
            && let Ok(ServerWsEvent::AvatarUpdated {
                user_id,
                avatar_version,
            }) = serde_json::from_str::<ServerWsEvent>(&txt)
            && user_id == doc_child.user_id
            && avatar_version == 1
        {
            peer_saw_avatar = true;
            break;
        }
    }
    assert!(peer_saw_avatar, "peer must receive AvatarUpdated event");

    // Delete avatar -> version 0 & GET 404
    let (del_av_st, del_av_json) = json_call(
        &app,
        "DELETE",
        "/api/v1/users/me/avatar",
        Some(&doc_child.access_token),
        None,
    )
    .await;
    assert_eq!(del_av_st, StatusCode::OK);
    assert_eq!(del_av_json["avatar_version"], 0);

    let (get_gone, _) = json_call(
        &app,
        "GET",
        &format!("/api/v1/users/{}/avatar", doc_child.user_id),
        Some(&doc_peer_child.access_token),
        None,
    )
    .await;
    assert_eq!(get_gone, StatusCode::NOT_FOUND);

    server_task.abort();
}
