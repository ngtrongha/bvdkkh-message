use crate::error::AppError;
use crate::modules::access::{
    assert_conversation_member, build_connected_user_meta, build_presence_snapshot_for_viewer,
    can_see_user, compute_visible_department_ids, get_user_department_id,
    load_all_departments, load_all_departments_cached, notify_visible_users_about_presence,
    resolve_user_access,
};
use crate::modules::audit::record_audit_event;
use crate::security::{AccessTokenClaims, RequireAuth, extract_bearer_claims};
use crate::state::AppState;
use crate::store::DataStore;
use axum::{
    Json,
    extract::{
        Path, Query, State,
        ws::{Message, WebSocket, WebSocketUpgrade},
    },
    http::HeaderMap,
    response::IntoResponse,
};
use chrono::Utc;
use futures_util::{SinkExt, StreamExt};
use serde::{Deserialize, Serialize};
use shared_protocol::auth::{Permission, UserRole};
use shared_protocol::crypto::{EnvelopePayload, normalize_vietnamese};
use shared_protocol::messaging::{
    AddConversationMembersRequest, ClientWsEvent, ConversationMemberDto, ConversationSummaryDto,
    ConversationType, CreateConversationRequest, MessageKind, MessageReactionDto, ReactionRequest,
    SendMessageHttpRequest, ServerWsEvent, SyncMessageItem,
};
use shared_protocol::org::PresenceStatus;
use sqlx::Row;
use uuid::Uuid;

#[derive(Deserialize)]
pub struct MessagesQuery {
    pub after_seq_id: Option<i64>,
    pub before_seq_id: Option<i64>,
    pub limit: Option<i64>,
}

#[derive(Deserialize)]
pub struct SearchQuery {
    pub q: String,
    pub limit: Option<usize>,
}

#[derive(Deserialize)]
pub struct WsQuery {
    pub token: Option<String>,
}

#[derive(Serialize)]
pub struct RecallResponse {
    pub conversation_id: Uuid,
    pub message_id: Uuid,
    pub recalled_at: chrono::DateTime<Utc>,
}

pub async fn list_conversations(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
) -> Result<Json<Vec<ConversationSummaryDto>>, AppError> {
    match &state.store {
        DataStore::Memory(mem) => Ok(Json(mem.list_conversations(claims.sub).await)),
        DataStore::Postgres(pool) => {
            let rows = sqlx::query(
                r#"
                SELECT c.id, c.type, c.title, c.department_id, c.is_e2ee, c.last_seq_id,
                       GREATEST(0, c.last_seq_id - m.last_read_seq_id)::bigint AS unread_count,
                       c.updated_at,
                       (SELECT COUNT(*)::int FROM conversation_members cm2 WHERE cm2.conversation_id = c.id) AS member_count,
                       (
                         SELECT cm3.user_id FROM conversation_members cm3
                         WHERE cm3.conversation_id = c.id AND cm3.user_id <> $1
                         LIMIT 1
                       ) AS peer_user_id,
                       (
                         SELECT u.full_name FROM conversation_members cm3
                         INNER JOIN users u ON u.id = cm3.user_id
                         WHERE cm3.conversation_id = c.id AND cm3.user_id <> $1
                         LIMIT 1
                       ) AS peer_full_name,
                       lm.kind AS last_kind,
                       lm.is_urgent AS last_is_urgent,
                       lm.recalled_at AS last_recalled_at,
                       lm.body_ciphertext AS last_ciphertext,
                       lm.body_nonce AS last_nonce,
                       lm.key_version AS last_key_version,
                       lm.created_at AS last_created_at
                FROM conversations c
                INNER JOIN conversation_members m ON m.conversation_id = c.id
                LEFT JOIN LATERAL (
                    SELECT kind, is_urgent, recalled_at, body_ciphertext, body_nonce, key_version, created_at
                    FROM messages
                    WHERE conversation_id = c.id
                    ORDER BY seq_id DESC
                    LIMIT 1
                ) lm ON TRUE
                WHERE m.user_id = $1
                  AND NOT (
                    c.type = 'direct'
                    AND (SELECT COUNT(*) FROM conversation_members cm WHERE cm.conversation_id = c.id) <= 1
                  )
                ORDER BY COALESCE(lm.created_at, c.updated_at) DESC
                "#,
            )
            .bind(claims.sub)
            .fetch_all(pool)
            .await
            .map_err(|e| AppError::Internal(format!("list conversations failed: {e}")))?;

            let items = rows
                .into_iter()
                .map(|r| {
                    let conv_type = ConversationType::from_db_str(&r.get::<String, _>("type"));
                    let member_count = r.get::<i32, _>("member_count").max(1) as u32;
                    let is_pair = member_count == 2
                        && matches!(conv_type, ConversationType::Direct | ConversationType::SecretE2ee);
                    let peer_user_id: Option<Uuid> = if is_pair { r.get("peer_user_id") } else { None };
                    let peer_name: Option<String> = r.get("peer_full_name");
                    let raw_title: Option<String> = r.get("title");
                    let title = if conv_type == ConversationType::Direct {
                        peer_name.or(raw_title)
                    } else {
                        raw_title
                    };
                    let last_kind_str: Option<String> = r.get("last_kind");
                    let last_recalled: Option<chrono::DateTime<Utc>> = r.get("last_recalled_at");
                    let last_is_urgent: Option<bool> = r.get("last_is_urgent");
                    let last_preview = last_kind_str.as_deref().and_then(|kind_raw| {
                        let kind = MessageKind::from_db_str(kind_raw);
                        if last_recalled.is_some() || kind == MessageKind::Recalled {
                            return Some("Tin nhắn đã thu hồi".to_string());
                        }
                        let ct: Option<Vec<u8>> = r.get("last_ciphertext");
                        let nonce: Option<Vec<u8>> = r.get("last_nonce");
                        let kv: Option<i16> = r.get("last_key_version");
                        let (Some(ct), Some(nonce), Some(kv)) = (ct, nonce, kv) else {
                            return None;
                        };
                        let plain = state
                            .security
                            .envelope
                            .decrypt(&EnvelopePayload {
                                key_version: kv as u16,
                                nonce,
                                ciphertext: ct,
                            })
                            .ok()?;
                        let text = String::from_utf8(plain).ok()?;
                        Some(match kind {
                            MessageKind::Image => "[Hình ảnh]".to_string(),
                            MessageKind::File => {
                                let name = serde_json::from_str::<serde_json::Value>(&text)
                                    .ok()
                                    .and_then(|v| {
                                        v.get("file_name")
                                            .and_then(|n| n.as_str())
                                            .map(str::to_string)
                                    })
                                    .unwrap_or_else(|| "tệp đính kèm".to_string());
                                format!("[Tệp] {name}")
                            }
                            MessageKind::Voice => "[Tin nhắn thoại]".to_string(),
                            _ if last_is_urgent.unwrap_or(false) => format!("[KHẨN] {text}"),
                            _ => text,
                        })
                    });
                    let last_created: Option<chrono::DateTime<Utc>> = r.get("last_created_at");
                    ConversationSummaryDto {
                        id: r.get("id"),
                        conv_type,
                        title,
                        department_id: r.get("department_id"),
                        is_e2ee: r.get("is_e2ee"),
                        last_seq_id: r.get("last_seq_id"),
                        last_message_preview: last_preview,
                        last_message_at: last_created.or_else(|| Some(r.get("updated_at"))),
                        member_count,
                        peer_user_id,
                        unread_count: r.get::<i64, _>("unread_count").max(0) as u32,
                    }
                })
                .collect();

            Ok(Json(items))
        }
    }
}

pub async fn create_conversation(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Json(req): Json<CreateConversationRequest>,
) -> Result<Json<ConversationSummaryDto>, AppError> {
    let viewer = resolve_user_access(&state, claims.sub).await?;

    // Check RBAC permissions for room creation
    match req.conv_type {
        ConversationType::Department => {
            let allowed = viewer.has_permission(Permission::CreateDepartmentRoom)
                || viewer.has_permission(Permission::BroadcastAllHospital)
                || viewer.has_permission(Permission::ManageDepartments);
            if !allowed {
                return Err(AppError::Forbidden(
                    "Missing permission to create a department room".to_string(),
                ));
            }
        }
        ConversationType::Group => {
            if !viewer.has_permission(Permission::CreateGroupChat)
                && !viewer.has_permission(Permission::ManageDepartments)
            {
                return Err(AppError::Forbidden(
                    "Missing permission to create a group conversation".to_string(),
                ));
            }
        }
        ConversationType::Direct | ConversationType::SecretE2ee => {}
    }

    // Enforce visibility policy for every invited member
    let target_ids: Vec<Uuid> = req
        .member_ids
        .iter()
        .copied()
        .filter(|id| *id != claims.sub)
        .collect();
    if req.conv_type == ConversationType::Direct && target_ids.len() != 1 {
        return Err(AppError::BadRequest(
            "Không thể tự nhắn tin cho chính mình; cần chọn 1 người nhận khác".to_string(),
        ));
    }
    if req.conv_type == ConversationType::SecretE2ee && target_ids.is_empty() {
        return Err(AppError::BadRequest(
            "Không thể tự tạo hội thoại bí mật với chính mình".to_string(),
        ));
    }
    if !target_ids.is_empty() {
        let all_depts = load_all_departments(&state).await?;
        let visible_depts = compute_visible_department_ids(&viewer, &all_depts);
        for target_id in target_ids {
            let target_dept = get_user_department_id(&state, target_id)
                .await
                .ok_or_else(|| AppError::NotFound("Target user not found".to_string()))?;
            if !can_see_user(&viewer, target_id, target_dept, &visible_depts) {
                return Err(AppError::Forbidden(
                    "You are not allowed to start a conversation with this user".to_string(),
                ));
            }
        }
    }

    let summary = match &state.store {
        DataStore::Memory(mem) => {
            mem.create_conversation(
                claims.sub,
                req.conv_type,
                req.title,
                req.member_ids,
                req.department_id,
                req.is_e2ee,
            )
            .await?
        }
        DataStore::Postgres(pool) => {
            let mut all_members = req.member_ids;
            if !all_members.contains(&claims.sub) {
                all_members.push(claims.sub);
            }
            all_members.sort();
            all_members.dedup();

            // Reuse existing direct conversation between the exact same two users
            if req.conv_type == ConversationType::Direct && all_members.len() == 2 {
                let peer_id = all_members.iter().copied().find(|id| *id != claims.sub).unwrap();
                let existing = sqlx::query(
                    r#"
                    SELECT c.id, c.type, c.title, c.department_id, c.is_e2ee, c.last_seq_id, c.updated_at,
                           u.full_name AS peer_name
                    FROM conversations c
                    INNER JOIN conversation_members m1 ON m1.conversation_id = c.id AND m1.user_id = $1
                    INNER JOIN conversation_members m2 ON m2.conversation_id = c.id AND m2.user_id = $2
                    INNER JOIN users u ON u.id = $2
                    WHERE c.type = 'direct'
                      AND (SELECT COUNT(*) FROM conversation_members cm WHERE cm.conversation_id = c.id) = 2
                    LIMIT 1
                    "#,
                )
                .bind(claims.sub)
                .bind(peer_id)
                .fetch_optional(pool)
                .await
                .map_err(|e| AppError::Internal(format!("lookup direct conv failed: {e}")))?;

                if let Some(r) = existing {
                    return Ok(Json(ConversationSummaryDto {
                        id: r.get("id"),
                        conv_type: ConversationType::Direct,
                        title: r.get::<Option<String>, _>("peer_name").or_else(|| r.get("title")),
                        department_id: r.get("department_id"),
                        is_e2ee: r.get("is_e2ee"),
                        last_seq_id: r.get("last_seq_id"),
                        last_message_preview: None,
                        last_message_at: Some(r.get("updated_at")),
                        member_count: 2,
                        peer_user_id: Some(peer_id),
                        unread_count: 0,
                    }));
                }
            }

            let id = Uuid::now_v7();
            let mut tx = pool
                .begin()
                .await
                .map_err(|e| AppError::Internal(format!("begin tx failed: {e}")))?;

            sqlx::query(
                r#"
                INSERT INTO conversations (id, type, title, department_id, is_e2ee, created_by)
                VALUES ($1, $2, $3, $4, $5, $6)
                "#,
            )
            .bind(id)
            .bind(req.conv_type.as_str())
            .bind(&req.title)
            .bind(req.department_id)
            .bind(req.is_e2ee)
            .bind(claims.sub)
            .execute(&mut *tx)
            .await
            .map_err(|e| AppError::Internal(format!("create conversation failed: {e}")))?;

            for uid in &all_members {
                let role = if *uid == claims.sub { "owner" } else { "member" };
                sqlx::query(
                    "INSERT INTO conversation_members (conversation_id, user_id, role) VALUES ($1, $2, $3) ON CONFLICT DO NOTHING",
                )
                .bind(id)
                .bind(uid)
                .bind(role)
                .execute(&mut *tx)
                .await
                .map_err(|e| AppError::Internal(format!("add member failed: {e}")))?;
            }

            let peer_user_id = if matches!(
                req.conv_type,
                ConversationType::Direct | ConversationType::SecretE2ee
            ) && all_members.len() == 2
            {
                all_members.iter().copied().find(|uid| *uid != claims.sub)
            } else {
                None
            };
            let display_title = if req.conv_type == ConversationType::Direct
                && let Some(pid) = peer_user_id
            {
                sqlx::query_scalar::<_, String>("SELECT full_name FROM users WHERE id = $1")
                    .bind(pid)
                    .fetch_optional(&mut *tx)
                    .await
                    .ok()
                    .flatten()
                    .or(req.title)
            } else {
                req.title
            };

            tx.commit()
                .await
                .map_err(|e| AppError::Internal(format!("commit conversation failed: {e}")))?;

            ConversationSummaryDto {
                id,
                conv_type: req.conv_type,
                title: display_title,
                department_id: req.department_id,
                is_e2ee: req.is_e2ee,
                last_seq_id: 0,
                last_message_preview: None,
                last_message_at: None,
                member_count: all_members.len() as u32,
                peer_user_id,
                unread_count: 0,
            }
        }
    };

    Ok(Json(summary))
}

async fn load_pg_conversation_members(
    state: &AppState,
    pool: &sqlx::PgPool,
    conversation_id: Uuid,
) -> Result<Vec<ConversationMemberDto>, AppError> {
    let rows = sqlx::query(
        r#"
        SELECT u.id AS user_id, u.employee_code, u.full_name, u.title, u.department_id,
               u.role, cm.role AS member_role, u.avatar_version, u.presence_preference
        FROM conversation_members cm
        INNER JOIN users u ON u.id = cm.user_id
        WHERE cm.conversation_id = $1
        ORDER BY (cm.role = 'owner') DESC, u.full_name ASC
        "#,
    )
    .bind(conversation_id)
    .fetch_all(pool)
    .await
    .map_err(|e| AppError::Internal(format!("list conversation members failed: {e}")))?;

    let mut out = Vec::with_capacity(rows.len());
    for r in rows {
        let uid: Uuid = r.get("user_id");
        let live = state.hub.presence_of(uid).await;
        let pref = PresenceStatus::from_db_str(&r.get::<String, _>("presence_preference"));
        let presence = if live == PresenceStatus::Offline {
            if state.hub.is_online(uid).await {
                pref
            } else {
                PresenceStatus::Offline
            }
        } else {
            live
        };
        out.push(ConversationMemberDto {
            user_id: uid,
            employee_code: r.get("employee_code"),
            full_name: r.get("full_name"),
            title: r.get("title"),
            department_id: r.get("department_id"),
            role: UserRole::from_db_str(&r.get::<String, _>("role")),
            member_role: r.get("member_role"),
            presence,
            avatar_version: r.get("avatar_version"),
        });
    }
    Ok(out)
}

pub async fn list_members(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Path(conversation_id): Path<Uuid>,
) -> Result<Json<Vec<ConversationMemberDto>>, AppError> {
    let mut members = match &state.store {
        DataStore::Memory(mem) => {
            mem.list_conversation_members(claims.sub, conversation_id)
                .await?
        }
        DataStore::Postgres(pool) => {
            let is_member: Option<i32> = sqlx::query_scalar(
                "SELECT 1 FROM conversation_members WHERE conversation_id = $1 AND user_id = $2",
            )
            .bind(conversation_id)
            .bind(claims.sub)
            .fetch_optional(pool)
            .await
            .map_err(|e| AppError::Internal(format!("membership check failed: {e}")))?;
            if is_member.is_none() {
                return Err(AppError::Forbidden(
                    "Not a member of this conversation".to_string(),
                ));
            }
            load_pg_conversation_members(&state, pool, conversation_id).await?
        }
    };

    if matches!(&state.store, DataStore::Memory(_)) {
        for m in &mut members {
            let live = state.hub.presence_of(m.user_id).await;
            m.presence = if live == PresenceStatus::Offline {
                if state.hub.is_online(m.user_id).await {
                    m.presence
                } else {
                    PresenceStatus::Offline
                }
            } else {
                live
            };
        }
    }

    Ok(Json(members))
}

pub async fn add_members(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Path(conversation_id): Path<Uuid>,
    Json(req): Json<AddConversationMembersRequest>,
) -> Result<Json<Vec<ConversationMemberDto>>, AppError> {
    let mut new_ids: Vec<Uuid> = req
        .member_ids
        .into_iter()
        .filter(|id| *id != claims.sub)
        .collect();
    new_ids.sort();
    new_ids.dedup();
    if new_ids.is_empty() {
        return Err(AppError::BadRequest(
            "Vui lòng chọn ít nhất 1 thành viên để thêm vào nhóm".to_string(),
        ));
    }

    let viewer = resolve_user_access(&state, claims.sub).await?;
    let all_depts = load_all_departments(&state).await?;
    let visible_depts = compute_visible_department_ids(&viewer, &all_depts);
    for target_id in &new_ids {
        let target_dept = get_user_department_id(&state, *target_id)
            .await
            .ok_or_else(|| AppError::NotFound("Target user not found".to_string()))?;
        if !can_see_user(&viewer, *target_id, target_dept, &visible_depts) {
            return Err(AppError::Forbidden(
                "You are not allowed to add this user".to_string(),
            ));
        }
    }

    let members = match &state.store {
        DataStore::Memory(mem) => {
            mem.add_conversation_members(claims.sub, conversation_id, &new_ids)
                .await?
        }
        DataStore::Postgres(pool) => {
            let conv_type_opt: Option<String> =
                sqlx::query_scalar("SELECT type FROM conversations WHERE id = $1")
                    .bind(conversation_id)
                    .fetch_optional(pool)
                    .await
                    .map_err(|e| AppError::Internal(format!("lookup conversation failed: {e}")))?;
            let conv_type_str = conv_type_opt
                .ok_or_else(|| AppError::NotFound("Conversation not found".to_string()))?;
            if ConversationType::from_db_str(&conv_type_str) == ConversationType::Direct {
                return Err(AppError::BadRequest(
                    "Không thể thêm thành viên vào cuộc trò chuyện cá nhân 1-1".to_string(),
                ));
            }
            let is_member: Option<i32> = sqlx::query_scalar(
                "SELECT 1 FROM conversation_members WHERE conversation_id = $1 AND user_id = $2",
            )
            .bind(conversation_id)
            .bind(claims.sub)
            .fetch_optional(pool)
            .await
            .map_err(|e| AppError::Internal(format!("membership check failed: {e}")))?;
            if is_member.is_none() {
                return Err(AppError::Forbidden(
                    "Not a member of this conversation".to_string(),
                ));
            }
            for uid in &new_ids {
                sqlx::query(
                    "INSERT INTO conversation_members (conversation_id, user_id, role) VALUES ($1, $2, 'member') ON CONFLICT DO NOTHING",
                )
                .bind(conversation_id)
                .bind(uid)
                .execute(pool)
                .await
                .map_err(|e| AppError::Internal(format!("add member failed: {e}")))?;
            }
            let _ = sqlx::query("UPDATE conversations SET updated_at = NOW() WHERE id = $1")
                .bind(conversation_id)
                .execute(pool)
                .await;
            load_pg_conversation_members(&state, pool, conversation_id).await?
        }
    };

    let _ = record_audit_event(
        &state.store,
        Some(claims.sub),
        Some(claims.dev),
        "chat.add_members",
        "conversation",
        Some(conversation_id),
        serde_json::json!({ "added_count": new_ids.len() }),
    )
    .await;

    Ok(Json(members))
}

pub async fn remove_member(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Path((conversation_id, target_user_id)): Path<(Uuid, Uuid)>,
) -> Result<Json<Vec<ConversationMemberDto>>, AppError> {
    let members = match &state.store {
        DataStore::Memory(mem) => {
            mem.remove_conversation_member(
                claims.sub,
                claims.role.is_admin(),
                conversation_id,
                target_user_id,
            )
            .await?
        }
        DataStore::Postgres(pool) => {
            let conv_type_opt: Option<String> =
                sqlx::query_scalar("SELECT type FROM conversations WHERE id = $1")
                    .bind(conversation_id)
                    .fetch_optional(pool)
                    .await
                    .map_err(|e| AppError::Internal(format!("lookup conversation failed: {e}")))?;
            let conv_type_str = conv_type_opt
                .ok_or_else(|| AppError::NotFound("Conversation not found".to_string()))?;
            if ConversationType::from_db_str(&conv_type_str) == ConversationType::Direct {
                return Err(AppError::BadRequest(
                    "Không thể xóa thành viên khỏi cuộc trò chuyện cá nhân 1-1".to_string(),
                ));
            }
            let caller_role: Option<String> = sqlx::query_scalar(
                "SELECT role FROM conversation_members WHERE conversation_id = $1 AND user_id = $2",
            )
            .bind(conversation_id)
            .bind(claims.sub)
            .fetch_optional(pool)
            .await
            .map_err(|e| AppError::Internal(format!("membership check failed: {e}")))?;
            let Some(caller_member_role) = caller_role else {
                return Err(AppError::Forbidden(
                    "Not a member of this conversation".to_string(),
                ));
            };
            let is_self = target_user_id == claims.sub;
            if !is_self && caller_member_role != "owner" && !claims.role.is_admin() {
                return Err(AppError::Forbidden(
                    "Chỉ trưởng nhóm hoặc quản trị viên mới có quyền xóa thành viên".to_string(),
                ));
            }
            sqlx::query(
                "DELETE FROM conversation_members WHERE conversation_id = $1 AND user_id = $2",
            )
            .bind(conversation_id)
            .bind(target_user_id)
            .execute(pool)
            .await
            .map_err(|e| AppError::Internal(format!("remove member failed: {e}")))?;
            let _ = sqlx::query("UPDATE conversations SET updated_at = NOW() WHERE id = $1")
                .bind(conversation_id)
                .execute(pool)
                .await;
            if is_self {
                Vec::new()
            } else {
                load_pg_conversation_members(&state, pool, conversation_id).await?
            }
        }
    };

    let _ = record_audit_event(
        &state.store,
        Some(claims.sub),
        Some(claims.dev),
        "chat.remove_member",
        "conversation",
        Some(conversation_id),
        serde_json::json!({ "target_user_id": target_user_id }),
    )
    .await;

    Ok(Json(members))
}

#[allow(clippy::too_many_arguments)]
async fn persist_and_fanout_message(
    state: &AppState,
    sender_id: Uuid,
    conversation_id: Uuid,
    client_msg_id: Uuid,
    kind: MessageKind,
    body: &str,
    reply_to_id: Option<Uuid>,
    is_urgent: bool,
) -> Result<SyncMessageItem, AppError> {
    let (item, members) = match &state.store {
        DataStore::Memory(mem) => {
            mem.save_message(
                &state.security.envelope,
                conversation_id,
                sender_id,
                client_msg_id,
                kind,
                body,
                reply_to_id,
                is_urgent,
            )
            .await?
        }
        DataStore::Postgres(pool) => {
            let is_member: Option<i32> = sqlx::query_scalar(
                "SELECT 1 FROM conversation_members WHERE conversation_id = $1 AND user_id = $2",
            )
            .bind(conversation_id)
            .bind(sender_id)
            .fetch_optional(pool)
            .await
            .map_err(|e| AppError::Internal(format!("membership check failed: {e}")))?;
            if is_member.is_none() {
                return Err(AppError::Forbidden(
                    "Not a member of this conversation".to_string(),
                ));
            }

            let sender_name: String =
                sqlx::query_scalar("SELECT full_name FROM users WHERE id = $1")
                    .bind(sender_id)
                    .fetch_one(pool)
                    .await
                    .unwrap_or_else(|_| "Unknown".to_string());

            let encrypted = state.security.envelope.encrypt(body.as_bytes())?;
            let mut tx = pool
                .begin()
                .await
                .map_err(|e| AppError::Internal(format!("begin tx failed: {e}")))?;

            // Idempotency: check if (sender_id, client_msg_id) already exists BEFORE
            // advancing conversations.last_seq_id so retries never leave sequence gaps
            // or broadcast phantom message IDs.
            let existing_row = sqlx::query(
                r#"
                SELECT id, seq_id, kind, reply_to_id, is_urgent, recalled_at, created_at
                FROM messages
                WHERE sender_id = $1 AND client_msg_id = $2
                "#,
            )
            .bind(sender_id)
            .bind(client_msg_id)
            .fetch_optional(&mut *tx)
            .await
            .map_err(|e| AppError::Internal(format!("idempotency lookup failed: {e}")))?;

            if let Some(r) = existing_row {
                tx.commit()
                    .await
                    .map_err(|e| AppError::Internal(format!("commit idempotent read failed: {e}")))?;
                return Ok(SyncMessageItem {
                    id: r.get("id"),
                    conversation_id,
                    seq_id: r.get("seq_id"),
                    client_msg_id,
                    sender_id,
                    sender_name,
                    kind: MessageKind::from_db_str(&r.get::<String, _>("kind")),
                    body: body.to_string(),
                    reply_to_id: r.get("reply_to_id"),
                    is_urgent: r.get("is_urgent"),
                    recalled_at: r.get("recalled_at"),
                    created_at: r.get("created_at"),
                });
            }

            let is_e2ee: bool = sqlx::query_scalar(
                "SELECT is_e2ee FROM conversations WHERE id = $1 FOR UPDATE",
            )
            .bind(conversation_id)
            .fetch_optional(&mut *tx)
            .await
            .map_err(|e| AppError::Internal(format!("lookup conversation e2ee flag failed: {e}")))?
            .unwrap_or(false);
            let normalized: Option<String> = if is_e2ee {
                None
            } else {
                Some(normalize_vietnamese(body))
            };

            let seq_id: i64 = sqlx::query_scalar(
                "UPDATE conversations SET last_seq_id = last_seq_id + 1, updated_at = NOW() WHERE id = $1 RETURNING last_seq_id",
            )
            .bind(conversation_id)
            .fetch_one(&mut *tx)
            .await
            .map_err(|e| AppError::Internal(format!("advance seq_id failed: {e}")))?;

            let msg_id = Uuid::now_v7();
            let now = Utc::now();
            sqlx::query(
                r#"
                INSERT INTO messages (id, conversation_id, seq_id, client_msg_id, sender_id, kind,
                                      body_ciphertext, body_nonce, key_version, search_normalized,
                                      reply_to_id, is_urgent, created_at)
                VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13)
                "#,
            )
            .bind(msg_id)
            .bind(conversation_id)
            .bind(seq_id)
            .bind(client_msg_id)
            .bind(sender_id)
            .bind(kind.as_str())
            .bind(&encrypted.ciphertext)
            .bind(&encrypted.nonce)
            .bind(encrypted.key_version as i16)
            .bind(normalized.as_deref())
            .bind(reply_to_id)
            .bind(is_urgent)
            .bind(now)
            .execute(&mut *tx)
            .await
            .map_err(|e| AppError::Internal(format!("insert message failed: {e}")))?;

            if matches!(kind, MessageKind::Image | MessageKind::File | MessageKind::Voice)
                && let Ok(parsed) = serde_json::from_str::<serde_json::Value>(body)
                && let Some(att_str) = parsed.get("attachment_id").and_then(|v| v.as_str())
                && let Ok(att_id) = Uuid::parse_str(att_str)
            {
                let _ = sqlx::query(
                    "UPDATE attachments SET message_id = $1 WHERE id = $2 AND uploader_id = $3",
                )
                .bind(msg_id)
                .bind(att_id)
                .bind(sender_id)
                .execute(&mut *tx)
                .await;
            }

            let members: Vec<Uuid> = sqlx::query_scalar(
                "SELECT user_id FROM conversation_members WHERE conversation_id = $1",
            )
            .bind(conversation_id)
            .fetch_all(&mut *tx)
            .await
            .map_err(|e| AppError::Internal(format!("fetch members failed: {e}")))?;

            tx.commit()
                .await
                .map_err(|e| AppError::Internal(format!("commit message failed: {e}")))?;

            (
                SyncMessageItem {
                    id: msg_id,
                    conversation_id,
                    seq_id,
                    client_msg_id,
                    sender_id,
                    sender_name,
                    kind,
                    body: body.to_string(),
                    reply_to_id,
                    is_urgent,
                    recalled_at: None,
                    created_at: now,
                },
                members,
            )
        }
    };

    state
        .hub
        .send_to_users(&members, &ServerWsEvent::NewMessage(item.clone()))
        .await;

    Ok(item)
}

pub async fn get_messages(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Path(conversation_id): Path<Uuid>,
    Query(query): Query<MessagesQuery>,
) -> Result<Json<Vec<SyncMessageItem>>, AppError> {
    let limit = query.limit.unwrap_or(50).clamp(1, 200) as usize;
    if let Some(before_seq) = query.before_seq_id {
        let items =
            fetch_messages_before_inner(&state, claims.sub, conversation_id, before_seq, limit)
                .await?;
        return Ok(Json(items));
    }
    let after_seq = query.after_seq_id.unwrap_or(0);
    let items = fetch_messages_inner(&state, claims.sub, conversation_id, after_seq, limit).await?;
    Ok(Json(items))
}

async fn fetch_messages_before_inner(
    state: &AppState,
    user_id: Uuid,
    conversation_id: Uuid,
    before_seq: i64,
    limit: usize,
) -> Result<Vec<SyncMessageItem>, AppError> {
    match &state.store {
        DataStore::Memory(mem) => {
            mem.get_messages_before(
                &state.security.envelope,
                user_id,
                conversation_id,
                before_seq,
                limit,
            )
            .await
        }
        DataStore::Postgres(pool) => {
            assert_conversation_member(&state.store, conversation_id, user_id).await?;
            let rows = sqlx::query(
                r#"
                SELECT m.id, m.conversation_id, m.seq_id, m.client_msg_id, m.sender_id,
                       u.full_name AS sender_name, m.kind, m.body_ciphertext, m.body_nonce,
                       m.key_version, m.reply_to_id, m.is_urgent, m.recalled_at, m.created_at
                FROM messages m
                INNER JOIN users u ON u.id = m.sender_id
                WHERE m.conversation_id = $1 AND m.seq_id < $2
                ORDER BY m.seq_id DESC
                LIMIT $3
                "#,
            )
            .bind(conversation_id)
            .bind(before_seq)
            .bind(limit as i64)
            .fetch_all(pool)
            .await
            .map_err(|e| AppError::Internal(format!("fetch older messages failed: {e}")))?;

            let mut items = Vec::with_capacity(rows.len());
            for r in rows.into_iter().rev() {
                let recalled_at: Option<chrono::DateTime<Utc>> = r.get("recalled_at");
                let body = if recalled_at.is_some() {
                    String::new()
                } else {
                    let payload = EnvelopePayload {
                        key_version: r.get::<i16, _>("key_version") as u16,
                        nonce: r.get("body_nonce"),
                        ciphertext: r.get("body_ciphertext"),
                    };
                    let plaintext = state.security.envelope.decrypt(&payload)?;
                    String::from_utf8(plaintext)
                        .map_err(|_| AppError::Internal("corrupted message utf8".to_string()))?
                };
                items.push(SyncMessageItem {
                    id: r.get("id"),
                    conversation_id: r.get("conversation_id"),
                    seq_id: r.get("seq_id"),
                    client_msg_id: r.get("client_msg_id"),
                    sender_id: r.get("sender_id"),
                    sender_name: r.get("sender_name"),
                    kind: MessageKind::from_db_str(&r.get::<String, _>("kind")),
                    body,
                    reply_to_id: r.get("reply_to_id"),
                    is_urgent: r.get("is_urgent"),
                    recalled_at,
                    created_at: r.get("created_at"),
                });
            }
            Ok(items)
        }
    }
}

pub async fn ack_urgent_message(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Path((conversation_id, message_id)): Path<(Uuid, Uuid)>,
) -> Result<Json<shared_protocol::messaging::UrgentMessageAckDto>, AppError> {
    let (dto, members) = match &state.store {
        DataStore::Memory(mem) => {
            mem.ack_urgent_message(claims.sub, conversation_id, message_id)
                .await?
        }
        DataStore::Postgres(pool) => {
            assert_conversation_member(&state.store, conversation_id, claims.sub).await?;
            let exists: Option<i32> = sqlx::query_scalar(
                "SELECT 1 FROM messages WHERE id = $1 AND conversation_id = $2",
            )
            .bind(message_id)
            .bind(conversation_id)
            .fetch_optional(pool)
            .await
            .map_err(|e| AppError::Internal(format!("lookup message for ack failed: {e}")))?;
            if exists.is_none() {
                return Err(AppError::NotFound(
                    "Message not found in this conversation".to_string(),
                ));
            }
            let acked_at: chrono::DateTime<Utc> = sqlx::query_scalar(
                r#"
                INSERT INTO message_acks (message_id, user_id, acked_at)
                VALUES ($1, $2, NOW())
                ON CONFLICT (message_id, user_id) DO UPDATE SET acked_at = message_acks.acked_at
                RETURNING acked_at
                "#,
            )
            .bind(message_id)
            .bind(claims.sub)
            .fetch_one(pool)
            .await
            .map_err(|e| AppError::Internal(format!("insert urgent ack failed: {e}")))?;
            let full_name: String =
                sqlx::query_scalar("SELECT full_name FROM users WHERE id = $1")
                    .bind(claims.sub)
                    .fetch_optional(pool)
                    .await
                    .ok()
                    .flatten()
                    .unwrap_or_else(|| "Nhân viên".to_string());
            let members: Vec<Uuid> = sqlx::query_scalar(
                "SELECT user_id FROM conversation_members WHERE conversation_id = $1",
            )
            .bind(conversation_id)
            .fetch_all(pool)
            .await
            .map_err(|e| AppError::Internal(format!("fetch members failed: {e}")))?;
            (
                shared_protocol::messaging::UrgentMessageAckDto {
                    message_id,
                    user_id: claims.sub,
                    full_name,
                    acked_at,
                },
                members,
            )
        }
    };

    state
        .hub
        .send_to_users(
            &members,
            &ServerWsEvent::UrgentMessageAcked {
                conversation_id,
                message_id: dto.message_id,
                user_id: dto.user_id,
                full_name: dto.full_name.clone(),
                acked_at: dto.acked_at,
            },
        )
        .await;

    Ok(Json(dto))
}

pub async fn list_urgent_message_acks(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Path((conversation_id, message_id)): Path<(Uuid, Uuid)>,
) -> Result<Json<Vec<shared_protocol::messaging::UrgentMessageAckDto>>, AppError> {
    match &state.store {
        DataStore::Memory(mem) => Ok(Json(
            mem.list_urgent_message_acks(claims.sub, conversation_id, message_id)
                .await?,
        )),
        DataStore::Postgres(pool) => {
            assert_conversation_member(&state.store, conversation_id, claims.sub).await?;
            let rows = sqlx::query(
                r#"
                SELECT ma.message_id, ma.user_id, u.full_name, ma.acked_at
                FROM message_acks ma
                INNER JOIN users u ON u.id = ma.user_id
                WHERE ma.message_id = $1
                ORDER BY ma.acked_at ASC
                "#,
            )
            .bind(message_id)
            .fetch_all(pool)
            .await
            .map_err(|e| AppError::Internal(format!("list urgent acks failed: {e}")))?;
            Ok(Json(
                rows.into_iter()
                    .map(|r| shared_protocol::messaging::UrgentMessageAckDto {
                        message_id: r.get("message_id"),
                        user_id: r.get("user_id"),
                        full_name: r.get("full_name"),
                        acked_at: r.get("acked_at"),
                    })
                    .collect(),
            ))
        }
    }
}

async fn fetch_messages_inner(
    state: &AppState,
    user_id: Uuid,
    conversation_id: Uuid,
    after_seq: i64,
    limit: usize,
) -> Result<Vec<SyncMessageItem>, AppError> {
    match &state.store {
        DataStore::Memory(mem) => {
            mem.get_messages(&state.security.envelope, user_id, conversation_id, after_seq, limit)
                .await
        }
        DataStore::Postgres(pool) => {
            let is_member: Option<i32> = sqlx::query_scalar(
                "SELECT 1 FROM conversation_members WHERE conversation_id = $1 AND user_id = $2",
            )
            .bind(conversation_id)
            .bind(user_id)
            .fetch_optional(pool)
            .await
            .map_err(|e| AppError::Internal(format!("membership check failed: {e}")))?;
            if is_member.is_none() {
                return Err(AppError::Forbidden(
                    "Not a member of this conversation".to_string(),
                ));
            }

            let rows = sqlx::query(
                r#"
                SELECT m.id, m.conversation_id, m.seq_id, m.client_msg_id, m.sender_id,
                       u.full_name AS sender_name, m.kind, m.body_ciphertext, m.body_nonce,
                       m.key_version, m.reply_to_id, m.is_urgent, m.recalled_at, m.created_at
                FROM messages m
                INNER JOIN users u ON u.id = m.sender_id
                WHERE m.conversation_id = $1 AND m.seq_id > $2
                ORDER BY m.seq_id ASC
                LIMIT $3
                "#,
            )
            .bind(conversation_id)
            .bind(after_seq)
            .bind(limit as i64)
            .fetch_all(pool)
            .await
            .map_err(|e| AppError::Internal(format!("fetch messages failed: {e}")))?;

            let mut items = Vec::with_capacity(rows.len());
            for r in rows {
                let recalled_at: Option<chrono::DateTime<Utc>> = r.get("recalled_at");
                let body = if recalled_at.is_some() {
                    String::new()
                } else {
                    let payload = EnvelopePayload {
                        key_version: r.get::<i16, _>("key_version") as u16,
                        nonce: r.get("body_nonce"),
                        ciphertext: r.get("body_ciphertext"),
                    };
                    let plaintext = state.security.envelope.decrypt(&payload)?;
                    String::from_utf8(plaintext)
                        .map_err(|_| AppError::Internal("corrupted message utf8".to_string()))?
                };

                items.push(SyncMessageItem {
                    id: r.get("id"),
                    conversation_id: r.get("conversation_id"),
                    seq_id: r.get("seq_id"),
                    client_msg_id: r.get("client_msg_id"),
                    sender_id: r.get("sender_id"),
                    sender_name: r.get("sender_name"),
                    kind: MessageKind::from_db_str(&r.get::<String, _>("kind")),
                    body,
                    reply_to_id: r.get("reply_to_id"),
                    is_urgent: r.get("is_urgent"),
                    recalled_at,
                    created_at: r.get("created_at"),
                });
            }
            Ok(items)
        }
    }
}

pub async fn send_message_http(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Path(conversation_id): Path<Uuid>,
    Json(req): Json<SendMessageHttpRequest>,
) -> Result<Json<SyncMessageItem>, AppError> {
    let item = persist_and_fanout_message(
        &state,
        claims.sub,
        conversation_id,
        req.client_msg_id,
        req.kind,
        &req.body,
        req.reply_to_id,
        req.is_urgent,
    )
    .await?;
    Ok(Json(item))
}

pub async fn recall_message(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Path((conversation_id, message_id)): Path<(Uuid, Uuid)>,
) -> Result<Json<RecallResponse>, AppError> {
    let (recalled_at, members) = match &state.store {
        DataStore::Memory(mem) => {
            mem.recall_message(
                &state.security.envelope,
                claims.sub,
                conversation_id,
                message_id,
            )
            .await?
        }
        DataStore::Postgres(pool) => {
            let empty_enc = state.security.envelope.encrypt(b"")?;
            let result = sqlx::query(
                r#"
                UPDATE messages
                SET kind = 'recalled', recalled_at = NOW(), body_ciphertext = $1, body_nonce = $2, search_normalized = NULL
                WHERE id = $3 AND conversation_id = $4 AND sender_id = $5
                "#,
            )
            .bind(&empty_enc.ciphertext)
            .bind(&empty_enc.nonce)
            .bind(message_id)
            .bind(conversation_id)
            .bind(claims.sub)
            .execute(pool)
            .await
            .map_err(|e| AppError::Internal(format!("recall failed: {e}")))?;

            if result.rows_affected() == 0 {
                return Err(AppError::Forbidden(
                    "Message not found or you are not the sender".to_string(),
                ));
            }
            let members: Vec<Uuid> = sqlx::query_scalar(
                "SELECT user_id FROM conversation_members WHERE conversation_id = $1",
            )
            .bind(conversation_id)
            .fetch_all(pool)
            .await
            .map_err(|e| AppError::Internal(format!("fetch members failed: {e}")))?;
            (Utc::now(), members)
        }
    };

    state
        .hub
        .send_to_users(
            &members,
            &ServerWsEvent::MessageRecalled {
                conversation_id,
                message_id,
                recalled_at,
            },
        )
        .await;

    let _ = record_audit_event(
        &state.store,
        Some(claims.sub),
        Some(claims.dev),
        "chat.recall_message",
        "message",
        Some(message_id),
        serde_json::json!({ "conversation_id": conversation_id }),
    )
    .await;

    Ok(Json(RecallResponse {
        conversation_id,
        message_id,
        recalled_at,
    }))
}

pub async fn toggle_reaction(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Path((conversation_id, message_id)): Path<(Uuid, Uuid)>,
    Json(req): Json<ReactionRequest>,
) -> Result<Json<MessageReactionDto>, AppError> {
    let reaction = req.reaction.trim();
    if reaction.is_empty() || reaction.len() > 16 {
        return Err(AppError::BadRequest("Invalid reaction".to_string()));
    }
    let (dto, members) = match &state.store {
        DataStore::Memory(mem) => {
            mem.toggle_reaction(claims.sub, conversation_id, message_id, reaction)
                .await?
        }
        DataStore::Postgres(pool) => {
            assert_conversation_member(&state.store, conversation_id, claims.sub).await?;
            let msg_in_conv: Option<i32> = sqlx::query_scalar(
                "SELECT 1 FROM messages WHERE id = $1 AND conversation_id = $2",
            )
            .bind(message_id)
            .bind(conversation_id)
            .fetch_optional(pool)
            .await
            .map_err(|e| AppError::Internal(format!("check message conversation failed: {e}")))?;
            if msg_in_conv.is_none() {
                return Err(AppError::NotFound(
                    "Message not found in this conversation".to_string(),
                ));
            }
            let exists: Option<i32> = sqlx::query_scalar(
                "SELECT 1 FROM message_reactions WHERE message_id = $1 AND user_id = $2 AND reaction = $3",
            )
            .bind(message_id)
            .bind(claims.sub)
            .bind(reaction)
            .fetch_optional(pool)
            .await
            .map_err(|e| AppError::Internal(format!("check reaction failed: {e}")))?;

            let added = if exists.is_some() {
                sqlx::query(
                    "DELETE FROM message_reactions WHERE message_id = $1 AND user_id = $2 AND reaction = $3",
                )
                .bind(message_id)
                .bind(claims.sub)
                .bind(reaction)
                .execute(pool)
                .await
                .map_err(|e| AppError::Internal(format!("delete reaction failed: {e}")))?;
                false
            } else {
                sqlx::query(
                    "INSERT INTO message_reactions (message_id, user_id, reaction) VALUES ($1, $2, $3)",
                )
                .bind(message_id)
                .bind(claims.sub)
                .bind(reaction)
                .execute(pool)
                .await
                .map_err(|e| AppError::Internal(format!("insert reaction failed: {e}")))?;
                true
            };
            let members: Vec<Uuid> = sqlx::query_scalar(
                "SELECT user_id FROM conversation_members WHERE conversation_id = $1",
            )
            .bind(conversation_id)
            .fetch_all(pool)
            .await
            .map_err(|e| AppError::Internal(format!("fetch members failed: {e}")))?;
            (
                MessageReactionDto {
                    message_id,
                    user_id: claims.sub,
                    reaction: reaction.to_string(),
                    added,
                },
                members,
            )
        }
    };

    state
        .hub
        .send_to_users(
            &members,
            &ServerWsEvent::ReactionUpdated {
                conversation_id,
                message_id,
                user_id: claims.sub,
                reaction: dto.reaction.clone(),
                added: dto.added,
            },
        )
        .await;

    Ok(Json(dto))
}

pub async fn search_messages(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Query(query): Query<SearchQuery>,
) -> Result<Json<Vec<SyncMessageItem>>, AppError> {
    let limit = query.limit.unwrap_or(50).clamp(1, 100);
    let items = match &state.store {
        DataStore::Memory(mem) => {
            mem.search_messages(&state.security.envelope, claims.sub, &query.q, limit)
                .await?
        }
        DataStore::Postgres(pool) => {
            let needle = normalize_vietnamese(&query.q);
            if needle.is_empty() {
                return Ok(Json(Vec::new()));
            }
            let pattern = format!("%{needle}%");
            let rows = sqlx::query(
                r#"
                SELECT m.id, m.conversation_id, m.seq_id, m.client_msg_id, m.sender_id,
                       u.full_name AS sender_name, m.kind, m.body_ciphertext, m.body_nonce,
                       m.key_version, m.reply_to_id, m.is_urgent, m.recalled_at, m.created_at
                FROM messages m
                INNER JOIN conversation_members cm ON cm.conversation_id = m.conversation_id
                INNER JOIN users u ON u.id = m.sender_id
                WHERE cm.user_id = $1 AND m.recalled_at IS NULL AND m.search_normalized LIKE $2
                ORDER BY m.created_at DESC
                LIMIT $3
                "#,
            )
            .bind(claims.sub)
            .bind(&pattern)
            .bind(limit as i64)
            .fetch_all(pool)
            .await
            .map_err(|e| AppError::Internal(format!("search messages failed: {e}")))?;

            let mut out = Vec::with_capacity(rows.len());
            for r in rows {
                let payload = EnvelopePayload {
                    key_version: r.get::<i16, _>("key_version") as u16,
                    nonce: r.get("body_nonce"),
                    ciphertext: r.get("body_ciphertext"),
                };
                let plaintext = state.security.envelope.decrypt(&payload)?;
                let body = String::from_utf8(plaintext)
                    .map_err(|_| AppError::Internal("corrupted message utf8".to_string()))?;
                out.push(SyncMessageItem {
                    id: r.get("id"),
                    conversation_id: r.get("conversation_id"),
                    seq_id: r.get("seq_id"),
                    client_msg_id: r.get("client_msg_id"),
                    sender_id: r.get("sender_id"),
                    sender_name: r.get("sender_name"),
                    kind: MessageKind::from_db_str(&r.get::<String, _>("kind")),
                    body,
                    reply_to_id: r.get("reply_to_id"),
                    is_urgent: r.get("is_urgent"),
                    recalled_at: None,
                    created_at: r.get("created_at"),
                });
            }
            out
        }
    };

    Ok(Json(items))
}

pub async fn ws_handler(
    State(state): State<AppState>,
    headers: HeaderMap,
    Query(query): Query<WsQuery>,
    ws: WebSocketUpgrade,
) -> Result<impl IntoResponse, AppError> {
    let claims = match extract_bearer_claims(&headers, &state.security.tokens) {
        Ok(c) => c,
        Err(bearer_err) => {
            if state.config.is_production {
                return Err(bearer_err);
            }
            let token = query
                .token
                .as_deref()
                .ok_or_else(|| AppError::Unauthorized("Missing WebSocket token".to_string()))?;
            state.security.tokens.verify_access_token(token)?
        }
    };
    if state
        .infra
        .is_token_revoked(claims.sub, claims.dev, claims.iat)
        .await
    {
        return Err(AppError::Unauthorized("Session revoked".to_string()));
    }
    Ok(ws.on_upgrade(move |socket| handle_socket(socket, state, claims)))
}

async fn handle_socket(socket: WebSocket, state: AppState, claims: AccessTokenClaims) {
    let (mut ws_tx, mut ws_rx) = socket.split();
    let access = resolve_user_access(&state, claims.sub).await.ok();
    let preferred_presence = access
        .as_ref()
        .map(|a| a.presence_preference)
        .unwrap_or(PresenceStatus::Online);
    let meta = if let Some(ref a) = access {
        let all_depts = load_all_departments_cached(&state).await;
        Some(build_connected_user_meta(a, &all_depts))
    } else {
        None
    };
    let (conn_id, mut hub_rx, became_online, effective_presence) = state
        .hub
        .register_with_meta(claims.sub, claims.dev, preferred_presence, meta)
        .await;
    tracing::info!(user_id = %claims.sub, device_id = %claims.dev, %conn_id, "websocket connected");

    // Send visibility-filtered snapshot immediately on connect
    let snapshot = build_presence_snapshot_for_viewer(&state, claims.sub).await;
    state
        .hub
        .send_to_user(
            claims.sub,
            &ServerWsEvent::PresenceSnapshot { statuses: snapshot },
        )
        .await;

    if became_online {
        notify_visible_users_about_presence(&state, claims.sub, effective_presence).await;
    }

    let send_task = tokio::spawn(async move {
        while let Some(json) = hub_rx.recv().await {
            if ws_tx.send(Message::Text(json.into())).await.is_err() {
                break;
            }
        }
    });

    while let Some(Ok(msg)) = ws_rx.next().await {
        match msg {
            Message::Text(text) => {
                let parsed = serde_json::from_str::<ClientWsEvent>(&text);
                match parsed {
                    Ok(ClientWsEvent::Heartbeat) => {
                        state.hub.refresh_presence_ttl(claims.sub).await;
                        state
                            .hub
                            .send_to_user(
                                claims.sub,
                                &ServerWsEvent::HeartbeatAck {
                                    server_time: Utc::now(),
                                },
                            )
                            .await;
                    }
                    Ok(ClientWsEvent::SendMessage {
                        conversation_id,
                        client_msg_id,
                        kind,
                        body,
                        reply_to_id,
                        is_urgent,
                    }) => {
                        match persist_and_fanout_message(
                            &state,
                            claims.sub,
                            conversation_id,
                            client_msg_id,
                            kind,
                            &body,
                            reply_to_id,
                            is_urgent,
                        )
                        .await
                        {
                            Ok(item) => {
                                state
                                    .hub
                                    .send_to_user(
                                        claims.sub,
                                        &ServerWsEvent::MessageAck {
                                            client_msg_id,
                                            server_msg_id: item.id,
                                            conversation_id,
                                            seq_id: item.seq_id,
                                            created_at: item.created_at,
                                        },
                                    )
                                    .await;
                            }
                            Err(err) => {
                                state
                                    .hub
                                    .send_to_user(
                                        claims.sub,
                                        &ServerWsEvent::Error {
                                            code: "send_failed".to_string(),
                                            message: err.to_string(),
                                        },
                                    )
                                    .await;
                            }
                        }
                    }
                    Ok(ClientWsEvent::SyncConversation(req)) => {
                        let limit = req.limit.clamp(1, 200) as usize;
                        if let Ok(items) = fetch_messages_inner(
                            &state,
                            claims.sub,
                            req.conversation_id,
                            req.after_seq_id,
                            limit,
                        )
                        .await
                        {
                            let has_more = items.len() == limit;
                            state
                                .hub
                                .send_to_user(
                                    claims.sub,
                                    &ServerWsEvent::SyncBatch {
                                        conversation_id: req.conversation_id,
                                        items,
                                        has_more,
                                    },
                                )
                                .await;
                        }
                    }
                    Ok(ClientWsEvent::Typing {
                        conversation_id,
                        is_typing,
                    }) => {
                        if let Err(err) =
                            assert_conversation_member(&state.store, conversation_id, claims.sub)
                                .await
                        {
                            state
                                .hub
                                .send_to_user(
                                    claims.sub,
                                    &ServerWsEvent::Error {
                                        code: "forbidden".to_string(),
                                        message: err.to_string(),
                                    },
                                )
                                .await;
                            continue;
                        }
                        let members: Vec<Uuid> = match &state.store {
                            DataStore::Memory(mem) => mem
                                .conversation_members(conversation_id)
                                .await
                                .unwrap_or_default(),
                            DataStore::Postgres(pool) => sqlx::query_scalar(
                                "SELECT user_id FROM conversation_members WHERE conversation_id = $1",
                            )
                            .bind(conversation_id)
                            .fetch_all(pool)
                            .await
                            .unwrap_or_default(),
                        };
                        if !members.is_empty() {
                            state
                                .hub
                                .send_to_users(
                                    &members,
                                    &ServerWsEvent::TypingIndicator {
                                        conversation_id,
                                        user_id: claims.sub,
                                        is_typing,
                                    },
                                )
                                .await;
                        }
                    }
                    Ok(ClientWsEvent::CallSignal {
                        conversation_id,
                        call_id,
                        media_type,
                        signal,
                    }) => {
                        if let Err(err) =
                            assert_conversation_member(&state.store, conversation_id, claims.sub)
                                .await
                        {
                            state
                                .hub
                                .send_to_user(
                                    claims.sub,
                                    &ServerWsEvent::Error {
                                        code: "forbidden".to_string(),
                                        message: err.to_string(),
                                    },
                                )
                                .await;
                            continue;
                        }
                        let (members, caller_name) = match &state.store {
                            DataStore::Memory(mem) => {
                                mem.apply_call_signal_status(conversation_id, signal).await;
                                let list = mem
                                    .conversation_members(conversation_id)
                                    .await
                                    .unwrap_or_default();
                                let name = mem
                                    .get_user_by_id(claims.sub)
                                    .await
                                    .map(|u| u.full_name)
                                    .unwrap_or_else(|| claims.emp.clone());
                                (list, name)
                            }
                            DataStore::Postgres(pool) => {
                                let room_name = format!("conv-{conversation_id}");
                                match signal {
                                    shared_protocol::messaging::CallSignalKind::Accept => {
                                        let _ = sqlx::query(
                                            "UPDATE call_sessions SET status = 'active' WHERE livekit_room_name = $1",
                                        )
                                        .bind(&room_name)
                                        .execute(pool)
                                        .await;
                                    }
                                    shared_protocol::messaging::CallSignalKind::Decline
                                    | shared_protocol::messaging::CallSignalKind::Hangup
                                    | shared_protocol::messaging::CallSignalKind::Busy => {
                                        let _ = sqlx::query(
                                            "UPDATE call_sessions SET status = 'ended', ended_at = NOW() WHERE livekit_room_name = $1",
                                        )
                                        .bind(&room_name)
                                        .execute(pool)
                                        .await;
                                    }
                                    shared_protocol::messaging::CallSignalKind::OfferRing => {}
                                }
                                let list = sqlx::query_scalar(
                                    "SELECT user_id FROM conversation_members WHERE conversation_id = $1",
                                )
                                .bind(conversation_id)
                                .fetch_all(pool)
                                .await
                                .unwrap_or_default();
                                let name = sqlx::query_scalar::<_, String>(
                                    "SELECT full_name FROM users WHERE id = $1",
                                )
                                .bind(claims.sub)
                                .fetch_optional(pool)
                                .await
                                .ok()
                                .flatten()
                                .unwrap_or_else(|| claims.emp.clone());
                                (list, name)
                            }
                        };
                        let targets: Vec<Uuid> =
                            members.into_iter().filter(|id| *id != claims.sub).collect();
                        state
                            .hub
                            .send_to_users(
                                &targets,
                                &ServerWsEvent::CallSignalEvent {
                                    conversation_id,
                                    call_id,
                                    from_user_id: claims.sub,
                                    from_name: caller_name,
                                    media_type,
                                    signal,
                                },
                            )
                            .await;
                    }
                    Ok(ClientWsEvent::SetPresence { presence }) => {
                        match &state.store {
                            DataStore::Memory(mem) => {
                                let _ = mem.set_presence_preference(claims.sub, presence).await;
                            }
                            DataStore::Postgres(pool) => {
                                let _ = sqlx::query(
                                    "UPDATE users SET presence_preference = $1, updated_at = NOW() WHERE id = $2",
                                )
                                .bind(presence.as_str())
                                .bind(claims.sub)
                                .execute(pool)
                                .await;
                            }
                        }
                        let effective = state.hub.set_preferred_presence(claims.sub, presence).await;
                        notify_visible_users_about_presence(&state, claims.sub, effective).await;
                    }
                    Ok(ClientWsEvent::AckRead {
                        conversation_id,
                        last_read_seq_id,
                    }) => {
                        if assert_conversation_member(&state.store, conversation_id, claims.sub)
                            .await
                            .is_err()
                        {
                            continue;
                        }
                        let members: Vec<Uuid> = match &state.store {
                            DataStore::Memory(mem) => {
                                mem.mark_conversation_read(
                                    conversation_id,
                                    claims.sub,
                                    last_read_seq_id,
                                )
                                .await;
                                mem.conversation_members(conversation_id)
                                    .await
                                    .unwrap_or_default()
                            }
                            DataStore::Postgres(pool) => {
                                let _ = sqlx::query(
                                    "UPDATE conversation_members SET last_read_seq_id = GREATEST(last_read_seq_id, $1) WHERE conversation_id = $2 AND user_id = $3",
                                )
                                .bind(last_read_seq_id)
                                .bind(conversation_id)
                                .bind(claims.sub)
                                .execute(pool)
                                .await;
                                sqlx::query_scalar(
                                    "SELECT user_id FROM conversation_members WHERE conversation_id = $1",
                                )
                                .bind(conversation_id)
                                .fetch_all(pool)
                                .await
                                .unwrap_or_default()
                            }
                        };
                        if !members.is_empty() {
                            state
                                .hub
                                .send_to_users(
                                    &members,
                                    &ServerWsEvent::ReadReceipt {
                                        conversation_id,
                                        user_id: claims.sub,
                                        last_read_seq_id,
                                    },
                                )
                                .await;
                        }
                    }
                    Err(e) => {
                        state
                            .hub
                            .send_to_user(
                                claims.sub,
                                &ServerWsEvent::Error {
                                    code: "invalid_event".to_string(),
                                    message: format!("Malformed event payload: {e}"),
                                },
                            )
                            .await;
                    }
                }
            }
            Message::Close(_) => break,
            _ => {}
        }
    }

    send_task.abort();
    let went_offline = state.hub.unregister(claims.sub, conn_id).await;
    if went_offline {
        notify_visible_users_about_presence(&state, claims.sub, PresenceStatus::Offline).await;
    }
    tracing::info!(user_id = %claims.sub, %conn_id, "websocket disconnected");
}
