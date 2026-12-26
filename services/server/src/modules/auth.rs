use crate::error::AppError;
use crate::modules::access::{load_all_departments, resolve_user_access};
use crate::modules::audit::{record_audit_event, record_security_event};
use shared_protocol::auth::{AuditOutcome, AuditSeverity};
use crate::security::{RequireAuth, hash_password_async, sha256_hex, verify_password_async};
use crate::state::AppState;
use crate::store::DataStore;
use axum::{Json, extract::State};
use chrono::{DateTime, Utc};
use rand::RngCore;
use serde::Serialize;
use shared_protocol::auth::{
    ActivateAccountRequest, AuthResponse, LoginRequest, MeProfileDto, RefreshTokenRequest,
    UserRole,
};
use sqlx::Row;
use uuid::Uuid;

fn generate_refresh_token() -> String {
    let mut raw = [0u8; 32];
    rand::thread_rng().fill_bytes(&mut raw);
    hex::encode(raw)
}

#[derive(Serialize)]
pub struct LogoutResponse {
    pub revoked: bool,
}

async fn enrich_auth_response(
    state: &AppState,
    access_token: String,
    refresh_token: String,
    user_id: Uuid,
    must_change_password: bool,
) -> Result<AuthResponse, AppError> {
    let access = resolve_user_access(state, user_id).await?;
    let all_depts = load_all_departments(state).await.unwrap_or_default();
    let live_presence = state.hub.presence_of(user_id).await;
    let presence = if live_presence == shared_protocol::org::PresenceStatus::Offline {
        access.presence_preference
    } else {
        live_presence
    };

    Ok(AuthResponse {
        access_token,
        refresh_token,
        expires_in_seconds: state.security.tokens.ttl_seconds(),
        user_id: access.user_id,
        employee_code: access.employee_code.clone(),
        full_name: access.full_name.clone(),
        role: access.role,
        must_change_password,
        issued_at: Utc::now(),
        title: access.title.clone(),
        department_id: access.department_id,
        position_id: access.position_id,
        position_name: access.position_name.clone(),
        permissions: access.permissions_vec(),
        effective_visibility_scope: access.effective_scope,
        visible_department_ids: access.visible_department_ids_vec(&all_depts),
        avatar_version: access.avatar_version,
        presence,
    })
}

pub async fn me(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
) -> Result<Json<MeProfileDto>, AppError> {
    let access = resolve_user_access(&state, claims.sub).await?;
    let all_depts = load_all_departments(&state).await.unwrap_or_default();
    let presence = state.hub.presence_of(claims.sub).await;
    Ok(Json(MeProfileDto {
        id: access.user_id,
        employee_code: access.employee_code.clone(),
        full_name: access.full_name.clone(),
        title: access.title.clone(),
        department_id: access.department_id,
        role: access.role,
        position_id: access.position_id,
        position_name: access.position_name.clone(),
        permissions: access.permissions_vec(),
        effective_visibility_scope: access.effective_scope,
        visible_department_ids: access.visible_department_ids_vec(&all_depts),
        avatar_version: access.avatar_version,
        presence: if presence == shared_protocol::org::PresenceStatus::Offline {
            access.presence_preference
        } else {
            presence
        },
    }))
}

pub async fn login(
    State(state): State<AppState>,
    Json(req): Json<LoginRequest>,
) -> Result<Json<AuthResponse>, AppError> {
    let employee_code = req.employee_code.trim().to_uppercase();
    if employee_code.is_empty() || req.password.is_empty() {
        return Err(AppError::BadRequest(
            "Employee code and password are required".to_string(),
        ));
    }
    let rl_key = format!("auth:login:{employee_code}");
    if let Err(err) = state.infra.check_auth_rate_limit(&rl_key, 10, 300).await {
        let _ = record_security_event(
            &state.store,
            None,
            Some(req.device.device_id),
            "auth.rate_limited",
            AuditSeverity::Warning,
            AuditOutcome::Denied,
            "user",
            None,
            serde_json::json!({ "employee_code": employee_code, "endpoint": "login" }),
        )
        .await;
        return Err(err);
    }

    let auth = match &state.store {
        DataStore::Memory(mem) => {
            let rec = match mem.login(&employee_code, &req.password, &req.device).await {
                Ok(rec) => rec,
                Err(err) => {
                    let _ = record_security_event(
                        &state.store,
                        None,
                        Some(req.device.device_id),
                        "auth.login_failed",
                        AuditSeverity::Warning,
                        AuditOutcome::Failure,
                        "user",
                        None,
                        serde_json::json!({
                            "employee_code": employee_code,
                            "reason": err.to_string(),
                            "platform": req.device.os_platform,
                        }),
                    )
                    .await;
                    return Err(err);
                }
            };
            let access_token = state.security.tokens.issue_access_token(
                rec.user_id,
                &rec.employee_code,
                rec.role,
                req.device.device_id,
            )?;
            enrich_auth_response(
                &state,
                access_token,
                rec.refresh_token,
                rec.user_id,
                rec.must_change_password,
            )
            .await?
        }
        DataStore::Postgres(pool) => {
            let row = sqlx::query(
                r#"
                SELECT id, employee_code, password_hash, full_name, role, status, must_change_password
                FROM users
                WHERE employee_code = $1
                "#,
            )
            .bind(&employee_code)
            .fetch_optional(pool)
            .await
            .map_err(|e| AppError::Internal(format!("login query failed: {e}")))?;

            let Some(row) = row else {
                let _ = record_security_event(
                    &state.store,
                    None,
                    Some(req.device.device_id),
                    "auth.login_failed",
                    AuditSeverity::Warning,
                    AuditOutcome::Failure,
                    "user",
                    None,
                    serde_json::json!({
                        "employee_code": employee_code,
                        "reason": "unknown_user",
                        "platform": req.device.os_platform,
                    }),
                )
                .await;
                return Err(AppError::Unauthorized("Invalid credentials".to_string()));
            };

            let user_id: Uuid = row.get("id");
            let status: String = row.get("status");
            if status != "active" {
                let _ = record_security_event(
                    &state.store,
                    Some(user_id),
                    Some(req.device.device_id),
                    "auth.login_failed",
                    AuditSeverity::Warning,
                    AuditOutcome::Denied,
                    "user",
                    Some(user_id),
                    serde_json::json!({
                        "employee_code": employee_code,
                        "reason": "account_not_active",
                        "status": status,
                    }),
                )
                .await;
                return Err(AppError::Forbidden(
                    "Account is not active. Please contact IT Admin.".to_string(),
                ));
            }
            let stored_hash: Option<String> = row.get("password_hash");
            let Some(hash) = stored_hash else {
                let _ = record_security_event(
                    &state.store,
                    Some(user_id),
                    Some(req.device.device_id),
                    "auth.login_failed",
                    AuditSeverity::Warning,
                    AuditOutcome::Denied,
                    "user",
                    Some(user_id),
                    serde_json::json!({
                        "employee_code": employee_code,
                        "reason": "requires_activation",
                    }),
                )
                .await;
                return Err(AppError::Forbidden(
                    "Account requires activation first".to_string(),
                ));
            };
            if !verify_password_async(req.password.clone(), hash).await? {
                let _ = record_security_event(
                    &state.store,
                    Some(user_id),
                    Some(req.device.device_id),
                    "auth.login_failed",
                    AuditSeverity::Warning,
                    AuditOutcome::Failure,
                    "user",
                    Some(user_id),
                    serde_json::json!({
                        "employee_code": employee_code,
                        "reason": "invalid_password",
                        "platform": req.device.os_platform,
                    }),
                )
                .await;
                return Err(AppError::Unauthorized("Invalid credentials".to_string()));
            }
            let _full_name: String = row.get("full_name");
            let role = UserRole::from_db_str(&row.get::<String, _>("role"));
            let must_change_password: bool = row.get("must_change_password");
            let refresh_token = generate_refresh_token();
            let refresh_hash = sha256_hex(refresh_token.as_bytes());
            let family_id = Uuid::now_v7();

            sqlx::query(
                r#"
                INSERT INTO user_devices (device_id, user_id, machine_name, os_platform, app_version, refresh_token_hash, token_family_id, revoked_at, last_seen_at)
                VALUES ($1, $2, $3, $4, $5, $6, $7, NULL, NOW())
                ON CONFLICT (user_id, device_id)
                DO UPDATE SET
                    machine_name = EXCLUDED.machine_name,
                    os_platform = EXCLUDED.os_platform,
                    app_version = EXCLUDED.app_version,
                    refresh_token_hash = EXCLUDED.refresh_token_hash,
                    token_family_id = EXCLUDED.token_family_id,
                    revoked_at = NULL,
                    last_seen_at = NOW()
                "#,
            )
            .bind(req.device.device_id)
            .bind(user_id)
            .bind(&req.device.machine_name)
            .bind(&req.device.os_platform)
            .bind(&req.device.app_version)
            .bind(&refresh_hash)
            .bind(family_id)
            .execute(pool)
            .await
            .map_err(|e| AppError::Internal(format!("device upsert failed: {e}")))?;

            let access_token = state.security.tokens.issue_access_token(
                user_id,
                &employee_code,
                role,
                req.device.device_id,
            )?;

            enrich_auth_response(
                &state,
                access_token,
                refresh_token,
                user_id,
                must_change_password,
            )
            .await?
        }
    };

    state.infra.reset_auth_rate_limit(&rl_key).await;
    state
        .infra
        .clear_device_revoked(auth.user_id, req.device.device_id)
        .await;

    let _ = record_audit_event(
        &state.store,
        Some(auth.user_id),
        Some(req.device.device_id),
        "auth.login",
        "user",
        Some(auth.user_id),
        serde_json::json!({ "platform": req.device.os_platform }),
    )
    .await;

    Ok(Json(auth))
}

pub async fn activate(
    State(state): State<AppState>,
    Json(req): Json<ActivateAccountRequest>,
) -> Result<Json<AuthResponse>, AppError> {
    let employee_code = req.employee_code.trim().to_uppercase();
    if employee_code.is_empty() || req.activation_code.trim().is_empty() {
        return Err(AppError::BadRequest(
            "Employee code and activation code are required".to_string(),
        ));
    }
    let rl_key = format!("auth:activate:{employee_code}");
    if let Err(err) = state.infra.check_auth_rate_limit(&rl_key, 10, 300).await {
        let _ = record_security_event(
            &state.store,
            None,
            Some(req.device.device_id),
            "auth.rate_limited",
            AuditSeverity::Warning,
            AuditOutcome::Denied,
            "user",
            None,
            serde_json::json!({ "employee_code": employee_code, "endpoint": "activate" }),
        )
        .await;
        return Err(err);
    }
    let new_password_hash = hash_password_async(req.new_password.clone()).await?;

    let auth = match &state.store {
        DataStore::Memory(mem) => {
            let rec = match mem
                .activate(
                    &employee_code,
                    &req.activation_code,
                    new_password_hash,
                    &req.device,
                )
                .await
            {
                Ok(rec) => rec,
                Err(err) => {
                    let _ = record_security_event(
                        &state.store,
                        None,
                        Some(req.device.device_id),
                        "auth.activate_failed",
                        AuditSeverity::Warning,
                        AuditOutcome::Failure,
                        "user",
                        None,
                        serde_json::json!({ "employee_code": employee_code, "reason": err.to_string() }),
                    )
                    .await;
                    return Err(err);
                }
            };
            let access_token = state.security.tokens.issue_access_token(
                rec.user_id,
                &rec.employee_code,
                rec.role,
                req.device.device_id,
            )?;
            enrich_auth_response(&state, access_token, rec.refresh_token, rec.user_id, false).await?
        }
        DataStore::Postgres(pool) => {
            let code_hash = sha256_hex(req.activation_code.trim().as_bytes());
            let mut tx = pool
                .begin()
                .await
                .map_err(|e| AppError::Internal(format!("begin tx failed: {e}")))?;

            let user_row = sqlx::query(
                "SELECT id, full_name, role FROM users WHERE employee_code = $1 FOR UPDATE",
            )
            .bind(&employee_code)
            .fetch_optional(&mut *tx)
            .await
            .map_err(|e| AppError::Internal(format!("user lookup failed: {e}")))?;

            let Some(user_row) = user_row else {
                let _ = record_security_event(
                    &state.store,
                    None,
                    Some(req.device.device_id),
                    "auth.activate_failed",
                    AuditSeverity::Warning,
                    AuditOutcome::Failure,
                    "user",
                    None,
                    serde_json::json!({ "employee_code": employee_code, "reason": "unknown_user" }),
                )
                .await;
                return Err(AppError::Unauthorized("Invalid activation request".to_string()));
            };

            let user_id: Uuid = user_row.get("id");
            let _full_name: String = user_row.get("full_name");
            let role = UserRole::from_db_str(&user_row.get::<String, _>("role"));

            let code_row = sqlx::query(
                "SELECT id, expires_at, used_at FROM activation_codes WHERE user_id = $1 AND code_hash = $2 FOR UPDATE",
            )
            .bind(user_id)
            .bind(&code_hash)
            .fetch_optional(&mut *tx)
            .await
            .map_err(|e| AppError::Internal(format!("activation lookup failed: {e}")))?;

            let Some(code_row) = code_row else {
                let _ = record_security_event(
                    &state.store,
                    Some(user_id),
                    Some(req.device.device_id),
                    "auth.activate_failed",
                    AuditSeverity::Warning,
                    AuditOutcome::Failure,
                    "user",
                    Some(user_id),
                    serde_json::json!({ "employee_code": employee_code, "reason": "invalid_code" }),
                )
                .await;
                return Err(AppError::Unauthorized(
                    "Invalid or expired activation code".to_string(),
                ));
            };

            let used_at: Option<DateTime<Utc>> = code_row.get("used_at");
            let expires_at: DateTime<Utc> = code_row.get("expires_at");
            if used_at.is_some() || expires_at < Utc::now() {
                let _ = record_security_event(
                    &state.store,
                    Some(user_id),
                    Some(req.device.device_id),
                    "auth.activate_failed",
                    AuditSeverity::Warning,
                    AuditOutcome::Failure,
                    "user",
                    Some(user_id),
                    serde_json::json!({
                        "employee_code": employee_code,
                        "reason": if used_at.is_some() { "code_used" } else { "code_expired" }
                    }),
                )
                .await;
                return Err(AppError::Unauthorized(
                    "Invalid or expired activation code".to_string(),
                ));
            }
            let code_id: Uuid = code_row.get("id");
            sqlx::query("UPDATE activation_codes SET used_at = NOW() WHERE id = $1")
                .bind(code_id)
                .execute(&mut *tx)
                .await
                .map_err(|e| AppError::Internal(format!("mark code used failed: {e}")))?;

            sqlx::query(
                "UPDATE users SET password_hash = $1, status = 'active', must_change_password = FALSE, updated_at = NOW() WHERE id = $2",
            )
            .bind(&new_password_hash)
            .bind(user_id)
            .execute(&mut *tx)
            .await
            .map_err(|e| AppError::Internal(format!("activate user failed: {e}")))?;

            let refresh_token = generate_refresh_token();
            let refresh_hash = sha256_hex(refresh_token.as_bytes());
            let family_id = Uuid::now_v7();
            sqlx::query(
                r#"
                INSERT INTO user_devices (device_id, user_id, machine_name, os_platform, app_version, refresh_token_hash, token_family_id, revoked_at, last_seen_at)
                VALUES ($1, $2, $3, $4, $5, $6, $7, NULL, NOW())
                ON CONFLICT (user_id, device_id)
                DO UPDATE SET refresh_token_hash = EXCLUDED.refresh_token_hash, token_family_id = EXCLUDED.token_family_id, revoked_at = NULL, last_seen_at = NOW()
                "#,
            )
            .bind(req.device.device_id)
            .bind(user_id)
            .bind(&req.device.machine_name)
            .bind(&req.device.os_platform)
            .bind(&req.device.app_version)
            .bind(&refresh_hash)
            .bind(family_id)
            .execute(&mut *tx)
            .await
            .map_err(|e| AppError::Internal(format!("register device failed: {e}")))?;

            tx.commit()
                .await
                .map_err(|e| AppError::Internal(format!("commit activation failed: {e}")))?;

            let access_token = state.security.tokens.issue_access_token(
                user_id,
                &employee_code,
                role,
                req.device.device_id,
            )?;

            enrich_auth_response(&state, access_token, refresh_token, user_id, false).await?
        }
    };

    state.infra.reset_auth_rate_limit(&rl_key).await;
    state
        .infra
        .clear_device_revoked(auth.user_id, req.device.device_id)
        .await;

    let _ = record_audit_event(
        &state.store,
        Some(auth.user_id),
        Some(req.device.device_id),
        "auth.activate",
        "user",
        Some(auth.user_id),
        serde_json::json!({ "employee_code": auth.employee_code }),
    )
    .await;

    Ok(Json(auth))
}

pub async fn refresh(
    State(state): State<AppState>,
    Json(req): Json<RefreshTokenRequest>,
) -> Result<Json<AuthResponse>, AppError> {
    if req.refresh_token.trim().is_empty() {
        return Err(AppError::BadRequest("Refresh token is required".to_string()));
    }

    match &state.store {
        DataStore::Memory(mem) => match mem.refresh(req.device_id, &req.refresh_token).await {
            Ok(rec) => {
                let access_token = state.security.tokens.issue_access_token(
                    rec.user_id,
                    &rec.employee_code,
                    rec.role,
                    req.device_id,
                )?;
                let resp = enrich_auth_response(
                    &state,
                    access_token,
                    rec.refresh_token,
                    rec.user_id,
                    rec.must_change_password,
                )
                .await?;
                Ok(Json(resp))
            }
            Err((uid, err)) => {
                if !uid.is_nil() {
                    let _ = record_security_event(
                        &state.store,
                        Some(uid),
                        Some(req.device_id),
                        "auth.refresh_reuse_detected",
                        AuditSeverity::Critical,
                        AuditOutcome::Denied,
                        "user_device",
                        Some(req.device_id),
                        serde_json::json!({}),
                    )
                    .await;
                    state
                        .infra
                        .mark_user_revoked(uid, state.security.tokens.ttl_seconds().max(60) as u64)
                        .await;
                    state
                        .hub
                        .force_logout_user(uid, "refresh_token_reuse_detected")
                        .await;
                } else {
                    let _ = record_security_event(
                        &state.store,
                        None,
                        Some(req.device_id),
                        "auth.refresh_failed",
                        AuditSeverity::Warning,
                        AuditOutcome::Failure,
                        "user_device",
                        Some(req.device_id),
                        serde_json::json!({ "reason": "unknown_device" }),
                    )
                    .await;
                }
                Err(err)
            }
        },
        DataStore::Postgres(pool) => {
            let presented_hash = sha256_hex(req.refresh_token.trim().as_bytes());
            let mut tx = pool
                .begin()
                .await
                .map_err(|e| AppError::Internal(format!("begin refresh tx failed: {e}")))?;
            let row = sqlx::query(
                r#"
                SELECT d.user_id, d.refresh_token_hash, d.token_family_id, d.revoked_at,
                       u.employee_code, u.full_name, u.role, u.status, u.must_change_password
                FROM user_devices d
                INNER JOIN users u ON u.id = d.user_id
                WHERE d.device_id = $1
                ORDER BY (d.refresh_token_hash = $2) DESC, (d.revoked_at IS NULL) DESC, d.last_seen_at DESC
                LIMIT 1
                FOR UPDATE OF d
                "#,
            )
            .bind(req.device_id)
            .bind(&presented_hash)
            .fetch_optional(&mut *tx)
            .await
            .map_err(|e| AppError::Internal(format!("refresh lookup failed: {e}")))?;

            let Some(row) = row else {
                let _ = record_security_event(
                    &state.store,
                    None,
                    Some(req.device_id),
                    "auth.refresh_failed",
                    AuditSeverity::Warning,
                    AuditOutcome::Failure,
                    "user_device",
                    Some(req.device_id),
                    serde_json::json!({ "reason": "unknown_session" }),
                )
                .await;
                return Err(AppError::Unauthorized("Invalid refresh session".to_string()));
            };

            let revoked_at: Option<DateTime<Utc>> = row.get("revoked_at");
            let stored_hash: String = row.get("refresh_token_hash");
            let user_id: Uuid = row.get("user_id");
            let family_id: Uuid = row.get("token_family_id");

            if revoked_at.is_some() || stored_hash != presented_hash {
                let _ = sqlx::query(
                    "UPDATE user_devices SET revoked_at = NOW() WHERE user_id = $1 AND token_family_id = $2",
                )
                .bind(user_id)
                .bind(family_id)
                .execute(&mut *tx)
                .await;
                let _ = tx.commit().await;
                let _ = record_security_event(
                    &state.store,
                    Some(user_id),
                    Some(req.device_id),
                    "auth.refresh_reuse_detected",
                    AuditSeverity::Critical,
                    AuditOutcome::Denied,
                    "user_device",
                    Some(req.device_id),
                    serde_json::json!({ "family_id": family_id }),
                )
                .await;
                state
                    .infra
                    .mark_user_revoked(user_id, state.security.tokens.ttl_seconds().max(60) as u64)
                    .await;
                state
                    .hub
                    .force_logout_user(user_id, "refresh_token_reuse_detected")
                    .await;
                return Err(AppError::Unauthorized("Session revoked".to_string()));
            }

            let status: String = row.get("status");
            if status != "active" {
                return Err(AppError::Forbidden("Account is not active".to_string()));
            }

            let new_refresh = generate_refresh_token();
            let new_hash = sha256_hex(new_refresh.as_bytes());
            sqlx::query(
                "UPDATE user_devices SET refresh_token_hash = $1, last_seen_at = NOW() WHERE user_id = $2 AND device_id = $3",
            )
            .bind(&new_hash)
            .bind(user_id)
            .bind(req.device_id)
            .execute(&mut *tx)
            .await
            .map_err(|e| AppError::Internal(format!("rotate refresh failed: {e}")))?;
            tx.commit()
                .await
                .map_err(|e| AppError::Internal(format!("commit refresh failed: {e}")))?;

            let employee_code: String = row.get("employee_code");
            let _full_name: String = row.get("full_name");
            let role = UserRole::from_db_str(&row.get::<String, _>("role"));
            let must_change_password: bool = row.get("must_change_password");

            let access_token = state.security.tokens.issue_access_token(
                user_id,
                &employee_code,
                role,
                req.device_id,
            )?;

            let resp = enrich_auth_response(
                &state,
                access_token,
                new_refresh,
                user_id,
                must_change_password,
            )
            .await?;
            Ok(Json(resp))
        }
    }
}

pub async fn logout(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
) -> Result<Json<LogoutResponse>, AppError> {
    match &state.store {
        DataStore::Memory(mem) => mem.logout(claims.sub, claims.dev).await,
        DataStore::Postgres(pool) => {
            sqlx::query(
                "UPDATE user_devices SET revoked_at = NOW() WHERE user_id = $1 AND device_id = $2",
            )
            .bind(claims.sub)
            .bind(claims.dev)
            .execute(pool)
            .await
            .map_err(|e| AppError::Internal(format!("logout revoke failed: {e}")))?;
        }
    }

    state
        .infra
        .mark_device_revoked(
            claims.sub,
            claims.dev,
            state.security.tokens.ttl_seconds().max(60) as u64,
        )
        .await;

    let _ = record_audit_event(
        &state.store,
        Some(claims.sub),
        Some(claims.dev),
        "auth.logout",
        "user_device",
        Some(claims.dev),
        serde_json::json!({}),
    )
    .await;

    Ok(Json(LogoutResponse { revoked: true }))
}
