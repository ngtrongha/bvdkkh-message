use crate::error::AppError;
use crate::infra::ClamScanOutcome;
use crate::modules::access::resolve_user_access;
use crate::modules::audit::{record_audit_event_ex, record_security_event};
use shared_protocol::auth::{AuditCategory, AuditOutcome, AuditSeverity};
use crate::security::{RequireAuth, sha256_hex, validate_uploaded_file};
use crate::state::AppState;
use crate::store::DataStore;
use axum::{
    Json,
    extract::{Path, State},
};
use base64::{Engine as _, engine::general_purpose::STANDARD};
use serde::{Deserialize, Serialize};
use shared_protocol::auth::Permission;
use sqlx::Row;
use uuid::Uuid;

#[derive(Deserialize)]
pub struct MediaInitRequest {
    pub filename: String,
    pub size_bytes: u64,
    pub sha256: String,
    pub header_base64: String,
}

#[derive(Serialize)]
pub struct MediaInitResponse {
    pub attachment_id: Uuid,
    pub detected_mime: String,
    pub scan_status: String,
    pub chunk_size_bytes: u64,
    pub deduplicated: bool,
    pub object_key: String,
}

#[derive(Deserialize)]
pub struct MediaUploadRequest {
    pub content_base64: String,
}

#[derive(Serialize)]
pub struct MediaUploadResponse {
    pub attachment_id: Uuid,
    pub scan_status: String,
    pub storage: &'static str,
    pub object_key: String,
    pub size_bytes: u64,
    pub sha256: String,
}

#[derive(Serialize)]
pub struct MediaDownloadResponse {
    pub attachment_id: Uuid,
    pub original_filename: String,
    pub mime_type: String,
    pub size_bytes: u64,
    pub sha256: String,
    pub scan_status: String,
    pub content_base64: String,
}

const MAX_UPLOAD_BYTES: u64 = 500 * 1024 * 1024; // 500 MiB for medical files/DICOM
const DEFAULT_CHUNK_BYTES: u64 = 5 * 1024 * 1024; // 5 MiB chunks

fn sanitize_filename(name: &str) -> String {
    let cleaned: String = name
        .chars()
        .map(|c| {
            if c.is_ascii_alphanumeric() || matches!(c, '.' | '-' | '_') {
                c
            } else {
                '_'
            }
        })
        .collect();
    if cleaned.is_empty() {
        "file.bin".to_string()
    } else {
        cleaned
    }
}

pub async fn init_media_upload(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Json(req): Json<MediaInitRequest>,
) -> Result<Json<MediaInitResponse>, AppError> {
    if req.size_bytes == 0 || req.size_bytes > MAX_UPLOAD_BYTES {
        return Err(AppError::PayloadTooLarge(
            "File size must be between 1 byte and 500 MiB".to_string(),
        ));
    }
    let sha = req.sha256.trim().to_ascii_lowercase();
    if sha.len() != 64 || !sha.bytes().all(|b| b.is_ascii_hexdigit()) {
        return Err(AppError::BadRequest("Invalid SHA-256 hex digest".to_string()));
    }

    let header_bytes = STANDARD
        .decode(req.header_base64.trim())
        .map_err(|_| AppError::BadRequest("Invalid base64 file header".to_string()))?;

    let detected_mime = match validate_uploaded_file(&req.filename, &header_bytes) {
        Ok(m) => m,
        Err(err) => {
            let _ = record_security_event(
                &state.store,
                Some(claims.sub),
                Some(claims.dev),
                "media.upload_blocked",
                AuditSeverity::Warning,
                AuditOutcome::Denied,
                "attachment",
                None,
                serde_json::json!({
                    "filename": req.filename,
                    "reason": err.to_string(),
                }),
            )
            .await;
            return Err(err);
        }
    };
    let attachment_id = Uuid::now_v7();
    let safe_name = sanitize_filename(&req.filename);
    let default_object_key = format!("attachments/{attachment_id}/{safe_name}");

    let (deduplicated, object_key, scan_status) = match &state.store {
        DataStore::Memory(mem) => {
            mem.init_attachment(
                attachment_id,
                claims.sub,
                req.filename.trim(),
                detected_mime,
                req.size_bytes,
                &sha,
                &default_object_key,
            )
            .await
        }
        DataStore::Postgres(pool) => {
            // Security: never reuse an existing object_key during init; dedup happens
            // only in upload_media_content after full file bytes verify possession.
            let obj_key = default_object_key.clone();
            let status = "pending".to_string();

            sqlx::query(
                r#"
                INSERT INTO attachments (id, uploader_id, original_filename, mime_type, size_bytes, sha256, object_key, scan_status)
                VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
                "#,
            )
            .bind(attachment_id)
            .bind(claims.sub)
            .bind(req.filename.trim())
            .bind(detected_mime)
            .bind(req.size_bytes as i64)
            .bind(&sha)
            .bind(&obj_key)
            .bind(&status)
            .execute(pool)
            .await
            .map_err(|e| AppError::Internal(format!("insert attachment failed: {e}")))?;

            (false, obj_key, status)
        }
    };

    Ok(Json(MediaInitResponse {
        attachment_id,
        detected_mime: detected_mime.to_string(),
        scan_status,
        chunk_size_bytes: DEFAULT_CHUNK_BYTES,
        deduplicated,
        object_key,
    }))
}

async fn finalize_media_upload(
    state: &AppState,
    claims: &crate::security::AccessTokenClaims,
    attachment_id: Uuid,
    bytes: Vec<u8>,
) -> Result<MediaUploadResponse, AppError> {
    let (uploader_id, original_filename, size_bytes, expected_sha, object_key) = match &state.store
    {
        DataStore::Memory(mem) => mem
            .get_attachment_meta(attachment_id)
            .await
            .ok_or_else(|| AppError::NotFound("Attachment not found".to_string()))?,
        DataStore::Postgres(pool) => {
            let row = sqlx::query(
                "SELECT uploader_id, original_filename, size_bytes, sha256, object_key FROM attachments WHERE id = $1",
            )
            .bind(attachment_id)
            .fetch_optional(pool)
            .await
            .map_err(|e| AppError::Internal(format!("lookup attachment failed: {e}")))?
            .ok_or_else(|| AppError::NotFound("Attachment not found".to_string()))?;
            (
                row.get::<Uuid, _>("uploader_id"),
                row.get::<String, _>("original_filename"),
                row.get::<i64, _>("size_bytes").max(0) as u64,
                row.get::<String, _>("sha256"),
                row.get::<String, _>("object_key"),
            )
        }
    };

    if uploader_id != claims.sub {
        return Err(AppError::Forbidden(
            "Only the uploader can write this attachment".to_string(),
        ));
    }
    if bytes.len() as u64 != size_bytes {
        return Err(AppError::BadRequest(
            "Uploaded size does not match initialized size_bytes".to_string(),
        ));
    }
    let actual_sha = sha256_hex(&bytes);
    if !actual_sha.eq_ignore_ascii_case(expected_sha.trim()) {
        return Err(AppError::BadRequest(
            "Uploaded SHA-256 digest does not match initialized sha256".to_string(),
        ));
    }
    let mime_type = match validate_uploaded_file(&original_filename, &bytes) {
        Ok(m) => m,
        Err(err) => {
            let _ = record_security_event(
                &state.store,
                Some(claims.sub),
                Some(claims.dev),
                "media.upload_blocked",
                AuditSeverity::Warning,
                AuditOutcome::Denied,
                "attachment",
                Some(attachment_id),
                serde_json::json!({
                    "filename": original_filename,
                    "reason": err.to_string(),
                }),
            )
            .await;
            return Err(err);
        }
    };

    // Caller has now proven possession of the full verified file bytes (size, SHA-256, magic bytes).
    // Only now may we safely deduplicate against an already-scanned object key.
    let existing_verified: Option<(String, String)> = match &state.store {
        DataStore::Memory(mem) => {
            mem.find_verified_attachment_by_sha256(attachment_id, &actual_sha)
                .await
        }
        DataStore::Postgres(pool) => sqlx::query(
            r#"
            SELECT object_key, scan_status
            FROM attachments
            WHERE id <> $1 AND sha256 = $2 AND scan_status IN ('clean', 'skipped')
            ORDER BY created_at DESC
            LIMIT 1
            "#,
        )
        .bind(attachment_id)
        .bind(&actual_sha)
        .fetch_optional(pool)
        .await
        .ok()
        .flatten()
        .map(|r| {
            (
                r.get::<String, _>("object_key"),
                r.get::<String, _>("scan_status"),
            )
        }),
    };

    if let Some((dedup_key, dedup_status)) = existing_verified {
        match &state.store {
            DataStore::Memory(mem) => {
                mem.link_dedup_attachment(attachment_id, &dedup_key, &dedup_status)
                    .await;
            }
            DataStore::Postgres(pool) => {
                sqlx::query(
                    "UPDATE attachments SET object_key = $1, scan_status = $2, scanned_at = NOW() WHERE id = $3",
                )
                .bind(&dedup_key)
                .bind(&dedup_status)
                .bind(attachment_id)
                .execute(pool)
                .await
                .map_err(|e| AppError::Internal(format!("link dedup attachment failed: {e}")))?;
            }
        }
        return Ok(MediaUploadResponse {
            attachment_id,
            scan_status: dedup_status,
            storage: if state.infra.minio.is_some() {
                "minio"
            } else {
                "memory"
            },
            object_key: dedup_key,
            size_bytes,
            sha256: actual_sha,
        });
    }

    let scan_outcome = state.infra.scan_upload(&bytes).await?;
    if let ClamScanOutcome::Infected(sig) = &scan_outcome {
        match &state.store {
            DataStore::Memory(mem) => {
                mem.update_attachment_scan(attachment_id, "infected", None)
                    .await;
            }
            DataStore::Postgres(pool) => {
                let _ = sqlx::query(
                    "UPDATE attachments SET scan_status = 'infected', scanned_at = NOW() WHERE id = $1",
                )
                .bind(attachment_id)
                .execute(pool)
                .await;
            }
        }
        let _ = record_audit_event_ex(
            &state.store,
            Some(claims.sub),
            Some(claims.dev),
            "media.malware_blocked",
            AuditCategory::Security,
            AuditSeverity::Critical,
            AuditOutcome::Denied,
            "attachment",
            Some(attachment_id),
            serde_json::json!({ "filename": original_filename, "signature": sig }),
        )
        .await;
        return Err(AppError::BadRequest(format!(
            "Uploaded file blocked by ClamAV antivirus scanner ({sig})"
        )));
    }

    let storage_kind = if let Some(minio) = &state.infra.minio {
        minio.put_object(&object_key, mime_type, &bytes).await?;
        "minio"
    } else {
        "memory"
    };

    let scan_status = scan_outcome.as_db_str().to_string();
    match &state.store {
        DataStore::Memory(mem) => {
            let fallback_data = if state.infra.minio.is_none() {
                Some(bytes)
            } else {
                None
            };
            mem.update_attachment_scan(attachment_id, &scan_status, fallback_data)
                .await;
        }
        DataStore::Postgres(pool) => {
            sqlx::query(
                "UPDATE attachments SET scan_status = $1, scanned_at = NOW() WHERE id = $2",
            )
            .bind(&scan_status)
            .bind(attachment_id)
            .execute(pool)
            .await
            .map_err(|e| AppError::Internal(format!("update attachment scan failed: {e}")))?;
        }
    }

    Ok(MediaUploadResponse {
        attachment_id,
        scan_status,
        storage: storage_kind,
        object_key,
        size_bytes,
        sha256: actual_sha,
    })
}

pub async fn upload_media_content(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Path(attachment_id): Path<Uuid>,
    Json(req): Json<MediaUploadRequest>,
) -> Result<Json<MediaUploadResponse>, AppError> {
    let bytes = STANDARD
        .decode(req.content_base64.trim())
        .map_err(|_| AppError::BadRequest("Invalid base64 media payload".to_string()))?;
    Ok(Json(
        finalize_media_upload(&state, &claims, attachment_id, bytes).await?,
    ))
}

struct TempFileGuard(std::path::PathBuf);

impl Drop for TempFileGuard {
    fn drop(&mut self) {
        let _ = std::fs::remove_file(&self.0);
    }
}

/// Raw binary upload endpoint (up to 512 MiB per route, zero Base64 overhead).
/// Streams incoming chunks directly to a temporary spool file while computing
/// SHA-256 and buffering the first 64 KiB for magic-byte validation so large
/// concurrent medical uploads do not exhaust server RAM.
pub async fn upload_media_raw(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Path(attachment_id): Path<Uuid>,
    body: axum::body::Body,
) -> Result<Json<MediaUploadResponse>, AppError> {
    use futures_util::StreamExt;
    use sha2::{Digest, Sha256};
    use tokio::io::AsyncWriteExt;

    let (uploader_id, original_filename, size_bytes, expected_sha, object_key) = match &state.store
    {
        DataStore::Memory(mem) => mem
            .get_attachment_meta(attachment_id)
            .await
            .ok_or_else(|| AppError::NotFound("Attachment not found".to_string()))?,
        DataStore::Postgres(pool) => {
            let row = sqlx::query(
                "SELECT uploader_id, original_filename, size_bytes, sha256, object_key FROM attachments WHERE id = $1",
            )
            .bind(attachment_id)
            .fetch_optional(pool)
            .await
            .map_err(|e| AppError::Internal(format!("lookup attachment failed: {e}")))?
            .ok_or_else(|| AppError::NotFound("Attachment not found".to_string()))?;
            (
                row.get::<Uuid, _>("uploader_id"),
                row.get::<String, _>("original_filename"),
                row.get::<i64, _>("size_bytes").max(0) as u64,
                row.get::<String, _>("sha256"),
                row.get::<String, _>("object_key"),
            )
        }
    };

    if uploader_id != claims.sub {
        return Err(AppError::Forbidden(
            "Only the uploader can write this attachment".to_string(),
        ));
    }
    if size_bytes == 0 || size_bytes > MAX_UPLOAD_BYTES {
        return Err(AppError::PayloadTooLarge(
            "File size must be between 1 byte and 500 MiB".to_string(),
        ));
    }

    let temp_path = std::env::temp_dir().join(format!("bvdkkh_upload_{}.tmp", Uuid::now_v7()));
    let _temp_guard = TempFileGuard(temp_path.clone());
    let mut temp_file = tokio::fs::File::create(&temp_path)
        .await
        .map_err(|e| AppError::Internal(format!("create upload spool file failed: {e}")))?;

    let mut data_stream = body.into_data_stream();
    let mut hasher = Sha256::new();
    let mut header_buf: Vec<u8> = Vec::with_capacity(64 * 1024);
    let mut written: u64 = 0;

    while let Some(chunk_res) = data_stream.next().await {
        let chunk =
            chunk_res.map_err(|e| AppError::BadRequest(format!("upload stream error: {e}")))?;
        written = written.saturating_add(chunk.len() as u64);
        if written > size_bytes || written > MAX_UPLOAD_BYTES {
            drop(temp_file);
            return Err(AppError::BadRequest(
                "Uploaded size exceeds initialized size_bytes".to_string(),
            ));
        }
        hasher.update(&chunk);
        if header_buf.len() < 64 * 1024 {
            let take = (64 * 1024 - header_buf.len()).min(chunk.len());
            header_buf.extend_from_slice(&chunk[..take]);
        }
        temp_file
            .write_all(&chunk)
            .await
            .map_err(|e| AppError::Internal(format!("write upload spool file failed: {e}")))?;
    }

    temp_file
        .flush()
        .await
        .map_err(|e| AppError::Internal(format!("flush upload spool file failed: {e}")))?;
    drop(temp_file);

    if written != size_bytes {
        return Err(AppError::BadRequest(
            "Uploaded size does not match initialized size_bytes".to_string(),
        ));
    }

    let actual_sha = hex::encode(hasher.finalize());
    if !actual_sha.eq_ignore_ascii_case(expected_sha.trim()) {
        return Err(AppError::BadRequest(
            "Uploaded SHA-256 digest does not match initialized sha256".to_string(),
        ));
    }

    let mime_type = match validate_uploaded_file(&original_filename, &header_buf) {
        Ok(m) => m,
        Err(err) => {
            let _ = record_security_event(
                &state.store,
                Some(claims.sub),
                Some(claims.dev),
                "media.upload_blocked",
                AuditSeverity::Warning,
                AuditOutcome::Denied,
                "attachment",
                Some(attachment_id),
                serde_json::json!({
                    "filename": original_filename,
                    "reason": err.to_string(),
                }),
            )
            .await;
            return Err(err);
        }
    };

    // Deduplicate only after full stream verification proves possession of the file bytes.
    let existing_verified: Option<(String, String)> = match &state.store {
        DataStore::Memory(mem) => {
            mem.find_verified_attachment_by_sha256(attachment_id, &actual_sha)
                .await
        }
        DataStore::Postgres(pool) => sqlx::query(
            r#"
            SELECT object_key, scan_status
            FROM attachments
            WHERE id <> $1 AND sha256 = $2 AND scan_status IN ('clean', 'skipped')
            ORDER BY created_at DESC
            LIMIT 1
            "#,
        )
        .bind(attachment_id)
        .bind(&actual_sha)
        .fetch_optional(pool)
        .await
        .ok()
        .flatten()
        .map(|r| {
            (
                r.get::<String, _>("object_key"),
                r.get::<String, _>("scan_status"),
            )
        }),
    };

    if let Some((dedup_key, dedup_status)) = existing_verified {
        match &state.store {
            DataStore::Memory(mem) => {
                mem.link_dedup_attachment(attachment_id, &dedup_key, &dedup_status)
                    .await;
            }
            DataStore::Postgres(pool) => {
                sqlx::query(
                    "UPDATE attachments SET object_key = $1, scan_status = $2, scanned_at = NOW() WHERE id = $3",
                )
                .bind(&dedup_key)
                .bind(&dedup_status)
                .bind(attachment_id)
                .execute(pool)
                .await
                .map_err(|e| AppError::Internal(format!("link dedup attachment failed: {e}")))?;
            }
        }
        return Ok(Json(MediaUploadResponse {
            attachment_id,
            scan_status: dedup_status,
            storage: if state.infra.minio.is_some() {
                "minio"
            } else {
                "memory"
            },
            object_key: dedup_key,
            size_bytes,
            sha256: actual_sha,
        }));
    }

    let scan_outcome = state.infra.scan_upload_file(&temp_path).await?;
    if let ClamScanOutcome::Infected(sig) = &scan_outcome {
        match &state.store {
            DataStore::Memory(mem) => {
                mem.update_attachment_scan(attachment_id, "infected", None)
                    .await;
            }
            DataStore::Postgres(pool) => {
                let _ = sqlx::query(
                    "UPDATE attachments SET scan_status = 'infected', scanned_at = NOW() WHERE id = $1",
                )
                .bind(attachment_id)
                .execute(pool)
                .await;
            }
        }
        let _ = record_audit_event_ex(
            &state.store,
            Some(claims.sub),
            Some(claims.dev),
            "media.malware_blocked",
            AuditCategory::Security,
            AuditSeverity::Critical,
            AuditOutcome::Denied,
            "attachment",
            Some(attachment_id),
            serde_json::json!({ "filename": original_filename, "signature": sig }),
        )
        .await;
        return Err(AppError::BadRequest(format!(
            "Uploaded file blocked by ClamAV antivirus scanner ({sig})"
        )));
    }

    let storage_kind = if let Some(minio) = &state.infra.minio {
        minio
            .put_object_from_file(&object_key, mime_type, &temp_path, size_bytes, &actual_sha)
            .await?;
        "minio"
    } else {
        "memory"
    };

    let scan_status = scan_outcome.as_db_str().to_string();
    match &state.store {
        DataStore::Memory(mem) => {
            let fallback_data = if state.infra.minio.is_none() {
                Some(
                    tokio::fs::read(&temp_path).await.map_err(|e| {
                        AppError::Internal(format!("read upload spool file failed: {e}"))
                    })?,
                )
            } else {
                None
            };
            mem.update_attachment_scan(attachment_id, &scan_status, fallback_data)
                .await;
        }
        DataStore::Postgres(pool) => {
            sqlx::query(
                "UPDATE attachments SET scan_status = $1, scanned_at = NOW() WHERE id = $2",
            )
            .bind(&scan_status)
            .bind(attachment_id)
            .execute(pool)
            .await
            .map_err(|e| AppError::Internal(format!("update attachment scan failed: {e}")))?;
        }
    }

    Ok(Json(MediaUploadResponse {
        attachment_id,
        scan_status,
        storage: storage_kind,
        object_key,
        size_bytes,
        sha256: actual_sha,
    }))
}

pub async fn download_media_content(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Path(attachment_id): Path<Uuid>,
) -> Result<Json<MediaDownloadResponse>, AppError> {
    let viewer = resolve_user_access(&state, claims.sub).await?;

    let (_uploader_id, original_filename, mime_type, size_bytes, sha256, object_key, scan_status, mem_bytes) =
        match &state.store {
            DataStore::Memory(mem) => mem
                .get_attachment_for_download(attachment_id)
                .await
                .ok_or_else(|| AppError::NotFound("Attachment not found".to_string()))?,
            DataStore::Postgres(pool) => {
                let row = sqlx::query(
                    r#"
                    SELECT a.uploader_id, a.original_filename, a.mime_type, a.size_bytes,
                           a.sha256, a.object_key, a.scan_status, a.message_id,
                           CASE WHEN a.message_id IS NULL THEN FALSE ELSE EXISTS (
                               SELECT 1 FROM messages m
                               INNER JOIN conversation_members cm ON cm.conversation_id = m.conversation_id
                               WHERE m.id = a.message_id AND cm.user_id = $2
                           ) END AS is_room_member
                    FROM attachments a
                    WHERE a.id = $1
                    "#,
                )
                .bind(attachment_id)
                .bind(claims.sub)
                .fetch_optional(pool)
                .await
                .map_err(|e| AppError::Internal(format!("lookup attachment download failed: {e}")))?
                .ok_or_else(|| AppError::NotFound("Attachment not found".to_string()))?;

                let uploader_id: Uuid = row.get("uploader_id");
                let is_room_member: bool = row.get("is_room_member");
                if uploader_id != claims.sub
                    && !is_room_member
                    && !viewer.has_permission(Permission::ManageUsers)
                {
                    let _ = record_security_event(
                        &state.store,
                        Some(claims.sub),
                        Some(claims.dev),
                        "media.download_denied",
                        AuditSeverity::Warning,
                        AuditOutcome::Denied,
                        "attachment",
                        Some(attachment_id),
                        serde_json::json!({ "reason": "not_authorized" }),
                    )
                    .await;
                    return Err(AppError::Forbidden(
                        "Not authorized to download this attachment".to_string(),
                    ));
                }

                (
                    uploader_id,
                    row.get::<String, _>("original_filename"),
                    row.get::<String, _>("mime_type"),
                    row.get::<i64, _>("size_bytes").max(0) as u64,
                    row.get::<String, _>("sha256").trim().to_string(),
                    row.get::<String, _>("object_key"),
                    row.get::<String, _>("scan_status"),
                    None,
                )
            }
        };

    if let DataStore::Memory(mem) = &state.store {
        let accessible = mem.is_attachment_accessible_to(attachment_id, claims.sub).await;
        if !accessible && !viewer.has_permission(Permission::ManageUsers) {
            let _ = record_security_event(
                &state.store,
                Some(claims.sub),
                Some(claims.dev),
                "media.download_denied",
                AuditSeverity::Warning,
                AuditOutcome::Denied,
                "attachment",
                Some(attachment_id),
                serde_json::json!({ "reason": "not_authorized" }),
            )
            .await;
            return Err(AppError::Forbidden(
                "Not authorized to download this attachment".to_string(),
            ));
        }
    }

    if scan_status == "infected" {
        let _ = record_security_event(
            &state.store,
            Some(claims.sub),
            Some(claims.dev),
            "media.download_denied",
            AuditSeverity::Critical,
            AuditOutcome::Denied,
            "attachment",
            Some(attachment_id),
            serde_json::json!({ "reason": "infected" }),
        )
        .await;
        return Err(AppError::Forbidden(
            "This file was flagged as infected and cannot be downloaded".to_string(),
        ));
    }

    let bytes = if let Some(minio) = &state.infra.minio {
        minio
            .get_object(&object_key)
            .await?
            .map(|(_, data)| data)
            .or(mem_bytes)
            .ok_or_else(|| AppError::NotFound("Attachment content not found in storage".to_string()))?
    } else {
        mem_bytes.ok_or_else(|| AppError::NotFound("Attachment content not uploaded".to_string()))?
    };

    let _ = record_audit_event_ex(
        &state.store,
        Some(claims.sub),
        Some(claims.dev),
        "media.download",
        AuditCategory::Media,
        AuditSeverity::Info,
        AuditOutcome::Success,
        "attachment",
        Some(attachment_id),
        serde_json::json!({
            "filename": original_filename,
            "size_bytes": size_bytes,
            "scan_status": scan_status,
        }),
    )
    .await;

    Ok(Json(MediaDownloadResponse {
        attachment_id,
        original_filename,
        mime_type,
        size_bytes,
        sha256,
        scan_status,
        content_base64: STANDARD.encode(bytes),
    }))
}

/// Streams media attachment bytes directly from MinIO (or memory fallback) without Base64 overhead.
pub async fn stream_media_content(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Path(attachment_id): Path<Uuid>,
) -> Result<axum::response::Response, AppError> {
    use axum::body::Body;
    use axum::http::{HeaderValue, StatusCode, header};
    use axum::response::Response;

    let viewer = resolve_user_access(&state, claims.sub).await?;
    let (_uploader_id, original_filename, mime_type, _size_bytes, sha256, object_key, scan_status, mem_bytes) =
        match &state.store {
            DataStore::Memory(mem) => {
                let accessible = mem.is_attachment_accessible_to(attachment_id, claims.sub).await;
                if !accessible && !viewer.has_permission(Permission::ManageUsers) {
                    return Err(AppError::Forbidden(
                        "Not authorized to download this attachment".to_string(),
                    ));
                }
                mem.get_attachment_for_download(attachment_id)
                    .await
                    .ok_or_else(|| AppError::NotFound("Attachment not found".to_string()))?
            }
            DataStore::Postgres(pool) => {
                let row = sqlx::query(
                    r#"
                    SELECT a.uploader_id, a.original_filename, a.mime_type, a.size_bytes,
                           a.sha256, a.object_key, a.scan_status,
                           CASE WHEN a.message_id IS NULL THEN FALSE ELSE EXISTS (
                               SELECT 1 FROM messages m
                               INNER JOIN conversation_members cm ON cm.conversation_id = m.conversation_id
                               WHERE m.id = a.message_id AND cm.user_id = $2
                           ) END AS is_room_member
                    FROM attachments a
                    WHERE a.id = $1
                    "#,
                )
                .bind(attachment_id)
                .bind(claims.sub)
                .fetch_optional(pool)
                .await
                .map_err(|e| AppError::Internal(format!("lookup attachment stream failed: {e}")))?
                .ok_or_else(|| AppError::NotFound("Attachment not found".to_string()))?;

                let uploader_id: Uuid = row.get("uploader_id");
                let is_room_member: bool = row.get("is_room_member");
                if uploader_id != claims.sub
                    && !is_room_member
                    && !viewer.has_permission(Permission::ManageUsers)
                {
                    return Err(AppError::Forbidden(
                        "Not authorized to download this attachment".to_string(),
                    ));
                }
                (
                    uploader_id,
                    row.get::<String, _>("original_filename"),
                    row.get::<String, _>("mime_type"),
                    row.get::<i64, _>("size_bytes").max(0) as u64,
                    row.get::<String, _>("sha256").trim().to_string(),
                    row.get::<String, _>("object_key"),
                    row.get::<String, _>("scan_status"),
                    None,
                )
            }
        };

    if scan_status == "infected" {
        return Err(AppError::Forbidden(
            "This file was flagged as infected and cannot be downloaded".to_string(),
        ));
    }

    let safe_name = sanitize_filename(&original_filename);
    let mut builder = Response::builder()
        .status(StatusCode::OK)
        .header(
            header::CONTENT_TYPE,
            HeaderValue::from_str(&mime_type)
                .unwrap_or_else(|_| HeaderValue::from_static("application/octet-stream")),
        )
        .header(
            header::CONTENT_DISPOSITION,
            HeaderValue::from_str(&format!("attachment; filename=\"{safe_name}\""))
                .unwrap_or_else(|_| HeaderValue::from_static("attachment")),
        )
        .header(
            header::ETAG,
            HeaderValue::from_str(&format!("\"{sha256}\""))
                .unwrap_or_else(|_| HeaderValue::from_static("\"media\"")),
        )
        .header(
            header::CACHE_CONTROL,
            HeaderValue::from_static("private, max-age=3600"),
        );

    if let Some(minio) = &state.infra.minio
        && let Some((_m, len, resp)) = minio.get_object_stream(&object_key).await?
    {
        if let Some(cl) = len {
            builder = builder.header(header::CONTENT_LENGTH, cl.to_string());
        }
        return builder
            .body(crate::infra::minio::response_to_stream_body(resp))
            .map_err(|e| AppError::Internal(format!("build media stream failed: {e}")));
    }

    let bytes = mem_bytes
        .ok_or_else(|| AppError::NotFound("Attachment content not uploaded".to_string()))?;
    builder = builder.header(header::CONTENT_LENGTH, bytes.len().to_string());
    builder
        .body(Body::from(bytes))
        .map_err(|e| AppError::Internal(format!("build media response failed: {e}")))
}
