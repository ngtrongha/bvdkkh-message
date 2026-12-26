use crate::error::AppError;
use crate::modules::access::{
    build_connected_user_meta, load_all_departments, load_all_departments_cached,
    parse_opt_uuid_list_json, parse_permissions_json, parse_uuid_list_json, permissions_to_json,
    refresh_connected_users_meta, require_any_permission, require_permission, resolve_user_access,
    uuid_list_to_json, would_create_department_cycle,
};
use crate::modules::audit::{
    AuditQueryFilter, query_audit_logs, record_audit_event, record_audit_event_ex,
    render_audit_logs_csv, verify_audit_chain,
};
use crate::security::{RequireAuth, sha256_hex};
use crate::state::AppState;
use crate::store::DataStore;
use axum::{
    Json,
    extract::{Path, Query, State},
};
use chrono::{Duration, Utc};
use rand::RngCore;
use serde::{Deserialize, Serialize};
use shared_protocol::auth::{
    AccountStatus, AdminUserSummary, AuditLogDto, BulkProvisionError, BulkProvisionRequest,
    BulkProvisionResponse, CreatePositionRequest, POS_ADMIN_IT, Permission, PositionDto,
    ProvisionUserRequest, ProvisionUserResponse, UpdateAdminUserRequest, UpdatePositionRequest,
    UpdateUserStatusRequest, UserRole, VisibilityScope,
};
use shared_protocol::crypto::normalize_vietnamese;
use shared_protocol::documents::{
    DEFAULT_STORAGE_QUOTA_BYTES, MAX_STORAGE_QUOTA_BYTES, UpdateUserStorageQuotaRequest,
    UpdateUserStorageQuotaResponse,
};
use shared_protocol::org::{
    CreateDepartmentRequest, DepartmentDto, DepartmentUnitType, PresenceStatus,
    UpdateDepartmentRequest,
};
use sqlx::Row;
use uuid::Uuid;

fn generate_activation_code() -> String {
    let mut bytes = [0u8; 6];
    rand::thread_rng().fill_bytes(&mut bytes);
    hex::encode(bytes).to_uppercase()
}

pub async fn list_users(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
) -> Result<Json<Vec<AdminUserSummary>>, AppError> {
    require_permission(&state, claims.sub, Permission::ManageUsers).await?;

    let mut users = match &state.store {
        DataStore::Memory(mem) => mem.list_admin_users().await,
        DataStore::Postgres(pool) => {
            let rows = sqlx::query(
                r#"
                SELECT u.id, u.employee_code, u.full_name, u.title, u.department_id,
                       d.name AS department_name, u.role, u.status, u.updated_at,
                       u.position_id, COALESCE(p.name, '') AS position_name,
                       u.visibility_scope_override, u.visible_department_ids_override,
                       p.default_visibility_scope AS pos_scope,
                       p.permissions AS pos_permissions,
                       u.avatar_version,
                       u.storage_quota_bytes,
                       COALESCE((SELECT SUM(pd.size_bytes)::bigint FROM personal_documents pd WHERE pd.owner_id = u.id), 0) AS storage_used_bytes,
                       (SELECT COUNT(*)::int FROM user_devices dv WHERE dv.user_id = u.id AND dv.revoked_at IS NULL) AS active_devices
                FROM users u
                INNER JOIN departments d ON d.id = u.department_id
                LEFT JOIN positions p ON p.id = u.position_id
                ORDER BY u.employee_code ASC
                "#,
            )
            .fetch_all(pool)
            .await
            .map_err(|e| AppError::Internal(format!("list admin users failed: {e}")))?;

            rows.into_iter()
                .map(|r| {
                    let role = UserRole::from_db_str(&r.get::<String, _>("role"));
                    let scope_override = r
                        .get::<Option<String>, _>("visibility_scope_override")
                        .map(|s| VisibilityScope::from_db_str(&s));
                    let pos_scope = r
                        .get::<Option<String>, _>("pos_scope")
                        .map(|s| VisibilityScope::from_db_str(&s));
                    let pos_perms: Option<serde_json::Value> = r.get("pos_permissions");
                    let has_view_all = pos_perms
                        .as_ref()
                        .map(parse_permissions_json)
                        .unwrap_or_default()
                        .contains(&Permission::ViewAllUsers);
                    let effective_visibility_scope = if role.is_admin() || has_view_all {
                        VisibilityScope::AllHospital
                    } else {
                        scope_override
                            .or(pos_scope)
                            .unwrap_or(VisibilityScope::SameDepartment)
                    };
                    let override_ids_val: Option<serde_json::Value> =
                        r.get("visible_department_ids_override");

                    AdminUserSummary {
                        id: r.get("id"),
                        employee_code: r.get("employee_code"),
                        full_name: r.get("full_name"),
                        title: r.get("title"),
                        department_id: r.get("department_id"),
                        department_name: r.get("department_name"),
                        role,
                        status: AccountStatus::from_db_str(&r.get::<String, _>("status")),
                        active_devices: r.get::<i32, _>("active_devices").max(0) as u32,
                        updated_at: r.get("updated_at"),
                        position_id: r.get("position_id"),
                        position_name: r.get("position_name"),
                        visibility_scope_override: scope_override,
                        visible_department_ids_override: parse_opt_uuid_list_json(
                            override_ids_val.as_ref(),
                        ),
                        effective_visibility_scope,
                        avatar_version: r.get("avatar_version"),
                        presence: PresenceStatus::Offline,
                        storage_quota_bytes: r.get::<i64, _>("storage_quota_bytes").max(0) as u64,
                        storage_used_bytes: r.get::<i64, _>("storage_used_bytes").max(0) as u64,
                    }
                })
                .collect()
        }
    };

    for u in &mut users {
        u.presence = state.hub.presence_of(u.id).await;
    }

    Ok(Json(users))
}

pub async fn provision_user(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Json(req): Json<ProvisionUserRequest>,
) -> Result<Json<ProvisionUserResponse>, AppError> {
    require_permission(&state, claims.sub, Permission::ManageUsers).await?;
    let resp = provision_user_inner(&state, claims.sub, &req).await?;
    Ok(Json(resp))
}

async fn provision_user_inner(
    state: &AppState,
    admin_id: Uuid,
    req: &ProvisionUserRequest,
) -> Result<ProvisionUserResponse, AppError> {
    let resp = match &state.store {
        DataStore::Memory(mem) => mem.provision_user(req).await?,
        DataStore::Postgres(pool) => {
            let employee_code = req.employee_code.trim().to_uppercase();
            if employee_code.is_empty() || req.full_name.trim().is_empty() {
                return Err(AppError::BadRequest(
                    "employee_code and full_name are required".to_string(),
                ));
            }
            let user_id = Uuid::now_v7();
            let activation_code = generate_activation_code();
            let code_hash = sha256_hex(activation_code.as_bytes());
            let ttl_hours = i64::from(req.activation_ttl_hours.unwrap_or(24).clamp(1, 168));
            let expires_at = Utc::now() + Duration::hours(ttl_hours);
            let normalized_name = normalize_vietnamese(&req.full_name);
            let position_id = req
                .position_id
                .unwrap_or_else(|| req.role.default_position_id());
            let scope_override = req.visibility_scope_override.map(|s| s.as_str().to_string());
            let depts_override = req
                .visible_department_ids_override
                .as_ref()
                .map(|ids| uuid_list_to_json(ids));
            let storage_quota_bytes = req
                .storage_quota_bytes
                .unwrap_or(DEFAULT_STORAGE_QUOTA_BYTES);
            if storage_quota_bytes > MAX_STORAGE_QUOTA_BYTES {
                return Err(AppError::BadRequest(
                    "storage_quota_bytes exceeds maximum allowed limit".to_string(),
                ));
            }

            let mut tx = pool
                .begin()
                .await
                .map_err(|e| AppError::Internal(format!("begin tx failed: {e}")))?;

            sqlx::query(
                r#"
                INSERT INTO users (
                    id, employee_code, full_name, full_name_normalized, title,
                    department_id, role, position_id, visibility_scope_override,
                    visible_department_ids_override, status, must_change_password,
                    storage_quota_bytes
                )
                VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, 'pending_activation', TRUE, $11)
                "#,
            )
            .bind(user_id)
            .bind(&employee_code)
            .bind(req.full_name.trim())
            .bind(&normalized_name)
            .bind(req.title.trim())
            .bind(req.department_id)
            .bind(req.role.as_str())
            .bind(position_id)
            .bind(&scope_override)
            .bind(&depts_override)
            .bind(storage_quota_bytes as i64)
            .execute(&mut *tx)
            .await
            .map_err(|e| {
                if e.to_string().contains("duplicate key") {
                    AppError::Conflict("Employee code already exists".to_string())
                } else {
                    AppError::Internal(format!("provision user failed: {e}"))
                }
            })?;

            sqlx::query(
                r#"
                INSERT INTO activation_codes (id, user_id, code_hash, expires_at, created_by)
                VALUES ($1, $2, $3, $4, $5)
                "#,
            )
            .bind(Uuid::now_v7())
            .bind(user_id)
            .bind(&code_hash)
            .bind(expires_at)
            .bind(admin_id)
            .execute(&mut *tx)
            .await
            .map_err(|e| AppError::Internal(format!("create activation code failed: {e}")))?;

            // Auto-join hospital announcement room and the user's own department room
            sqlx::query(
                r#"
                INSERT INTO conversation_members (conversation_id, user_id, role)
                SELECT id, $1, 'member' FROM conversations
                WHERE type = 'department'
                  AND (title = 'Thông báo toàn viện' OR department_id = $2)
                ON CONFLICT DO NOTHING
                "#,
            )
            .bind(user_id)
            .bind(req.department_id)
            .execute(&mut *tx)
            .await
            .map_err(|e| AppError::Internal(format!("auto-join default rooms failed: {e}")))?;

            tx.commit()
                .await
                .map_err(|e| AppError::Internal(format!("commit provision failed: {e}")))?;

            ProvisionUserResponse {
                user_id,
                employee_code,
                activation_code,
                expires_at,
            }
        }
    };

    let _ = record_audit_event(
        &state.store,
        Some(admin_id),
        None,
        "admin.provision_user",
        "user",
        Some(resp.user_id),
        serde_json::json!({ "employee_code": resp.employee_code, "role": req.role.as_str() }),
    )
    .await;

    Ok(resp)
}

pub async fn update_user(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Path(user_id): Path<Uuid>,
    Json(req): Json<UpdateAdminUserRequest>,
) -> Result<Json<AdminUserSummary>, AppError> {
    require_permission(&state, claims.sub, Permission::ManageUsers).await?;

    let mut summary = match &state.store {
        DataStore::Memory(mem) => mem.update_user(user_id, &req).await?,
        DataStore::Postgres(pool) => {
            if req.full_name.trim().is_empty() {
                return Err(AppError::BadRequest("full_name is required".to_string()));
            }
            let position_id = req
                .position_id
                .unwrap_or_else(|| req.role.default_position_id());
            let scope_override = req.visibility_scope_override.map(|s| s.as_str().to_string());
            let depts_override = req
                .visible_department_ids_override
                .as_ref()
                .map(|ids| uuid_list_to_json(ids));
            let normalized = normalize_vietnamese(&req.full_name);

            let mut tx = pool
                .begin()
                .await
                .map_err(|e| AppError::Internal(format!("begin update user tx failed: {e}")))?;

            let old_dept_id: Option<Uuid> =
                sqlx::query_scalar("SELECT department_id FROM users WHERE id = $1")
                    .bind(user_id)
                    .fetch_optional(&mut *tx)
                    .await
                    .map_err(|e| AppError::Internal(format!("lookup old dept failed: {e}")))?;
            let old_dept_id =
                old_dept_id.ok_or_else(|| AppError::NotFound("User not found".to_string()))?;

            sqlx::query(
                r#"
                UPDATE users
                SET full_name = $1,
                    full_name_normalized = $2,
                    title = $3,
                    department_id = $4,
                    role = $5,
                    position_id = $6,
                    visibility_scope_override = $7,
                    visible_department_ids_override = $8,
                    updated_at = NOW()
                WHERE id = $9
                "#,
            )
            .bind(req.full_name.trim())
            .bind(&normalized)
            .bind(req.title.trim())
            .bind(req.department_id)
            .bind(req.role.as_str())
            .bind(position_id)
            .bind(&scope_override)
            .bind(&depts_override)
            .bind(user_id)
            .execute(&mut *tx)
            .await
            .map_err(|e| AppError::Internal(format!("update user failed: {e}")))?;

            if old_dept_id != req.department_id {
                sqlx::query(
                    r#"
                    DELETE FROM conversation_members
                    WHERE user_id = $1
                      AND conversation_id IN (
                        SELECT id FROM conversations
                        WHERE type = 'department'
                          AND department_id = $2
                          AND COALESCE(title, '') <> 'Thông báo toàn viện'
                      )
                    "#,
                )
                .bind(user_id)
                .bind(old_dept_id)
                .execute(&mut *tx)
                .await
                .map_err(|e| AppError::Internal(format!("leave old dept room failed: {e}")))?;

                sqlx::query(
                    r#"
                    INSERT INTO conversation_members (conversation_id, user_id, role)
                    SELECT id, $1, 'member' FROM conversations
                    WHERE type = 'department' AND department_id = $2
                    ON CONFLICT DO NOTHING
                    "#,
                )
                .bind(user_id)
                .bind(req.department_id)
                .execute(&mut *tx)
                .await
                .map_err(|e| AppError::Internal(format!("join new dept room failed: {e}")))?;
            }

            let row = sqlx::query(
                r#"
                SELECT u.id, u.employee_code, u.full_name, u.title, u.department_id,
                       d.name AS department_name, u.role, u.status, u.updated_at,
                       u.position_id, COALESCE(p.name, '') AS position_name,
                       u.visibility_scope_override, u.visible_department_ids_override,
                       p.default_visibility_scope AS pos_scope,
                       p.permissions AS pos_permissions,
                       u.avatar_version,
                       u.storage_quota_bytes,
                       COALESCE((SELECT SUM(pd.size_bytes)::bigint FROM personal_documents pd WHERE pd.owner_id = u.id), 0) AS storage_used_bytes,
                       (SELECT COUNT(*)::int FROM user_devices dv WHERE dv.user_id = u.id AND dv.revoked_at IS NULL) AS active_devices
                FROM users u
                INNER JOIN departments d ON d.id = u.department_id
                LEFT JOIN positions p ON p.id = u.position_id
                WHERE u.id = $1
                "#,
            )
            .bind(user_id)
            .fetch_one(&mut *tx)
            .await
            .map_err(|e| AppError::Internal(format!("reload user failed: {e}")))?;

            tx.commit()
                .await
                .map_err(|e| AppError::Internal(format!("commit update user failed: {e}")))?;

            let role = UserRole::from_db_str(&row.get::<String, _>("role"));
            let scope_ov = row
                .get::<Option<String>, _>("visibility_scope_override")
                .map(|s| VisibilityScope::from_db_str(&s));
            let pos_scope = row
                .get::<Option<String>, _>("pos_scope")
                .map(|s| VisibilityScope::from_db_str(&s));
            let pos_perms: Option<serde_json::Value> = row.get("pos_permissions");
            let has_view_all = pos_perms
                .as_ref()
                .map(parse_permissions_json)
                .unwrap_or_default()
                .contains(&Permission::ViewAllUsers);
            let effective_visibility_scope = if role.is_admin() || has_view_all {
                VisibilityScope::AllHospital
            } else {
                scope_ov
                    .or(pos_scope)
                    .unwrap_or(VisibilityScope::SameDepartment)
            };
            let override_ids_val: Option<serde_json::Value> =
                row.get("visible_department_ids_override");

            AdminUserSummary {
                id: row.get("id"),
                employee_code: row.get("employee_code"),
                full_name: row.get("full_name"),
                title: row.get("title"),
                department_id: row.get("department_id"),
                department_name: row.get("department_name"),
                role,
                status: AccountStatus::from_db_str(&row.get::<String, _>("status")),
                active_devices: row.get::<i32, _>("active_devices").max(0) as u32,
                updated_at: row.get("updated_at"),
                position_id: row.get("position_id"),
                position_name: row.get("position_name"),
                visibility_scope_override: scope_ov,
                visible_department_ids_override: parse_opt_uuid_list_json(
                    override_ids_val.as_ref(),
                ),
                effective_visibility_scope,
                avatar_version: row.get("avatar_version"),
                presence: PresenceStatus::Offline,
                storage_quota_bytes: row.get::<i64, _>("storage_quota_bytes").max(0) as u64,
                storage_used_bytes: row.get::<i64, _>("storage_used_bytes").max(0) as u64,
            }
        }
    };

    summary.presence = state.hub.presence_of(summary.id).await;

    let _ = record_audit_event(
        &state.store,
        Some(claims.sub),
        None,
        "admin.update_user",
        "user",
        Some(user_id),
        serde_json::json!({
            "department_id": req.department_id,
            "position_id": req.position_id,
            "visibility_scope_override": req.visibility_scope_override.map(|s| s.as_str()),
        }),
    )
    .await;

    if let Ok(access) = resolve_user_access(&state, user_id).await {
        let all_depts = load_all_departments_cached(&state).await;
        let meta = build_connected_user_meta(&access, &all_depts);
        state.hub.update_user_meta(user_id, meta).await;
    }

    Ok(Json(summary))
}

pub async fn update_user_storage_quota(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Path(user_id): Path<Uuid>,
    Json(req): Json<UpdateUserStorageQuotaRequest>,
) -> Result<Json<UpdateUserStorageQuotaResponse>, AppError> {
    require_permission(&state, claims.sub, Permission::ManageUsers).await?;

    if req.storage_quota_bytes > MAX_STORAGE_QUOTA_BYTES {
        return Err(AppError::BadRequest(
            "storage_quota_bytes exceeds maximum allowed limit (100 GiB)".to_string(),
        ));
    }

    let (old_quota_bytes, storage_used_bytes) = match &state.store {
        DataStore::Memory(mem) => {
            mem.update_user_storage_quota(user_id, req.storage_quota_bytes)
                .await?
        }
        DataStore::Postgres(pool) => {
            let mut tx = pool
                .begin()
                .await
                .map_err(|e| AppError::Internal(format!("begin quota update tx failed: {e}")))?;

            let old_quota: Option<i64> =
                sqlx::query_scalar("SELECT storage_quota_bytes FROM users WHERE id = $1 FOR UPDATE")
                    .bind(user_id)
                    .fetch_optional(&mut *tx)
                    .await
                    .map_err(|e| AppError::Internal(format!("lookup user quota failed: {e}")))?;
            let old_quota =
                old_quota.ok_or_else(|| AppError::NotFound("User not found".to_string()))?;

            sqlx::query(
                "UPDATE users SET storage_quota_bytes = $1, updated_at = NOW() WHERE id = $2",
            )
            .bind(req.storage_quota_bytes as i64)
            .bind(user_id)
            .execute(&mut *tx)
            .await
            .map_err(|e| AppError::Internal(format!("update storage quota failed: {e}")))?;

            let used: i64 = sqlx::query_scalar(
                "SELECT COALESCE(SUM(size_bytes)::bigint, 0) FROM personal_documents WHERE owner_id = $1",
            )
            .bind(user_id)
            .fetch_one(&mut *tx)
            .await
            .map_err(|e| AppError::Internal(format!("sum used storage failed: {e}")))?;

            tx.commit()
                .await
                .map_err(|e| AppError::Internal(format!("commit quota update failed: {e}")))?;

            (old_quota.max(0) as u64, used.max(0) as u64)
        }
    };

    let _ = record_audit_event_ex(
        &state.store,
        Some(claims.sub),
        Some(claims.dev),
        "admin.update_storage_quota",
        shared_protocol::auth::AuditCategory::Admin,
        shared_protocol::auth::AuditSeverity::Info,
        shared_protocol::auth::AuditOutcome::Success,
        "user",
        Some(user_id),
        serde_json::json!({
            "old_quota_bytes": old_quota_bytes,
            "new_quota_bytes": req.storage_quota_bytes,
            "storage_used_bytes": storage_used_bytes,
        }),
    )
    .await;

    Ok(Json(UpdateUserStorageQuotaResponse {
        user_id,
        storage_quota_bytes: req.storage_quota_bytes,
        storage_used_bytes,
    }))
}

pub async fn bulk_provision_users(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Json(req): Json<BulkProvisionRequest>,
) -> Result<Json<BulkProvisionResponse>, AppError> {
    require_permission(&state, claims.sub, Permission::ManageUsers).await?;

    let mut provisioned = Vec::new();
    let mut errors = Vec::new();

    for item in req.users {
        match provision_user_inner(&state, claims.sub, &item).await {
            Ok(resp) => provisioned.push(resp),
            Err(err) => errors.push(BulkProvisionError {
                employee_code: item.employee_code,
                reason: err.to_string(),
            }),
        }
    }

    let _ = record_audit_event_ex(
        &state.store,
        Some(claims.sub),
        Some(claims.dev),
        "admin.bulk_provision_users",
        shared_protocol::auth::AuditCategory::Admin,
        if errors.is_empty() {
            shared_protocol::auth::AuditSeverity::Info
        } else {
            shared_protocol::auth::AuditSeverity::Warning
        },
        shared_protocol::auth::AuditOutcome::Success,
        "user",
        None,
        serde_json::json!({
            "provisioned_count": provisioned.len(),
            "error_count": errors.len(),
        }),
    )
    .await;

    Ok(Json(BulkProvisionResponse {
        provisioned,
        errors,
    }))
}

pub async fn reset_activation_code(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Path(user_id): Path<Uuid>,
) -> Result<Json<ProvisionUserResponse>, AppError> {
    require_permission(&state, claims.sub, Permission::ManageUsers).await?;

    let resp = match &state.store {
        DataStore::Memory(mem) => mem.reset_activation(user_id, 24).await?,
        DataStore::Postgres(pool) => {
            let mut tx = pool
                .begin()
                .await
                .map_err(|e| AppError::Internal(format!("begin tx failed: {e}")))?;

            let emp: Option<String> =
                sqlx::query_scalar("SELECT employee_code FROM users WHERE id = $1")
                    .bind(user_id)
                    .fetch_optional(&mut *tx)
                    .await
                    .map_err(|e| AppError::Internal(format!("lookup user failed: {e}")))?;
            let employee_code =
                emp.ok_or_else(|| AppError::NotFound("User not found".to_string()))?;

            sqlx::query(
                "UPDATE activation_codes SET used_at = NOW() WHERE user_id = $1 AND used_at IS NULL",
            )
            .bind(user_id)
            .execute(&mut *tx)
            .await
            .map_err(|e| AppError::Internal(format!("invalidate old codes failed: {e}")))?;

            let activation_code = generate_activation_code();
            let code_hash = sha256_hex(activation_code.as_bytes());
            let expires_at = Utc::now() + Duration::hours(24);
            sqlx::query(
                "INSERT INTO activation_codes (id, user_id, code_hash, expires_at, created_by) VALUES ($1, $2, $3, $4, $5)",
            )
            .bind(Uuid::now_v7())
            .bind(user_id)
            .bind(&code_hash)
            .bind(expires_at)
            .bind(claims.sub)
            .execute(&mut *tx)
            .await
            .map_err(|e| AppError::Internal(format!("insert new code failed: {e}")))?;

            sqlx::query(
                "UPDATE users SET status = 'pending_activation', must_change_password = TRUE, updated_at = NOW() WHERE id = $1",
            )
            .bind(user_id)
            .execute(&mut *tx)
            .await
            .map_err(|e| AppError::Internal(format!("update user status failed: {e}")))?;

            tx.commit()
                .await
                .map_err(|e| AppError::Internal(format!("commit reset failed: {e}")))?;

            ProvisionUserResponse {
                user_id,
                employee_code,
                activation_code,
                expires_at,
            }
        }
    };

    state
        .hub
        .force_logout_user(user_id, "activation_reset_by_admin")
        .await;

    let _ = record_audit_event(
        &state.store,
        Some(claims.sub),
        None,
        "admin.reset_activation",
        "user",
        Some(user_id),
        serde_json::json!({}),
    )
    .await;

    Ok(Json(resp))
}

#[derive(Serialize)]
pub struct UpdateStatusResponse {
    pub user_id: Uuid,
    pub status: AccountStatus,
}

pub async fn update_user_status(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Path(user_id): Path<Uuid>,
    Json(req): Json<UpdateUserStatusRequest>,
) -> Result<Json<UpdateStatusResponse>, AppError> {
    require_permission(&state, claims.sub, Permission::ManageUsers).await?;

    match &state.store {
        DataStore::Memory(mem) => mem.update_user_status(user_id, req.status).await?,
        DataStore::Postgres(pool) => {
            let result = sqlx::query(
                "UPDATE users SET status = $1, updated_at = NOW() WHERE id = $2",
            )
            .bind(req.status.as_str())
            .bind(user_id)
            .execute(pool)
            .await
            .map_err(|e| AppError::Internal(format!("update status failed: {e}")))?;
            if result.rows_affected() == 0 {
                return Err(AppError::NotFound("User not found".to_string()));
            }
        }
    }

    if matches!(
        req.status,
        AccountStatus::Suspended | AccountStatus::Deactivated
    ) {
        state
            .infra
            .mark_user_revoked(user_id, state.security.tokens.ttl_seconds().max(60) as u64)
            .await;
        state
            .hub
            .force_logout_user(user_id, "account_suspended_by_admin")
            .await;
    }

    let status_severity = if matches!(
        req.status,
        AccountStatus::Suspended | AccountStatus::Deactivated
    ) {
        shared_protocol::auth::AuditSeverity::Warning
    } else {
        shared_protocol::auth::AuditSeverity::Info
    };
    let _ = record_audit_event_ex(
        &state.store,
        Some(claims.sub),
        Some(claims.dev),
        "admin.update_user_status",
        shared_protocol::auth::AuditCategory::Admin,
        status_severity,
        shared_protocol::auth::AuditOutcome::Success,
        "user",
        Some(user_id),
        serde_json::json!({ "status": req.status.as_str() }),
    )
    .await;

    Ok(Json(UpdateStatusResponse {
        user_id,
        status: req.status,
    }))
}

#[derive(Serialize)]
pub struct RevokeSessionsResponse {
    pub user_id: Uuid,
    pub revoked_devices: u64,
    pub disconnected_sockets: usize,
}

pub async fn revoke_user_sessions(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Path(user_id): Path<Uuid>,
) -> Result<Json<RevokeSessionsResponse>, AppError> {
    require_permission(&state, claims.sub, Permission::ManageUsers).await?;

    let revoked_devices = match &state.store {
        DataStore::Memory(mem) => mem.revoke_user_sessions(user_id).await,
        DataStore::Postgres(pool) => {
            let result = sqlx::query(
                "UPDATE user_devices SET revoked_at = NOW() WHERE user_id = $1 AND revoked_at IS NULL",
            )
            .bind(user_id)
            .execute(pool)
            .await
            .map_err(|e| AppError::Internal(format!("revoke sessions failed: {e}")))?;
            result.rows_affected()
        }
    };

    state
        .infra
        .mark_user_revoked(user_id, state.security.tokens.ttl_seconds().max(60) as u64)
        .await;
    let disconnected_sockets = state
        .hub
        .force_logout_user(user_id, "session_revoked_by_admin")
        .await;

    let _ = record_audit_event(
        &state.store,
        Some(claims.sub),
        None,
        "admin.revoke_sessions",
        "user",
        Some(user_id),
        serde_json::json!({
            "revoked_devices": revoked_devices,
            "disconnected_sockets": disconnected_sockets
        }),
    )
    .await;

    Ok(Json(RevokeSessionsResponse {
        user_id,
        revoked_devices,
        disconnected_sockets,
    }))
}

// --- Department CRUD (Board / Khoa / Phong / Trung tam / To truc) ---

pub async fn list_admin_departments(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
) -> Result<Json<Vec<DepartmentDto>>, AppError> {
    require_any_permission(
        &state,
        claims.sub,
        &[
            Permission::ManageDepartments,
            Permission::ManageUsers,
            Permission::ManagePositions,
        ],
    )
    .await?;

    Ok(Json(load_all_departments(&state).await?))
}

pub async fn create_department(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Json(req): Json<CreateDepartmentRequest>,
) -> Result<Json<DepartmentDto>, AppError> {
    require_permission(&state, claims.sub, Permission::ManageDepartments).await?;

    let code = req.code.trim().to_uppercase();
    if code.is_empty() || req.name.trim().is_empty() {
        return Err(AppError::BadRequest(
            "department code and name are required".to_string(),
        ));
    }
    let sort_order = req.sort_order.unwrap_or(0);
    let is_active = req.is_active.unwrap_or(true);
    let auto_create_room = req.auto_create_room.unwrap_or(true);

    let dto = match &state.store {
        DataStore::Memory(mem) => mem.create_department(claims.sub, &req).await?,
        DataStore::Postgres(pool) => {
            let id = Uuid::now_v7();
            let mut tx = pool
                .begin()
                .await
                .map_err(|e| AppError::Internal(format!("begin dept tx failed: {e}")))?;

            sqlx::query(
                r#"
                INSERT INTO departments (id, parent_id, code, name, sort_order, unit_type, description, is_active)
                VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
                "#,
            )
            .bind(id)
            .bind(req.parent_id)
            .bind(&code)
            .bind(req.name.trim())
            .bind(sort_order)
            .bind(req.unit_type.as_str())
            .bind(req.description.trim())
            .bind(is_active)
            .execute(&mut *tx)
            .await
            .map_err(|e| {
                if e.to_string().contains("duplicate key") {
                    AppError::Conflict("Department code already exists".to_string())
                } else {
                    AppError::Internal(format!("create department failed: {e}"))
                }
            })?;

            if auto_create_room {
                let conv_id = Uuid::now_v7();
                sqlx::query(
                    "INSERT INTO conversations (id, type, title, department_id, is_e2ee, created_by) VALUES ($1, 'department', $2, $3, FALSE, $4)",
                )
                .bind(conv_id)
                .bind(req.name.trim())
                .bind(id)
                .bind(claims.sub)
                .execute(&mut *tx)
                .await
                .map_err(|e| AppError::Internal(format!("auto create dept room failed: {e}")))?;

                sqlx::query(
                    "INSERT INTO conversation_members (conversation_id, user_id, role) VALUES ($1, $2, 'owner') ON CONFLICT DO NOTHING",
                )
                .bind(conv_id)
                .bind(claims.sub)
                .execute(&mut *tx)
                .await
                .map_err(|e| AppError::Internal(format!("add owner to dept room failed: {e}")))?;
            }

            tx.commit()
                .await
                .map_err(|e| AppError::Internal(format!("commit dept tx failed: {e}")))?;

            DepartmentDto {
                id,
                parent_id: req.parent_id,
                code: code.clone(),
                name: req.name.trim().to_string(),
                sort_order,
                unit_type: req.unit_type,
                description: req.description.trim().to_string(),
                is_active,
                staff_count: 0,
            }
        }
    };

    let _ = record_audit_event(
        &state.store,
        Some(claims.sub),
        None,
        "admin.create_department",
        "department",
        Some(dto.id),
        serde_json::json!({ "code": dto.code, "unit_type": dto.unit_type.as_str(), "auto_create_room": auto_create_room }),
    )
    .await;

    refresh_connected_users_meta(&state).await;
    Ok(Json(dto))
}

pub async fn update_department(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Path(dept_id): Path<Uuid>,
    Json(req): Json<UpdateDepartmentRequest>,
) -> Result<Json<DepartmentDto>, AppError> {
    require_permission(&state, claims.sub, Permission::ManageDepartments).await?;

    let dto = match &state.store {
        DataStore::Memory(mem) => mem.update_department(dept_id, &req).await?,
        DataStore::Postgres(pool) => {
            let code = req.code.trim().to_uppercase();
            if code.is_empty() || req.name.trim().is_empty() {
                return Err(AppError::BadRequest(
                    "department code and name are required".to_string(),
                ));
            }
            let all_depts = load_all_departments(&state).await?;
            if !all_depts.iter().any(|d| d.id == dept_id) {
                return Err(AppError::NotFound("Department not found".to_string()));
            }
            if would_create_department_cycle(&all_depts, dept_id, req.parent_id) {
                return Err(AppError::BadRequest(
                    "Cannot assign parent department that creates a cycle".to_string(),
                ));
            }

            let new_name = req.name.trim().to_string();
            let mut tx = pool
                .begin()
                .await
                .map_err(|e| AppError::Internal(format!("begin update dept tx failed: {e}")))?;

            let row = sqlx::query(
                r#"
                UPDATE departments
                SET parent_id = $1,
                    code = $2,
                    name = $3,
                    unit_type = $4,
                    description = $5,
                    sort_order = COALESCE($6, sort_order),
                    is_active = COALESCE($7, is_active),
                    updated_at = NOW()
                WHERE id = $8
                RETURNING id, parent_id, code, name, sort_order, unit_type, description, is_active,
                          (SELECT COUNT(*)::int FROM users u WHERE u.department_id = $8 AND u.status <> 'deactivated') AS staff_count
                "#,
            )
            .bind(req.parent_id)
            .bind(&code)
            .bind(&new_name)
            .bind(req.unit_type.as_str())
            .bind(req.description.trim())
            .bind(req.sort_order)
            .bind(req.is_active)
            .bind(dept_id)
            .fetch_one(&mut *tx)
            .await
            .map_err(|e| {
                if e.to_string().contains("duplicate key") {
                    AppError::Conflict("Department code already exists".to_string())
                } else {
                    AppError::Internal(format!("update department failed: {e}"))
                }
            })?;

            sqlx::query(
                r#"
                UPDATE conversations
                SET title = $1, updated_at = NOW()
                WHERE type = 'department'
                  AND department_id = $2
                  AND COALESCE(title, '') <> 'Thông báo toàn viện'
                "#,
            )
            .bind(&new_name)
            .bind(dept_id)
            .execute(&mut *tx)
            .await
            .map_err(|e| AppError::Internal(format!("rename dept room failed: {e}")))?;

            tx.commit()
                .await
                .map_err(|e| AppError::Internal(format!("commit update dept failed: {e}")))?;

            DepartmentDto {
                id: row.get("id"),
                parent_id: row.get("parent_id"),
                code: row.get("code"),
                name: row.get("name"),
                sort_order: row.get("sort_order"),
                unit_type: DepartmentUnitType::from_db_str(&row.get::<String, _>("unit_type")),
                description: row.get("description"),
                is_active: row.get("is_active"),
                staff_count: row.get::<i32, _>("staff_count").max(0) as u32,
            }
        }
    };

    let _ = record_audit_event(
        &state.store,
        Some(claims.sub),
        None,
        "admin.update_department",
        "department",
        Some(dept_id),
        serde_json::json!({ "code": dto.code, "unit_type": dto.unit_type.as_str(), "is_active": dto.is_active }),
    )
    .await;

    refresh_connected_users_meta(&state).await;
    Ok(Json(dto))
}

#[derive(Serialize)]
pub struct DeleteResponse {
    pub deleted: bool,
    pub id: Uuid,
}

pub async fn delete_department(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Path(dept_id): Path<Uuid>,
) -> Result<Json<DeleteResponse>, AppError> {
    require_permission(&state, claims.sub, Permission::ManageDepartments).await?;

    match &state.store {
        DataStore::Memory(mem) => mem.delete_department(dept_id).await?,
        DataStore::Postgres(pool) => {
            let staff_count: i64 =
                sqlx::query_scalar("SELECT COUNT(*) FROM users WHERE department_id = $1")
                    .bind(dept_id)
                    .fetch_one(pool)
                    .await
                    .map_err(|e| AppError::Internal(format!("check dept staff failed: {e}")))?;
            if staff_count > 0 {
                return Err(AppError::Conflict(
                    "Cannot delete department that still has assigned staff".to_string(),
                ));
            }
            let child_count: i64 =
                sqlx::query_scalar("SELECT COUNT(*) FROM departments WHERE parent_id = $1")
                    .bind(dept_id)
                    .fetch_one(pool)
                    .await
                    .map_err(|e| AppError::Internal(format!("check dept children failed: {e}")))?;
            if child_count > 0 {
                return Err(AppError::Conflict(
                    "Cannot delete department that still has child units".to_string(),
                ));
            }
            let res = sqlx::query("DELETE FROM departments WHERE id = $1")
                .bind(dept_id)
                .execute(pool)
                .await
                .map_err(|e| AppError::Internal(format!("delete department failed: {e}")))?;
            if res.rows_affected() == 0 {
                return Err(AppError::NotFound("Department not found".to_string()));
            }
        }
    }

    let _ = record_audit_event(
        &state.store,
        Some(claims.sub),
        None,
        "admin.delete_department",
        "department",
        Some(dept_id),
        serde_json::json!({}),
    )
    .await;

    refresh_connected_users_meta(&state).await;
    Ok(Json(DeleteResponse {
        deleted: true,
        id: dept_id,
    }))
}

// --- Dynamic Position & Permission CRUD ---

pub async fn list_positions(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
) -> Result<Json<Vec<PositionDto>>, AppError> {
    require_any_permission(
        &state,
        claims.sub,
        &[Permission::ManagePositions, Permission::ManageUsers],
    )
    .await?;

    match &state.store {
        DataStore::Memory(mem) => Ok(Json(mem.list_positions().await)),
        DataStore::Postgres(pool) => {
            let rows = sqlx::query(
                r#"
                SELECT p.id, p.code, p.name, p.description, p.level, p.is_system,
                       p.permissions, p.default_visibility_scope, p.default_visible_department_ids,
                       (SELECT COUNT(*)::int FROM users u WHERE u.position_id = p.id) AS user_count
                FROM positions p
                ORDER BY p.level ASC, p.name ASC
                "#,
            )
            .fetch_all(pool)
            .await
            .map_err(|e| AppError::Internal(format!("list positions failed: {e}")))?;

            let items = rows
                .into_iter()
                .map(|r| {
                    let perms_val: serde_json::Value = r.get("permissions");
                    let vis_ids_val: serde_json::Value = r.get("default_visible_department_ids");
                    PositionDto {
                        id: r.get("id"),
                        code: r.get("code"),
                        name: r.get("name"),
                        description: r.get("description"),
                        level: r.get("level"),
                        is_system: r.get("is_system"),
                        permissions: parse_permissions_json(&perms_val),
                        default_visibility_scope: VisibilityScope::from_db_str(
                            &r.get::<String, _>("default_visibility_scope"),
                        ),
                        default_visible_department_ids: parse_uuid_list_json(&vis_ids_val),
                        user_count: r.get::<i32, _>("user_count").max(0) as u32,
                    }
                })
                .collect();

            Ok(Json(items))
        }
    }
}

pub async fn create_position(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Json(req): Json<CreatePositionRequest>,
) -> Result<Json<PositionDto>, AppError> {
    require_permission(&state, claims.sub, Permission::ManagePositions).await?;

    let dto = match &state.store {
        DataStore::Memory(mem) => mem.create_position(&req).await?,
        DataStore::Postgres(pool) => {
            let code = req.code.trim().to_uppercase();
            if code.is_empty() || req.name.trim().is_empty() {
                return Err(AppError::BadRequest(
                    "position code and name are required".to_string(),
                ));
            }
            let id = Uuid::now_v7();
            let level = req.level.unwrap_or(100);
            let perms_json = permissions_to_json(&req.permissions);
            let vis_ids_json = uuid_list_to_json(&req.default_visible_department_ids);

            sqlx::query(
                r#"
                INSERT INTO positions (id, code, name, description, level, is_system, permissions, default_visibility_scope, default_visible_department_ids)
                VALUES ($1, $2, $3, $4, $5, FALSE, $6, $7, $8)
                "#,
            )
            .bind(id)
            .bind(&code)
            .bind(req.name.trim())
            .bind(req.description.trim())
            .bind(level)
            .bind(&perms_json)
            .bind(req.default_visibility_scope.as_str())
            .bind(&vis_ids_json)
            .execute(pool)
            .await
            .map_err(|e| {
                if e.to_string().contains("duplicate key") {
                    AppError::Conflict("Position code already exists".to_string())
                } else {
                    AppError::Internal(format!("create position failed: {e}"))
                }
            })?;

            PositionDto {
                id,
                code,
                name: req.name.trim().to_string(),
                description: req.description.trim().to_string(),
                level,
                is_system: false,
                permissions: req.permissions.clone(),
                default_visibility_scope: req.default_visibility_scope,
                default_visible_department_ids: req.default_visible_department_ids.clone(),
                user_count: 0,
            }
        }
    };

    let _ = record_audit_event(
        &state.store,
        Some(claims.sub),
        None,
        "admin.create_position",
        "position",
        Some(dto.id),
        serde_json::json!({ "code": dto.code }),
    )
    .await;

    Ok(Json(dto))
}

pub async fn update_position(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Path(pos_id): Path<Uuid>,
    Json(req): Json<UpdatePositionRequest>,
) -> Result<Json<PositionDto>, AppError> {
    require_permission(&state, claims.sub, Permission::ManagePositions).await?;

    let dto = match &state.store {
        DataStore::Memory(mem) => mem.update_position(pos_id, &req).await?,
        DataStore::Postgres(pool) => {
            let code = req.code.trim().to_uppercase();
            if code.is_empty() || req.name.trim().is_empty() {
                return Err(AppError::BadRequest(
                    "position code and name are required".to_string(),
                ));
            }
            let existing = sqlx::query(
                "SELECT code, is_system, level FROM positions WHERE id = $1",
            )
            .bind(pos_id)
            .fetch_optional(pool)
            .await
            .map_err(|e| AppError::Internal(format!("lookup position failed: {e}")))?
            .ok_or_else(|| AppError::NotFound("Position not found".to_string()))?;

            let is_system: bool = existing.get("is_system");
            let existing_code: String = existing.get("code");
            let existing_level: i32 = existing.get("level");

            let mut perms = req.permissions.clone();
            if pos_id == POS_ADMIN_IT {
                for mandatory in [
                    Permission::ManageUsers,
                    Permission::ManageDepartments,
                    Permission::ManagePositions,
                    Permission::ViewAuditLogs,
                ] {
                    if !perms.contains(&mandatory) {
                        perms.push(mandatory);
                    }
                }
            }
            let final_scope = if pos_id == POS_ADMIN_IT {
                VisibilityScope::AllHospital
            } else {
                req.default_visibility_scope
            };
            let final_code = if is_system { existing_code } else { code };
            let final_level = req.level.unwrap_or(existing_level);
            let perms_json = permissions_to_json(&perms);
            let vis_ids_json = uuid_list_to_json(&req.default_visible_department_ids);

            let row = sqlx::query(
                r#"
                UPDATE positions
                SET code = $1,
                    name = $2,
                    description = $3,
                    level = $4,
                    permissions = $5,
                    default_visibility_scope = $6,
                    default_visible_department_ids = $7,
                    updated_at = NOW()
                WHERE id = $8
                RETURNING (SELECT COUNT(*)::int FROM users u WHERE u.position_id = $8) AS user_count
                "#,
            )
            .bind(&final_code)
            .bind(req.name.trim())
            .bind(req.description.trim())
            .bind(final_level)
            .bind(&perms_json)
            .bind(final_scope.as_str())
            .bind(&vis_ids_json)
            .bind(pos_id)
            .fetch_one(pool)
            .await
            .map_err(|e| {
                if e.to_string().contains("duplicate key") {
                    AppError::Conflict("Position code already exists".to_string())
                } else {
                    AppError::Internal(format!("update position failed: {e}"))
                }
            })?;

            PositionDto {
                id: pos_id,
                code: final_code,
                name: req.name.trim().to_string(),
                description: req.description.trim().to_string(),
                level: final_level,
                is_system,
                permissions: perms,
                default_visibility_scope: final_scope,
                default_visible_department_ids: req.default_visible_department_ids.clone(),
                user_count: row.get::<i32, _>("user_count").max(0) as u32,
            }
        }
    };

    let _ = record_audit_event(
        &state.store,
        Some(claims.sub),
        None,
        "admin.update_position",
        "position",
        Some(pos_id),
        serde_json::json!({ "code": dto.code, "visibility_scope": dto.default_visibility_scope.as_str() }),
    )
    .await;

    refresh_connected_users_meta(&state).await;
    Ok(Json(dto))
}

pub async fn delete_position(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Path(pos_id): Path<Uuid>,
) -> Result<Json<DeleteResponse>, AppError> {
    require_permission(&state, claims.sub, Permission::ManagePositions).await?;

    match &state.store {
        DataStore::Memory(mem) => mem.delete_position(pos_id).await?,
        DataStore::Postgres(pool) => {
            let is_system: Option<bool> =
                sqlx::query_scalar("SELECT is_system FROM positions WHERE id = $1")
                    .bind(pos_id)
                    .fetch_optional(pool)
                    .await
                    .map_err(|e| AppError::Internal(format!("lookup position failed: {e}")))?;
            let is_system =
                is_system.ok_or_else(|| AppError::NotFound("Position not found".to_string()))?;
            if is_system {
                return Err(AppError::BadRequest(
                    "System positions cannot be deleted".to_string(),
                ));
            }
            let assigned: i64 =
                sqlx::query_scalar("SELECT COUNT(*) FROM users WHERE position_id = $1")
                    .bind(pos_id)
                    .fetch_one(pool)
                    .await
                    .map_err(|e| AppError::Internal(format!("check position users failed: {e}")))?;
            if assigned > 0 {
                return Err(AppError::Conflict(
                    "Cannot delete position that is still assigned to users".to_string(),
                ));
            }
            sqlx::query("DELETE FROM positions WHERE id = $1")
                .bind(pos_id)
                .execute(pool)
                .await
                .map_err(|e| AppError::Internal(format!("delete position failed: {e}")))?;
        }
    }

    let _ = record_audit_event(
        &state.store,
        Some(claims.sub),
        None,
        "admin.delete_position",
        "position",
        Some(pos_id),
        serde_json::json!({}),
    )
    .await;

    refresh_connected_users_meta(&state).await;
    Ok(Json(DeleteResponse {
        deleted: true,
        id: pos_id,
    }))
}

#[derive(Deserialize, Default)]
pub struct AuditQuery {
    pub limit: Option<usize>,
    pub offset: Option<usize>,
    pub q: Option<String>,
    pub action: Option<String>,
    pub category: Option<String>,
    pub severity: Option<String>,
    pub outcome: Option<String>,
    pub actor_user_id: Option<Uuid>,
    pub target_type: Option<String>,
    pub from: Option<String>,
    pub to: Option<String>,
    pub format: Option<String>,
}

impl AuditQuery {
    fn to_filter(&self, default_limit: usize, max_limit: usize) -> AuditQueryFilter {
        let parse_dt = |raw: Option<&str>| -> Option<chrono::DateTime<chrono::Utc>> {
            raw.and_then(|s| chrono::DateTime::parse_from_rfc3339(s.trim()).ok())
                .map(|dt| dt.with_timezone(&chrono::Utc))
        };
        let category = self
            .category
            .as_deref()
            .map(str::trim)
            .filter(|s| !s.is_empty())
            .map(shared_protocol::auth::AuditCategory::from_db_str);
        let severity = self
            .severity
            .as_deref()
            .map(str::trim)
            .filter(|s| !s.is_empty())
            .map(shared_protocol::auth::AuditSeverity::from_db_str);
        let outcome = self
            .outcome
            .as_deref()
            .map(str::trim)
            .filter(|s| !s.is_empty())
            .map(shared_protocol::auth::AuditOutcome::from_db_str);

        AuditQueryFilter {
            q: self.q.clone(),
            action: self.action.clone(),
            category,
            severity,
            outcome,
            actor_user_id: self.actor_user_id,
            target_type: self.target_type.clone(),
            from: parse_dt(self.from.as_deref()),
            to: parse_dt(self.to.as_deref()),
            limit: self.limit.unwrap_or(default_limit).clamp(1, max_limit),
            offset: self.offset.unwrap_or(0),
        }
    }
}

pub async fn list_audit_logs(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Query(query): Query<AuditQuery>,
) -> Result<Json<Vec<AuditLogDto>>, AppError> {
    require_permission(&state, claims.sub, Permission::ViewAuditLogs).await?;

    let filter = query.to_filter(100, 500);
    let page = query_audit_logs(&state.store, &filter).await?;
    Ok(Json(page.items))
}

pub async fn search_audit_logs(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Query(query): Query<AuditQuery>,
) -> Result<Json<shared_protocol::auth::AuditLogPageResponse>, AppError> {
    require_permission(&state, claims.sub, Permission::ViewAuditLogs).await?;

    let filter = query.to_filter(50, 500);
    let page = query_audit_logs(&state.store, &filter).await?;
    Ok(Json(page))
}

pub async fn export_audit_logs(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Query(query): Query<AuditQuery>,
) -> Result<axum::response::Response, AppError> {
    use axum::{
        http::{StatusCode, header},
        response::IntoResponse,
    };

    require_permission(&state, claims.sub, Permission::ViewAuditLogs).await?;

    let format = query
        .format
        .as_deref()
        .unwrap_or("csv")
        .trim()
        .to_ascii_lowercase();
    if format != "csv" && format != "json" {
        return Err(AppError::BadRequest(
            "format must be 'csv' or 'json'".to_string(),
        ));
    }

    let filter = query.to_filter(5000, 5000);
    let page = query_audit_logs(&state.store, &filter).await?;

    let _ = record_audit_event_ex(
        &state.store,
        Some(claims.sub),
        Some(claims.dev),
        "admin.export_audit_logs",
        shared_protocol::auth::AuditCategory::Admin,
        shared_protocol::auth::AuditSeverity::Warning,
        shared_protocol::auth::AuditOutcome::Success,
        "audit_log",
        None,
        serde_json::json!({
            "format": format,
            "exported_count": page.items.len(),
            "q": filter.q,
            "category": filter.category.map(|c| c.as_str()),
            "severity": filter.severity.map(|s| s.as_str()),
            "outcome": filter.outcome.map(|o| o.as_str()),
        }),
    )
    .await;

    let stamp = chrono::Utc::now().format("%Y%m%d-%H%M%S");
    if format == "json" {
        let body = serde_json::to_string_pretty(&page.items)
            .map_err(|e| AppError::Internal(format!("serialize audit export failed: {e}")))?;
        let disposition = format!("attachment; filename=\"bvdkkh-audit-logs-{stamp}.json\"");
        Ok((
            StatusCode::OK,
            [
                (header::CONTENT_TYPE, "application/json; charset=utf-8".to_string()),
                (header::CONTENT_DISPOSITION, disposition),
            ],
            body,
        )
            .into_response())
    } else {
        let csv = render_audit_logs_csv(&page.items);
        let disposition = format!("attachment; filename=\"bvdkkh-audit-logs-{stamp}.csv\"");
        Ok((
            StatusCode::OK,
            [
                (header::CONTENT_TYPE, "text/csv; charset=utf-8".to_string()),
                (header::CONTENT_DISPOSITION, disposition),
            ],
            csv,
        )
            .into_response())
    }
}

pub async fn verify_audit_logs(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
) -> Result<Json<shared_protocol::auth::AuditChainVerifyResponse>, AppError> {
    require_permission(&state, claims.sub, Permission::ViewAuditLogs).await?;

    let report = verify_audit_chain(&state.store).await?;
    let severity = if report.valid {
        shared_protocol::auth::AuditSeverity::Info
    } else {
        shared_protocol::auth::AuditSeverity::Critical
    };
    let outcome = if report.valid {
        shared_protocol::auth::AuditOutcome::Success
    } else {
        shared_protocol::auth::AuditOutcome::Failure
    };

    let _ = record_audit_event_ex(
        &state.store,
        Some(claims.sub),
        Some(claims.dev),
        "admin.verify_audit_chain",
        shared_protocol::auth::AuditCategory::Security,
        severity,
        outcome,
        "audit_log",
        report.first_broken_id,
        serde_json::json!({
            "valid": report.valid,
            "checked_count": report.checked_count,
            "legacy_count": report.legacy_count,
            "first_broken_seq": report.first_broken_seq,
        }),
    )
    .await;

    Ok(Json(report))
}
