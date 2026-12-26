use crate::error::AppError;
use crate::infra::ClamScanOutcome;
use crate::modules::access::{
    can_see_user, compute_visible_department_ids, get_user_department_id, load_all_departments,
    notify_users_about_avatar, notify_visible_users_about_presence, require_permission,
    resolve_user_access, shares_conversation,
};
use crate::modules::audit::{record_audit_event, record_audit_event_ex, record_security_event};
use shared_protocol::auth::{AuditCategory, AuditOutcome, AuditSeverity};
use crate::security::{
    RequireAuth, hash_password_async, sha256_hex, validate_uploaded_file, verify_password_async,
};
use crate::state::AppState;
use crate::store::DataStore;
use axum::{
    Json,
    extract::{Path, State},
};
use base64::{Engine as _, engine::general_purpose::STANDARD};
use serde::Serialize;
use shared_protocol::auth::{MeProfileDto, Permission};
use shared_protocol::crypto::normalize_vietnamese;
use shared_protocol::org::{
    AvatarMetadataDto, AvatarPayloadDto, ChangeMyPasswordRequest, PresenceStatus,
    UpdateMyProfileRequest, UpdatePresenceRequest, UploadAvatarRequest,
};
use sqlx::Row;
use uuid::Uuid;

pub const MAX_AVATAR_BYTES: usize = 2 * 1024 * 1024; // 2 MiB
const ALLOWED_AVATAR_MIMES: &[&str] = &["image/png", "image/jpeg", "image/webp"];

#[derive(Serialize)]
pub struct PresenceResponse {
    pub user_id: Uuid,
    pub presence: PresenceStatus,
}

#[derive(Serialize)]
pub struct DeleteAvatarResponse {
    pub user_id: Uuid,
    pub avatar_version: i64,
}

fn extension_for_mime(mime_type: &str) -> &'static str {
    match mime_type {
        "image/jpeg" => "jpg",
        "image/webp" => "webp",
        _ => "png",
    }
}

pub async fn update_my_presence(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Json(req): Json<UpdatePresenceRequest>,
) -> Result<Json<PresenceResponse>, AppError> {
    match &state.store {
        DataStore::Memory(mem) => mem.set_presence_preference(claims.sub, req.presence).await?,
        DataStore::Postgres(pool) => {
            sqlx::query(
                "UPDATE users SET presence_preference = $1, updated_at = NOW() WHERE id = $2",
            )
            .bind(req.presence.as_str())
            .bind(claims.sub)
            .execute(pool)
            .await
            .map_err(|e| AppError::Internal(format!("update presence failed: {e}")))?;
        }
    }

    let effective = state
        .hub
        .set_preferred_presence(claims.sub, req.presence)
        .await;
    notify_visible_users_about_presence(&state, claims.sub, effective).await;

    Ok(Json(PresenceResponse {
        user_id: claims.sub,
        presence: effective,
    }))
}

#[derive(Serialize)]
pub struct PasswordUpdatedResponse {
    pub updated: bool,
}

pub async fn update_my_profile(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Json(req): Json<UpdateMyProfileRequest>,
) -> Result<Json<MeProfileDto>, AppError> {
    let full_name = req.full_name.trim();
    let title = req.title.trim();
    if full_name.is_empty() || full_name.chars().count() > 120 {
        return Err(AppError::BadRequest(
            "full_name must be between 1 and 120 characters".to_string(),
        ));
    }
    if title.chars().count() > 120 {
        return Err(AppError::BadRequest(
            "title must be at most 120 characters".to_string(),
        ));
    }

    match &state.store {
        DataStore::Memory(mem) => mem.update_my_profile(claims.sub, full_name, title).await?,
        DataStore::Postgres(pool) => {
            let normalized = normalize_vietnamese(full_name);
            sqlx::query(
                "UPDATE users SET full_name = $1, full_name_normalized = $2, title = $3, updated_at = NOW() WHERE id = $4",
            )
            .bind(full_name)
            .bind(&normalized)
            .bind(title)
            .bind(claims.sub)
            .execute(pool)
            .await
            .map_err(|e| AppError::Internal(format!("update profile failed: {e}")))?;
        }
    }

    let _ = record_audit_event(
        &state.store,
        Some(claims.sub),
        Some(claims.dev),
        "user.update_profile",
        "user",
        Some(claims.sub),
        serde_json::json!({ "full_name": full_name, "title": title }),
    )
    .await;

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
        presence: if presence == PresenceStatus::Offline {
            access.presence_preference
        } else {
            presence
        },
    }))
}

pub async fn change_my_password(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Json(req): Json<ChangeMyPasswordRequest>,
) -> Result<Json<PasswordUpdatedResponse>, AppError> {
    if req.new_password.len() < 8 {
        return Err(AppError::BadRequest(
            "New password must be at least 8 characters".to_string(),
        ));
    }
    let new_hash = hash_password_async(req.new_password.clone()).await?;

    match &state.store {
        DataStore::Memory(mem) => {
            if let Err(err) = mem
                .change_my_password(claims.sub, &req.current_password, new_hash)
                .await
            {
                let _ = record_security_event(
                    &state.store,
                    Some(claims.sub),
                    Some(claims.dev),
                    "user.change_password_failed",
                    AuditSeverity::Warning,
                    AuditOutcome::Failure,
                    "user",
                    Some(claims.sub),
                    serde_json::json!({ "reason": err.to_string() }),
                )
                .await;
                return Err(err);
            }
        }
        DataStore::Postgres(pool) => {
            let stored_hash: Option<String> =
                sqlx::query_scalar("SELECT password_hash FROM users WHERE id = $1")
                    .bind(claims.sub)
                    .fetch_optional(pool)
                    .await
                    .map_err(|e| AppError::Internal(format!("lookup password hash failed: {e}")))?
                    .flatten();
            let Some(stored_hash) = stored_hash else {
                return Err(AppError::Unauthorized(
                    "Password not set for account".to_string(),
                ));
            };
            if !verify_password_async(req.current_password.clone(), stored_hash).await? {
                let _ = record_security_event(
                    &state.store,
                    Some(claims.sub),
                    Some(claims.dev),
                    "user.change_password_failed",
                    AuditSeverity::Warning,
                    AuditOutcome::Failure,
                    "user",
                    Some(claims.sub),
                    serde_json::json!({ "reason": "wrong_current_password" }),
                )
                .await;
                return Err(AppError::Unauthorized(
                    "Current password is incorrect".to_string(),
                ));
            }
            sqlx::query(
                "UPDATE users SET password_hash = $1, must_change_password = FALSE, updated_at = NOW() WHERE id = $2",
            )
            .bind(&new_hash)
            .bind(claims.sub)
            .execute(pool)
            .await
            .map_err(|e| AppError::Internal(format!("update password failed: {e}")))?;
        }
    }

    let _ = record_audit_event(
        &state.store,
        Some(claims.sub),
        Some(claims.dev),
        "user.change_password",
        "user",
        Some(claims.sub),
        serde_json::json!({}),
    )
    .await;

    Ok(Json(PasswordUpdatedResponse { updated: true }))
}

async fn save_avatar_inner(
    state: &AppState,
    actor_user_id: Uuid,
    target_user_id: Uuid,
    req: &UploadAvatarRequest,
) -> Result<AvatarMetadataDto, AppError> {
    let bytes = STANDARD
        .decode(req.content_base64.trim())
        .map_err(|_| AppError::BadRequest("Invalid base64 image payload".to_string()))?;

    if bytes.is_empty() || bytes.len() > MAX_AVATAR_BYTES {
        return Err(AppError::PayloadTooLarge(
            "Avatar image must be between 1 byte and 2 MiB".to_string(),
        ));
    }

    let mime_type = validate_uploaded_file(&req.filename, &bytes)?;
    if !ALLOWED_AVATAR_MIMES.contains(&mime_type) {
        return Err(AppError::BadRequest(
            "Avatar must be a valid PNG, JPG, or WebP image".to_string(),
        ));
    }

    if let ClamScanOutcome::Infected(sig) = state.infra.scan_upload(&bytes).await? {
        let _ = record_audit_event_ex(
            &state.store,
            Some(actor_user_id),
            None,
            "media.malware_blocked",
            AuditCategory::Security,
            AuditSeverity::Critical,
            AuditOutcome::Denied,
            "user_avatar",
            Some(target_user_id),
            serde_json::json!({ "signature": sig, "filename": req.filename }),
        )
        .await;
        return Err(AppError::BadRequest(format!(
            "Uploaded avatar was rejected by antivirus scanner ({sig})"
        )));
    }

    let sha = sha256_hex(&bytes);
    let size_bytes = bytes.len() as u32;
    let ext = extension_for_mime(mime_type);

    let (avatar_version, old_object_key) = if let Some(minio) = &state.infra.minio {
        match &state.store {
            DataStore::Memory(mem) => {
                let (next_ver, old_key) = mem.peek_next_avatar_version(target_user_id).await?;
                let object_key = format!("avatars/{target_user_id}/v{next_ver}.{ext}");
                minio.put_object(&object_key, mime_type, &bytes).await?;
                mem.set_user_avatar_object(target_user_id, next_ver, mime_type, object_key)
                    .await?;
                (next_ver, old_key)
            }
            DataStore::Postgres(pool) => {
                let row = sqlx::query(
                    "SELECT avatar_version, avatar_object_key FROM users WHERE id = $1",
                )
                .bind(target_user_id)
                .fetch_optional(pool)
                .await
                .map_err(|e| AppError::Internal(format!("lookup avatar version failed: {e}")))?
                .ok_or_else(|| AppError::NotFound("User not found".to_string()))?;
                let current_ver: i64 = row.get("avatar_version");
                let old_key: Option<String> = row.get("avatar_object_key");
                let next_ver = current_ver + 1;
                let object_key = format!("avatars/{target_user_id}/v{next_ver}.{ext}");

                minio.put_object(&object_key, mime_type, &bytes).await?;

                sqlx::query(
                    r#"
                    UPDATE users
                    SET avatar_version = $1,
                        avatar_object_key = $2,
                        avatar_mime_type = $3,
                        updated_at = NOW()
                    WHERE id = $4
                    "#,
                )
                .bind(next_ver)
                .bind(&object_key)
                .bind(mime_type)
                .bind(target_user_id)
                .execute(pool)
                .await
                .map_err(|e| AppError::Internal(format!("update avatar object key failed: {e}")))?;

                let _ = sqlx::query("DELETE FROM user_avatars WHERE user_id = $1")
                    .bind(target_user_id)
                    .execute(pool)
                    .await;

                (next_ver, old_key)
            }
        }
    } else {
        let ver = match &state.store {
            DataStore::Memory(mem) => {
                mem.set_user_avatar(target_user_id, mime_type, bytes, sha)
                    .await?
            }
            DataStore::Postgres(pool) => {
                let mut tx = pool
                    .begin()
                    .await
                    .map_err(|e| AppError::Internal(format!("begin avatar tx failed: {e}")))?;

                let version: Option<i64> = sqlx::query_scalar(
                    "UPDATE users SET avatar_version = avatar_version + 1, avatar_object_key = NULL, avatar_mime_type = $2, updated_at = NOW() WHERE id = $1 RETURNING avatar_version",
                )
                .bind(target_user_id)
                .bind(mime_type)
                .fetch_optional(&mut *tx)
                .await
                .map_err(|e| AppError::Internal(format!("bump avatar_version failed: {e}")))?;

                let avatar_version =
                    version.ok_or_else(|| AppError::NotFound("User not found".to_string()))?;

                sqlx::query(
                    r#"
                    INSERT INTO user_avatars (user_id, mime_type, data, size_bytes, sha256, updated_at)
                    VALUES ($1, $2, $3, $4, $5, NOW())
                    ON CONFLICT (user_id) DO UPDATE SET
                        mime_type = EXCLUDED.mime_type,
                        data = EXCLUDED.data,
                        size_bytes = EXCLUDED.size_bytes,
                        sha256 = EXCLUDED.sha256,
                        updated_at = NOW()
                    "#,
                )
                .bind(target_user_id)
                .bind(mime_type)
                .bind(&bytes)
                .bind(size_bytes as i32)
                .bind(&sha)
                .execute(&mut *tx)
                .await
                .map_err(|e| AppError::Internal(format!("save avatar failed: {e}")))?;

                tx.commit()
                    .await
                    .map_err(|e| AppError::Internal(format!("commit avatar tx failed: {e}")))?;

                avatar_version
            }
        };
        (ver, None)
    };

    if let (Some(minio), Some(prev_key)) = (&state.infra.minio, old_object_key) {
        let _ = minio.delete_object(&prev_key).await;
    }

    notify_users_about_avatar(state, target_user_id, avatar_version).await;

    let _ = record_audit_event(
        &state.store,
        Some(actor_user_id),
        None,
        "user.update_avatar",
        "user",
        Some(target_user_id),
        serde_json::json!({
            "mime_type": mime_type,
            "size_bytes": size_bytes,
            "avatar_version": avatar_version,
            "storage": if state.infra.minio.is_some() { "minio" } else { "database" }
        }),
    )
    .await;

    Ok(AvatarMetadataDto {
        user_id: target_user_id,
        avatar_version,
        mime_type: mime_type.to_string(),
        size_bytes,
    })
}

async fn delete_avatar_inner(
    state: &AppState,
    actor_user_id: Uuid,
    target_user_id: Uuid,
) -> Result<DeleteAvatarResponse, AppError> {
    let old_object_key: Option<String> = match &state.store {
        DataStore::Memory(mem) => mem.delete_user_avatar(target_user_id).await?,
        DataStore::Postgres(pool) => {
            let mut tx = pool
                .begin()
                .await
                .map_err(|e| AppError::Internal(format!("begin delete avatar tx failed: {e}")))?;
            let old_key: Option<Option<String>> = sqlx::query_scalar(
                "SELECT avatar_object_key FROM users WHERE id = $1",
            )
            .bind(target_user_id)
            .fetch_optional(&mut *tx)
            .await
            .map_err(|e| AppError::Internal(format!("lookup old avatar key failed: {e}")))?;
            let Some(old_key) = old_key else {
                return Err(AppError::NotFound("User not found".to_string()));
            };

            sqlx::query(
                "UPDATE users SET avatar_version = 0, avatar_object_key = NULL, avatar_mime_type = NULL, updated_at = NOW() WHERE id = $1",
            )
            .bind(target_user_id)
            .execute(&mut *tx)
            .await
            .map_err(|e| AppError::Internal(format!("reset avatar_version failed: {e}")))?;
            sqlx::query("DELETE FROM user_avatars WHERE user_id = $1")
                .bind(target_user_id)
                .execute(&mut *tx)
                .await
                .map_err(|e| AppError::Internal(format!("delete avatar row failed: {e}")))?;
            tx.commit()
                .await
                .map_err(|e| AppError::Internal(format!("commit delete avatar failed: {e}")))?;
            old_key
        }
    };

    if let (Some(minio), Some(prev_key)) = (&state.infra.minio, old_object_key) {
        let _ = minio.delete_object(&prev_key).await;
    }

    notify_users_about_avatar(state, target_user_id, 0).await;

    let _ = record_audit_event(
        &state.store,
        Some(actor_user_id),
        None,
        "user.delete_avatar",
        "user",
        Some(target_user_id),
        serde_json::json!({}),
    )
    .await;

    Ok(DeleteAvatarResponse {
        user_id: target_user_id,
        avatar_version: 0,
    })
}

pub async fn upload_my_avatar(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Json(req): Json<UploadAvatarRequest>,
) -> Result<Json<AvatarMetadataDto>, AppError> {
    Ok(Json(
        save_avatar_inner(&state, claims.sub, claims.sub, &req).await?,
    ))
}

pub async fn delete_my_avatar(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
) -> Result<Json<DeleteAvatarResponse>, AppError> {
    Ok(Json(
        delete_avatar_inner(&state, claims.sub, claims.sub).await?,
    ))
}

pub async fn admin_upload_user_avatar(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Path(target_user_id): Path<Uuid>,
    Json(req): Json<UploadAvatarRequest>,
) -> Result<Json<AvatarMetadataDto>, AppError> {
    require_permission(&state, claims.sub, Permission::ManageUsers).await?;
    Ok(Json(
        save_avatar_inner(&state, claims.sub, target_user_id, &req).await?,
    ))
}

pub async fn admin_delete_user_avatar(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Path(target_user_id): Path<Uuid>,
) -> Result<Json<DeleteAvatarResponse>, AppError> {
    require_permission(&state, claims.sub, Permission::ManageUsers).await?;
    Ok(Json(
        delete_avatar_inner(&state, claims.sub, target_user_id).await?,
    ))
}

pub async fn get_user_avatar(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Path(target_user_id): Path<Uuid>,
) -> Result<Json<AvatarPayloadDto>, AppError> {
    if claims.sub != target_user_id {
        let viewer = resolve_user_access(&state, claims.sub).await?;
        let mut allowed = viewer.has_permission(Permission::ManageUsers);
        if !allowed
            && let Some(target_dept_id) = get_user_department_id(&state, target_user_id).await
        {
            let all_departments = load_all_departments(&state).await?;
            let visible_depts = compute_visible_department_ids(&viewer, &all_departments);
            allowed = can_see_user(&viewer, target_user_id, target_dept_id, &visible_depts);
        }
        if !allowed {
            allowed = shares_conversation(&state, claims.sub, target_user_id).await;
        }
        if !allowed {
            return Err(AppError::Forbidden(
                "Not allowed to view this user's avatar".to_string(),
            ));
        }
    }

    match &state.store {
        DataStore::Memory(mem) => {
            if let Some((version, mime_type, object_key)) =
                mem.get_user_avatar_object(target_user_id).await
                && let Some(minio) = &state.infra.minio
                && let Some((obj_mime, bytes)) = minio.get_object(&object_key).await?
            {
                return Ok(Json(AvatarPayloadDto {
                    user_id: target_user_id,
                    avatar_version: version,
                    mime_type: if mime_type.is_empty() {
                        obj_mime
                    } else {
                        mime_type
                    },
                    content_base64: STANDARD.encode(bytes),
                }));
            }
            let (version, mime_type, bytes) = mem
                .get_user_avatar(target_user_id)
                .await
                .ok_or_else(|| AppError::NotFound("Avatar not found".to_string()))?;
            Ok(Json(AvatarPayloadDto {
                user_id: target_user_id,
                avatar_version: version,
                mime_type,
                content_base64: STANDARD.encode(bytes),
            }))
        }
        DataStore::Postgres(pool) => {
            let meta = sqlx::query(
                "SELECT avatar_version, avatar_object_key, avatar_mime_type FROM users WHERE id = $1",
            )
            .bind(target_user_id)
            .fetch_optional(pool)
            .await
            .map_err(|e| AppError::Internal(format!("get avatar meta failed: {e}")))?
            .ok_or_else(|| AppError::NotFound("Avatar not found".to_string()))?;

            let avatar_version: i64 = meta.get("avatar_version");
            let object_key: Option<String> = meta.get("avatar_object_key");
            let stored_mime: Option<String> = meta.get("avatar_mime_type");

            if let (Some(key), Some(minio)) = (object_key, &state.infra.minio)
                && let Some((obj_mime, bytes)) = minio.get_object(&key).await?
            {
                return Ok(Json(AvatarPayloadDto {
                    user_id: target_user_id,
                    avatar_version,
                    mime_type: stored_mime.unwrap_or(obj_mime),
                    content_base64: STANDARD.encode(bytes),
                }));
            }

            let row = sqlx::query(
                r#"
                SELECT u.avatar_version, a.mime_type, a.data
                FROM users u
                INNER JOIN user_avatars a ON a.user_id = u.id
                WHERE u.id = $1
                "#,
            )
            .bind(target_user_id)
            .fetch_optional(pool)
            .await
            .map_err(|e| AppError::Internal(format!("get avatar failed: {e}")))?
            .ok_or_else(|| AppError::NotFound("Avatar not found".to_string()))?;

            let data: Vec<u8> = row.get("data");
            Ok(Json(AvatarPayloadDto {
                user_id: target_user_id,
                avatar_version: row.get("avatar_version"),
                mime_type: row.get("mime_type"),
                content_base64: STANDARD.encode(data),
            }))
        }
    }
}

/// Streams a user's avatar as raw image bytes with ETag (`"v<ver>"`) and 304 support.
pub async fn get_user_avatar_raw(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    headers: axum::http::HeaderMap,
    Path(target_user_id): Path<Uuid>,
) -> Result<axum::response::Response, AppError> {
    use axum::body::Body;
    use axum::http::{HeaderValue, StatusCode, header};
    use axum::response::Response;

    if claims.sub != target_user_id {
        let viewer = resolve_user_access(&state, claims.sub).await?;
        let mut allowed = viewer.has_permission(Permission::ManageUsers);
        if !allowed
            && let Some(target_dept_id) = get_user_department_id(&state, target_user_id).await
        {
            let all_departments = load_all_departments(&state).await?;
            let visible_depts = compute_visible_department_ids(&viewer, &all_departments);
            allowed = can_see_user(&viewer, target_user_id, target_dept_id, &visible_depts);
        }
        if !allowed {
            allowed = shares_conversation(&state, claims.sub, target_user_id).await;
        }
        if !allowed {
            return Err(AppError::Forbidden(
                "Not allowed to view this user's avatar".to_string(),
            ));
        }
    }

    let (avatar_version, mime_type, object_key, mem_bytes) = match &state.store {
        DataStore::Memory(mem) => {
            if let Some((ver, mime, key)) = mem.get_user_avatar_object(target_user_id).await {
                (ver, mime, Some(key), None)
            } else if let Some((ver, mime, bytes)) = mem.get_user_avatar(target_user_id).await {
                (ver, mime, None, Some(bytes))
            } else {
                return Err(AppError::NotFound("Avatar not found".to_string()));
            }
        }
        DataStore::Postgres(pool) => {
            let meta = sqlx::query(
                "SELECT avatar_version, avatar_object_key, avatar_mime_type FROM users WHERE id = $1",
            )
            .bind(target_user_id)
            .fetch_optional(pool)
            .await
            .map_err(|e| AppError::Internal(format!("get avatar meta failed: {e}")))?
            .ok_or_else(|| AppError::NotFound("Avatar not found".to_string()))?;
            let ver: i64 = meta.get("avatar_version");
            let key: Option<String> = meta.get("avatar_object_key");
            let mime: Option<String> = meta.get("avatar_mime_type");
            if let Some(k) = key {
                (ver, mime.unwrap_or_else(|| "image/png".to_string()), Some(k), None)
            } else {
                let row = sqlx::query(
                    "SELECT mime_type, data FROM user_avatars WHERE user_id = $1",
                )
                .bind(target_user_id)
                .fetch_optional(pool)
                .await
                .map_err(|e| AppError::Internal(format!("get avatar failed: {e}")))?
                .ok_or_else(|| AppError::NotFound("Avatar not found".to_string()))?;
                (ver, row.get::<String, _>("mime_type"), None, Some(row.get::<Vec<u8>, _>("data")))
            }
        }
    };

    let etag = format!("\"v{avatar_version}\"");
    if headers
        .get(header::IF_NONE_MATCH)
        .and_then(|v| v.to_str().ok())
        .is_some_and(|v| v.trim() == etag)
    {
        return Response::builder()
            .status(StatusCode::NOT_MODIFIED)
            .header(header::ETAG, HeaderValue::from_str(&etag).unwrap())
            .header(
                header::CACHE_CONTROL,
                HeaderValue::from_static("private, max-age=3600"),
            )
            .body(Body::empty())
            .map_err(|e| AppError::Internal(format!("build 304 response failed: {e}")));
    }

    let mut builder = Response::builder()
        .status(StatusCode::OK)
        .header(
            header::CONTENT_TYPE,
            HeaderValue::from_str(&mime_type)
                .unwrap_or_else(|_| HeaderValue::from_static("image/png")),
        )
        .header(
            header::ETAG,
            HeaderValue::from_str(&etag).unwrap_or_else(|_| HeaderValue::from_static("\"v0\"")),
        )
        .header(
            header::CACHE_CONTROL,
            HeaderValue::from_static("private, max-age=3600"),
        );

    if let (Some(key), Some(minio)) = (object_key, &state.infra.minio)
        && let Some((_m, len, resp)) = minio.get_object_stream(&key).await?
    {
        if let Some(cl) = len {
            builder = builder.header(header::CONTENT_LENGTH, cl.to_string());
        }
        return builder
            .body(crate::infra::minio::response_to_stream_body(resp))
            .map_err(|e| AppError::Internal(format!("build avatar stream failed: {e}")));
    }

    let bytes = mem_bytes.ok_or_else(|| AppError::NotFound("Avatar not found".to_string()))?;
    builder = builder.header(header::CONTENT_LENGTH, bytes.len().to_string());
    builder
        .body(Body::from(bytes))
        .map_err(|e| AppError::Internal(format!("build avatar response failed: {e}")))
}
