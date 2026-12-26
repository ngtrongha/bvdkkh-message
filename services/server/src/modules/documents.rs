use crate::error::AppError;
use crate::infra::ClamScanOutcome;
use crate::modules::access::resolve_user_access;
use crate::modules::audit::{record_audit_event_ex, record_security_event};
use crate::security::{RequireAuth, is_blocked_extension, sha256_hex, validate_uploaded_file};
use crate::state::AppState;
use crate::store::DataStore;
use axum::{
    Json,
    extract::{Path, Query, State},
};
use base64::{Engine as _, engine::general_purpose::STANDARD};
use serde::Deserialize;
use shared_protocol::auth::{AuditCategory, AuditOutcome, AuditSeverity, Permission};
use shared_protocol::crypto::normalize_vietnamese;
use shared_protocol::documents::{
    CreateFolderRequest, DocumentDownloadResponse, DocumentToAttachmentResponse,
    DocumentsWorkspaceDto, MAX_DOCUMENT_FILE_BYTES, MAX_FOLDER_DEPTH, PersonalDocumentDto,
    PersonalFolderDto, SaveFromAttachmentRequest, StorageQuotaDto, UpdateDocumentRequest,
    UpdateFolderRequest, UploadDocumentRequest,
};
use sqlx::{PgPool, Postgres, Row, Transaction};
use std::collections::HashSet;
use uuid::Uuid;

#[derive(Deserialize)]
pub struct WorkspaceQuery {
    pub q: Option<String>,
}

fn sanitize_object_filename(name: &str) -> String {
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
        "document.bin".to_string()
    } else {
        cleaned
    }
}

fn validate_folder_name(raw: &str) -> Result<String, AppError> {
    let trimmed = raw.trim();
    if trimmed.is_empty() || trimmed.chars().count() > 200 {
        return Err(AppError::BadRequest(
            "Folder name must be between 1 and 200 characters".to_string(),
        ));
    }
    if trimmed.contains('/') || trimmed.contains('\\') || trimmed.chars().any(char::is_control) {
        return Err(AppError::BadRequest(
            "Folder name contains invalid characters".to_string(),
        ));
    }
    Ok(trimmed.to_string())
}

fn validate_document_name(raw: &str) -> Result<String, AppError> {
    let trimmed = raw.trim();
    if trimmed.is_empty() || trimmed.chars().count() > 255 {
        return Err(AppError::BadRequest(
            "Document name must be between 1 and 255 characters".to_string(),
        ));
    }
    if trimmed.contains('/') || trimmed.contains('\\') || trimmed.chars().any(char::is_control) {
        return Err(AppError::BadRequest(
            "Document name contains invalid characters".to_string(),
        ));
    }
    if is_blocked_extension(trimmed) {
        return Err(AppError::BadRequest(
            "Executable file extensions are blocked by hospital security policy".to_string(),
        ));
    }
    Ok(trimmed.to_string())
}

fn folder_from_row(r: &sqlx::postgres::PgRow) -> PersonalFolderDto {
    PersonalFolderDto {
        id: r.get("id"),
        parent_id: r.get("parent_id"),
        name: r.get("name"),
        created_at: r.get("created_at"),
        updated_at: r.get("updated_at"),
    }
}

fn document_from_row(r: &sqlx::postgres::PgRow) -> PersonalDocumentDto {
    PersonalDocumentDto {
        id: r.get("id"),
        folder_id: r.get("folder_id"),
        name: r.get("name"),
        mime_type: r.get("mime_type"),
        size_bytes: r.get::<i64, _>("size_bytes").max(0) as u64,
        sha256: r.get::<String, _>("sha256").trim().to_string(),
        scan_status: r.get("scan_status"),
        source_attachment_id: r.get("source_attachment_id"),
        created_at: r.get("created_at"),
        updated_at: r.get("updated_at"),
    }
}

async fn pg_compute_quota(pool: &PgPool, owner_id: Uuid) -> Result<StorageQuotaDto, AppError> {
    let row = sqlx::query(
        r#"
        SELECT
            u.storage_quota_bytes,
            COALESCE((SELECT SUM(pd.size_bytes)::bigint FROM personal_documents pd WHERE pd.owner_id = u.id), 0) AS used_bytes,
            (SELECT COUNT(*)::bigint FROM personal_documents pd WHERE pd.owner_id = u.id) AS file_count,
            (SELECT COUNT(*)::bigint FROM personal_folders pf WHERE pf.owner_id = u.id) AS folder_count
        FROM users u
        WHERE u.id = $1
        "#,
    )
    .bind(owner_id)
    .fetch_optional(pool)
    .await
    .map_err(|e| AppError::Internal(format!("compute storage quota failed: {e}")))?
    .ok_or_else(|| AppError::NotFound("User not found".to_string()))?;

    Ok(StorageQuotaDto {
        quota_bytes: row.get::<i64, _>("storage_quota_bytes").max(0) as u64,
        used_bytes: row.get::<i64, _>("used_bytes").max(0) as u64,
        file_count: row.get::<i64, _>("file_count").max(0) as u64,
        folder_count: row.get::<i64, _>("folder_count").max(0) as u64,
    })
}

async fn pg_lock_and_check_quota(
    tx: &mut Transaction<'_, Postgres>,
    owner_id: Uuid,
    incoming_bytes: u64,
) -> Result<(), AppError> {
    let quota_i64: i64 = sqlx::query_scalar(
        "SELECT storage_quota_bytes FROM users WHERE id = $1 FOR UPDATE",
    )
    .bind(owner_id)
    .fetch_optional(&mut **tx)
    .await
    .map_err(|e| AppError::Internal(format!("lock user quota failed: {e}")))?
    .ok_or_else(|| AppError::NotFound("User not found".to_string()))?;

    let used_i64: i64 = sqlx::query_scalar(
        "SELECT COALESCE(SUM(size_bytes)::bigint, 0) FROM personal_documents WHERE owner_id = $1",
    )
    .bind(owner_id)
    .fetch_one(&mut **tx)
    .await
    .map_err(|e| AppError::Internal(format!("sum used storage failed: {e}")))?;

    let quota_bytes = quota_i64.max(0) as u64;
    let used_bytes = used_i64.max(0) as u64;
    if used_bytes.saturating_add(incoming_bytes) > quota_bytes {
        return Err(AppError::StorageQuotaExceeded(format!(
            "Vượt hạn mức dung lượng lưu trữ ({used_bytes} + {incoming_bytes} > {quota_bytes} bytes)"
        )));
    }
    Ok(())
}

async fn pg_folder_depth(
    tx: &mut Transaction<'_, Postgres>,
    owner_id: Uuid,
    folder_id: Uuid,
) -> Result<usize, AppError> {
    let depth: Option<i64> = sqlx::query_scalar(
        r#"
        WITH RECURSIVE ancestors AS (
            SELECT id, parent_id, 1 AS depth
            FROM personal_folders
            WHERE id = $1 AND owner_id = $2
            UNION ALL
            SELECT pf.id, pf.parent_id, a.depth + 1
            FROM personal_folders pf
            INNER JOIN ancestors a ON pf.id = a.parent_id
            WHERE pf.owner_id = $2 AND a.depth <= $3
        )
        SELECT MAX(depth)::bigint FROM ancestors
        "#,
    )
    .bind(folder_id)
    .bind(owner_id)
    .bind((MAX_FOLDER_DEPTH + 2) as i64)
    .fetch_one(&mut **tx)
    .await
    .map_err(|e| AppError::Internal(format!("compute folder depth failed: {e}")))?;

    match depth {
        Some(d) => Ok(d.max(0) as usize),
        None => Err(AppError::NotFound("Folder not found".to_string())),
    }
}

async fn pg_subtree_height(
    tx: &mut Transaction<'_, Postgres>,
    owner_id: Uuid,
    root_id: Uuid,
) -> Result<usize, AppError> {
    let height: Option<i64> = sqlx::query_scalar(
        r#"
        WITH RECURSIVE subtree AS (
            SELECT id, 1 AS depth
            FROM personal_folders
            WHERE id = $1 AND owner_id = $2
            UNION ALL
            SELECT pf.id, s.depth + 1
            FROM personal_folders pf
            INNER JOIN subtree s ON pf.parent_id = s.id
            WHERE pf.owner_id = $2 AND s.depth <= $3
        )
        SELECT MAX(depth)::bigint FROM subtree
        "#,
    )
    .bind(root_id)
    .bind(owner_id)
    .bind((MAX_FOLDER_DEPTH + 2) as i64)
    .fetch_one(&mut **tx)
    .await
    .map_err(|e| AppError::Internal(format!("compute subtree height failed: {e}")))?;

    Ok(height.unwrap_or(1).max(1) as usize)
}

async fn pg_is_descendant_or_self(
    tx: &mut Transaction<'_, Postgres>,
    owner_id: Uuid,
    ancestor_id: Uuid,
    candidate_id: Uuid,
) -> Result<bool, AppError> {
    if ancestor_id == candidate_id {
        return Ok(true);
    }
    let found: bool = sqlx::query_scalar(
        r#"
        WITH RECURSIVE ancestors AS (
            SELECT id, parent_id, 0 AS step
            FROM personal_folders
            WHERE id = $1 AND owner_id = $2
            UNION ALL
            SELECT pf.id, pf.parent_id, a.step + 1
            FROM personal_folders pf
            INNER JOIN ancestors a ON pf.id = a.parent_id
            WHERE pf.owner_id = $2 AND a.step <= $3
        )
        SELECT EXISTS (SELECT 1 FROM ancestors WHERE id = $4)
        "#,
    )
    .bind(candidate_id)
    .bind(owner_id)
    .bind((MAX_FOLDER_DEPTH + 2) as i64)
    .bind(ancestor_id)
    .fetch_one(&mut **tx)
    .await
    .map_err(|e| AppError::Internal(format!("folder cycle check failed: {e}")))?;
    Ok(found)
}

async fn pg_cleanup_unreferenced_objects(state: &AppState, pool: &PgPool, keys: &[String]) {
    let Some(minio) = &state.infra.minio else {
        return;
    };
    let unique: HashSet<&str> = keys.iter().map(String::as_str).collect();
    for key in unique {
        let still_used: Result<bool, _> = sqlx::query_scalar(
            r#"
            SELECT EXISTS (SELECT 1 FROM personal_documents WHERE object_key = $1)
                OR EXISTS (SELECT 1 FROM attachments WHERE object_key = $1)
            "#,
        )
        .bind(key)
        .fetch_one(pool)
        .await;
        if let Ok(false) = still_used
            && let Err(e) = minio.delete_object(key).await
        {
            tracing::warn!(object_key = %key, error = %e, "failed to delete unreferenced MinIO object");
        }
    }
}

pub async fn get_workspace(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Query(query): Query<WorkspaceQuery>,
) -> Result<Json<DocumentsWorkspaceDto>, AppError> {
    let q_opt = query.q.as_deref().map(str::trim).filter(|s| !s.is_empty());

    let dto = match &state.store {
        DataStore::Memory(mem) => {
            let (quota, folders, documents) = mem.get_documents_workspace(claims.sub, q_opt).await;
            DocumentsWorkspaceDto {
                quota,
                folders,
                documents,
            }
        }
        DataStore::Postgres(pool) => {
            let quota = pg_compute_quota(pool, claims.sub).await?;
            let folder_rows = sqlx::query(
                r#"
                SELECT id, parent_id, name, created_at, updated_at
                FROM personal_folders
                WHERE owner_id = $1
                ORDER BY LOWER(name) ASC
                "#,
            )
            .bind(claims.sub)
            .fetch_all(pool)
            .await
            .map_err(|e| AppError::Internal(format!("list personal folders failed: {e}")))?;

            let doc_rows = if let Some(raw_q) = q_opt {
                let pattern = format!("%{}%", normalize_vietnamese(raw_q));
                sqlx::query(
                    r#"
                    SELECT id, folder_id, name, mime_type, size_bytes, sha256,
                           scan_status, source_attachment_id, created_at, updated_at
                    FROM personal_documents
                    WHERE owner_id = $1 AND name_normalized LIKE $2
                    ORDER BY updated_at DESC
                    "#,
                )
                .bind(claims.sub)
                .bind(&pattern)
                .fetch_all(pool)
                .await
            } else {
                sqlx::query(
                    r#"
                    SELECT id, folder_id, name, mime_type, size_bytes, sha256,
                           scan_status, source_attachment_id, created_at, updated_at
                    FROM personal_documents
                    WHERE owner_id = $1
                    ORDER BY updated_at DESC
                    "#,
                )
                .bind(claims.sub)
                .fetch_all(pool)
                .await
            }
            .map_err(|e| AppError::Internal(format!("list personal documents failed: {e}")))?;

            DocumentsWorkspaceDto {
                quota,
                folders: folder_rows.iter().map(folder_from_row).collect(),
                documents: doc_rows.iter().map(document_from_row).collect(),
            }
        }
    };

    Ok(Json(dto))
}

pub async fn get_quota(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
) -> Result<Json<StorageQuotaDto>, AppError> {
    let quota = match &state.store {
        DataStore::Memory(mem) => mem.get_storage_quota(claims.sub).await,
        DataStore::Postgres(pool) => pg_compute_quota(pool, claims.sub).await?,
    };
    Ok(Json(quota))
}

pub async fn create_folder(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Json(req): Json<CreateFolderRequest>,
) -> Result<Json<PersonalFolderDto>, AppError> {
    let name = validate_folder_name(&req.name)?;

    let folder = match &state.store {
        DataStore::Memory(mem) => {
            mem.create_personal_folder(claims.sub, req.parent_id, &name)
                .await?
        }
        DataStore::Postgres(pool) => {
            let mut tx = pool
                .begin()
                .await
                .map_err(|e| AppError::Internal(format!("begin create folder tx failed: {e}")))?;

            if let Some(pid) = req.parent_id {
                let depth = pg_folder_depth(&mut tx, claims.sub, pid).await?;
                if depth >= MAX_FOLDER_DEPTH {
                    return Err(AppError::BadRequest(format!(
                        "Maximum folder nesting depth ({MAX_FOLDER_DEPTH}) exceeded"
                    )));
                }
            }

            let id = Uuid::now_v7();
            let norm = normalize_vietnamese(&name);
            let row = sqlx::query(
                r#"
                INSERT INTO personal_folders (id, owner_id, parent_id, name, name_normalized)
                VALUES ($1, $2, $3, $4, $5)
                RETURNING id, parent_id, name, created_at, updated_at
                "#,
            )
            .bind(id)
            .bind(claims.sub)
            .bind(req.parent_id)
            .bind(&name)
            .bind(&norm)
            .fetch_one(&mut *tx)
            .await
            .map_err(|e| {
                let msg = e.to_string();
                if msg.contains("duplicate key") || msg.contains("uq_personal_folders") {
                    AppError::Conflict("A folder with this name already exists here".to_string())
                } else {
                    AppError::Internal(format!("create folder failed: {e}"))
                }
            })?;

            tx.commit()
                .await
                .map_err(|e| AppError::Internal(format!("commit create folder failed: {e}")))?;
            folder_from_row(&row)
        }
    };

    let _ = record_audit_event_ex(
        &state.store,
        Some(claims.sub),
        Some(claims.dev),
        "documents.create_folder",
        AuditCategory::Media,
        AuditSeverity::Info,
        AuditOutcome::Success,
        "personal_folder",
        Some(folder.id),
        serde_json::json!({ "name": folder.name, "parent_id": folder.parent_id }),
    )
    .await;

    Ok(Json(folder))
}

pub async fn update_folder(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Path(folder_id): Path<Uuid>,
    Json(req): Json<UpdateFolderRequest>,
) -> Result<Json<PersonalFolderDto>, AppError> {
    let name = validate_folder_name(&req.name)?;

    let folder = match &state.store {
        DataStore::Memory(mem) => {
            mem.update_personal_folder(claims.sub, folder_id, &name, req.parent_id)
                .await?
        }
        DataStore::Postgres(pool) => {
            let mut tx = pool
                .begin()
                .await
                .map_err(|e| AppError::Internal(format!("begin update folder tx failed: {e}")))?;

            let exists: Option<Uuid> = sqlx::query_scalar(
                "SELECT id FROM personal_folders WHERE id = $1 AND owner_id = $2",
            )
            .bind(folder_id)
            .bind(claims.sub)
            .fetch_optional(&mut *tx)
            .await
            .map_err(|e| AppError::Internal(format!("lookup folder failed: {e}")))?;
            if exists.is_none() {
                return Err(AppError::NotFound("Folder not found".to_string()));
            }

            if let Some(pid) = req.parent_id {
                if pg_is_descendant_or_self(&mut tx, claims.sub, folder_id, pid).await? {
                    return Err(AppError::BadRequest(
                        "Cannot move a folder into itself or one of its subfolders".to_string(),
                    ));
                }
                let parent_depth = pg_folder_depth(&mut tx, claims.sub, pid).await?;
                let height = pg_subtree_height(&mut tx, claims.sub, folder_id).await?;
                if parent_depth + height > MAX_FOLDER_DEPTH {
                    return Err(AppError::BadRequest(format!(
                        "Moving folder exceeds maximum nesting depth ({MAX_FOLDER_DEPTH})"
                    )));
                }
            }

            let norm = normalize_vietnamese(&name);
            let row = sqlx::query(
                r#"
                UPDATE personal_folders
                SET name = $1, name_normalized = $2, parent_id = $3, updated_at = NOW()
                WHERE id = $4 AND owner_id = $5
                RETURNING id, parent_id, name, created_at, updated_at
                "#,
            )
            .bind(&name)
            .bind(&norm)
            .bind(req.parent_id)
            .bind(folder_id)
            .bind(claims.sub)
            .fetch_one(&mut *tx)
            .await
            .map_err(|e| {
                let msg = e.to_string();
                if msg.contains("duplicate key") || msg.contains("uq_personal_folders") {
                    AppError::Conflict("A folder with this name already exists here".to_string())
                } else {
                    AppError::Internal(format!("update folder failed: {e}"))
                }
            })?;

            tx.commit()
                .await
                .map_err(|e| AppError::Internal(format!("commit update folder failed: {e}")))?;
            folder_from_row(&row)
        }
    };

    Ok(Json(folder))
}

pub async fn delete_folder(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Path(folder_id): Path<Uuid>,
) -> Result<Json<StorageQuotaDto>, AppError> {
    let quota = match &state.store {
        DataStore::Memory(mem) => {
            let (unreferenced, quota) = mem.delete_personal_folder(claims.sub, folder_id).await?;
            if let Some(minio) = &state.infra.minio {
                for key in unreferenced {
                    if let Err(e) = minio.delete_object(&key).await {
                        tracing::warn!(object_key = %key, error = %e, "failed to delete unreferenced MinIO object");
                    }
                }
            }
            quota
        }
        DataStore::Postgres(pool) => {
            let mut tx = pool
                .begin()
                .await
                .map_err(|e| AppError::Internal(format!("begin delete folder tx failed: {e}")))?;

            let exists: Option<Uuid> = sqlx::query_scalar(
                "SELECT id FROM personal_folders WHERE id = $1 AND owner_id = $2",
            )
            .bind(folder_id)
            .bind(claims.sub)
            .fetch_optional(&mut *tx)
            .await
            .map_err(|e| AppError::Internal(format!("lookup folder failed: {e}")))?;
            if exists.is_none() {
                return Err(AppError::NotFound("Folder not found".to_string()));
            }

            let keys: Vec<String> = sqlx::query_scalar(
                r#"
                WITH RECURSIVE subtree AS (
                    SELECT id FROM personal_folders WHERE id = $1 AND owner_id = $2
                    UNION ALL
                    SELECT pf.id FROM personal_folders pf
                    INNER JOIN subtree s ON pf.parent_id = s.id
                    WHERE pf.owner_id = $2
                )
                SELECT pd.object_key
                FROM personal_documents pd
                INNER JOIN subtree s ON pd.folder_id = s.id
                WHERE pd.owner_id = $2
                "#,
            )
            .bind(folder_id)
            .bind(claims.sub)
            .fetch_all(&mut *tx)
            .await
            .map_err(|e| AppError::Internal(format!("collect folder object keys failed: {e}")))?;

            sqlx::query("DELETE FROM personal_folders WHERE id = $1 AND owner_id = $2")
                .bind(folder_id)
                .bind(claims.sub)
                .execute(&mut *tx)
                .await
                .map_err(|e| AppError::Internal(format!("delete folder failed: {e}")))?;

            tx.commit()
                .await
                .map_err(|e| AppError::Internal(format!("commit delete folder failed: {e}")))?;

            pg_cleanup_unreferenced_objects(&state, pool, &keys).await;
            pg_compute_quota(pool, claims.sub).await?
        }
    };

    let _ = record_audit_event_ex(
        &state.store,
        Some(claims.sub),
        Some(claims.dev),
        "documents.delete_folder",
        AuditCategory::Media,
        AuditSeverity::Info,
        AuditOutcome::Success,
        "personal_folder",
        Some(folder_id),
        serde_json::json!({ "remaining_used_bytes": quota.used_bytes }),
    )
    .await;

    Ok(Json(quota))
}

pub async fn upload_document(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Json(req): Json<UploadDocumentRequest>,
) -> Result<Json<PersonalDocumentDto>, AppError> {
    let filename = validate_document_name(&req.filename)?;
    let bytes = STANDARD
        .decode(req.content_base64.trim())
        .map_err(|_| AppError::BadRequest("Invalid base64 document payload".to_string()))?;

    let size_bytes = bytes.len() as u64;
    if size_bytes == 0 || size_bytes > MAX_DOCUMENT_FILE_BYTES {
        return Err(AppError::PayloadTooLarge(
            "File size must be between 1 byte and 25 MiB".to_string(),
        ));
    }

    let mime_type = match validate_uploaded_file(&filename, &bytes) {
        Ok(m) => m,
        Err(err) => {
            let _ = record_security_event(
                &state.store,
                Some(claims.sub),
                Some(claims.dev),
                "media.upload_blocked",
                AuditSeverity::Warning,
                AuditOutcome::Denied,
                "personal_document",
                None,
                serde_json::json!({ "filename": filename, "reason": err.to_string() }),
            )
            .await;
            return Err(err);
        }
    };

    let scan_outcome = state.infra.scan_upload(&bytes).await?;
    if let ClamScanOutcome::Infected(sig) = &scan_outcome {
        let _ = record_audit_event_ex(
            &state.store,
            Some(claims.sub),
            Some(claims.dev),
            "media.malware_blocked",
            AuditCategory::Security,
            AuditSeverity::Critical,
            AuditOutcome::Denied,
            "personal_document",
            None,
            serde_json::json!({ "filename": filename, "signature": sig }),
        )
        .await;
        return Err(AppError::BadRequest(format!(
            "Uploaded file blocked by ClamAV antivirus scanner ({sig})"
        )));
    }

    let sha = sha256_hex(&bytes);
    let doc_id = Uuid::now_v7();
    let safe_name = sanitize_object_filename(&filename);
    let object_key = format!("documents/{}/{doc_id}/{safe_name}", claims.sub);
    let scan_status = scan_outcome.as_db_str().to_string();

    let doc = match &state.store {
        DataStore::Memory(mem) => {
            mem.ensure_document_quota_and_folder(claims.sub, req.folder_id, size_bytes)
                .await?;
            let fallback = if let Some(minio) = &state.infra.minio {
                minio.put_object(&object_key, mime_type, &bytes).await?;
                None
            } else {
                Some(bytes)
            };
            mem.create_personal_document(
                claims.sub,
                doc_id,
                req.folder_id,
                &filename,
                mime_type,
                size_bytes,
                &sha,
                &object_key,
                &scan_status,
                None,
                fallback,
            )
            .await?
        }
        DataStore::Postgres(pool) => {
            let mut tx = pool
                .begin()
                .await
                .map_err(|e| AppError::Internal(format!("begin upload document tx failed: {e}")))?;

            if let Some(fid) = req.folder_id {
                let exists: Option<Uuid> = sqlx::query_scalar(
                    "SELECT id FROM personal_folders WHERE id = $1 AND owner_id = $2",
                )
                .bind(fid)
                .bind(claims.sub)
                .fetch_optional(&mut *tx)
                .await
                .map_err(|e| AppError::Internal(format!("lookup folder failed: {e}")))?;
                if exists.is_none() {
                    return Err(AppError::NotFound("Folder not found".to_string()));
                }
            }

            pg_lock_and_check_quota(&mut tx, claims.sub, size_bytes).await?;

            if let Some(minio) = &state.infra.minio {
                minio.put_object(&object_key, mime_type, &bytes).await?;
            }

            let norm = normalize_vietnamese(&filename);
            let insert_res = sqlx::query(
                r#"
                INSERT INTO personal_documents (
                    id, owner_id, folder_id, name, name_normalized, mime_type,
                    size_bytes, sha256, object_key, scan_status
                )
                VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)
                RETURNING id, folder_id, name, mime_type, size_bytes, sha256,
                          scan_status, source_attachment_id, created_at, updated_at
                "#,
            )
            .bind(doc_id)
            .bind(claims.sub)
            .bind(req.folder_id)
            .bind(&filename)
            .bind(&norm)
            .bind(mime_type)
            .bind(size_bytes as i64)
            .bind(&sha)
            .bind(&object_key)
            .bind(&scan_status)
            .fetch_one(&mut *tx)
            .await;

            let row = match insert_res {
                Ok(r) => r,
                Err(e) => {
                    if let Some(minio) = &state.infra.minio {
                        let _ = minio.delete_object(&object_key).await;
                    }
                    return Err(AppError::Internal(format!("insert personal document failed: {e}")));
                }
            };

            if let Err(e) = tx.commit().await {
                if let Some(minio) = &state.infra.minio {
                    let _ = minio.delete_object(&object_key).await;
                }
                return Err(AppError::Internal(format!("commit upload document failed: {e}")));
            }
            document_from_row(&row)
        }
    };

    let _ = record_audit_event_ex(
        &state.store,
        Some(claims.sub),
        Some(claims.dev),
        "documents.upload",
        AuditCategory::Media,
        AuditSeverity::Info,
        AuditOutcome::Success,
        "personal_document",
        Some(doc.id),
        serde_json::json!({
            "filename": doc.name,
            "size_bytes": doc.size_bytes,
            "folder_id": doc.folder_id,
            "scan_status": doc.scan_status,
        }),
    )
    .await;

    Ok(Json(doc))
}

pub async fn save_from_attachment(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Json(req): Json<SaveFromAttachmentRequest>,
) -> Result<Json<PersonalDocumentDto>, AppError> {
    let viewer = resolve_user_access(&state, claims.sub).await?;

    let doc = match &state.store {
        DataStore::Memory(mem) => {
            let (
                _uploader_id,
                original_filename,
                mime_type,
                size_bytes,
                sha256,
                object_key,
                scan_status,
                data,
            ) = mem
                .get_attachment_for_download(req.attachment_id)
                .await
                .ok_or_else(|| AppError::NotFound("Attachment not found".to_string()))?;

            if !mem
                .is_attachment_accessible_to(req.attachment_id, claims.sub)
                .await
                && !viewer.has_permission(Permission::ManageUsers)
            {
                return Err(AppError::Forbidden(
                    "Not authorized to save this attachment".to_string(),
                ));
            }
            if scan_status == "infected" {
                return Err(AppError::Forbidden(
                    "This file was flagged as infected and cannot be saved".to_string(),
                ));
            }
            let target_name = match req.filename.as_deref().map(str::trim).filter(|s| !s.is_empty()) {
                Some(custom) => validate_document_name(custom)?,
                None => validate_document_name(&original_filename)?,
            };

            let fallback = if state.infra.minio.is_none() {
                data
            } else {
                None
            };

            mem.create_personal_document(
                claims.sub,
                Uuid::now_v7(),
                req.folder_id,
                &target_name,
                &mime_type,
                size_bytes,
                &sha256,
                &object_key,
                &scan_status,
                Some(req.attachment_id),
                fallback,
            )
            .await?
        }
        DataStore::Postgres(pool) => {
            let mut tx = pool
                .begin()
                .await
                .map_err(|e| AppError::Internal(format!("begin save attachment tx failed: {e}")))?;

            let att_row = sqlx::query(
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
            .bind(req.attachment_id)
            .bind(claims.sub)
            .fetch_optional(&mut *tx)
            .await
            .map_err(|e| AppError::Internal(format!("lookup attachment failed: {e}")))?
            .ok_or_else(|| AppError::NotFound("Attachment not found".to_string()))?;

            let uploader_id: Uuid = att_row.get("uploader_id");
            let is_room_member: bool = att_row.get("is_room_member");
            if uploader_id != claims.sub
                && !is_room_member
                && !viewer.has_permission(Permission::ManageUsers)
            {
                return Err(AppError::Forbidden(
                    "Not authorized to save this attachment".to_string(),
                ));
            }
            let scan_status: String = att_row.get("scan_status");
            if scan_status == "infected" {
                return Err(AppError::Forbidden(
                    "This file was flagged as infected and cannot be saved".to_string(),
                ));
            }

            let original_filename: String = att_row.get("original_filename");
            let target_name = match req.filename.as_deref().map(str::trim).filter(|s| !s.is_empty()) {
                Some(custom) => validate_document_name(custom)?,
                None => validate_document_name(&original_filename)?,
            };

            if let Some(fid) = req.folder_id {
                let exists: Option<Uuid> = sqlx::query_scalar(
                    "SELECT id FROM personal_folders WHERE id = $1 AND owner_id = $2",
                )
                .bind(fid)
                .bind(claims.sub)
                .fetch_optional(&mut *tx)
                .await
                .map_err(|e| AppError::Internal(format!("lookup folder failed: {e}")))?;
                if exists.is_none() {
                    return Err(AppError::NotFound("Folder not found".to_string()));
                }
            }

            let size_bytes = att_row.get::<i64, _>("size_bytes").max(0) as u64;
            pg_lock_and_check_quota(&mut tx, claims.sub, size_bytes).await?;

            let doc_id = Uuid::now_v7();
            let norm = normalize_vietnamese(&target_name);
            let mime_type: String = att_row.get("mime_type");
            let sha256: String = att_row.get("sha256");
            let object_key: String = att_row.get("object_key");

            let row = sqlx::query(
                r#"
                INSERT INTO personal_documents (
                    id, owner_id, folder_id, name, name_normalized, mime_type,
                    size_bytes, sha256, object_key, scan_status, source_attachment_id
                )
                VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11)
                RETURNING id, folder_id, name, mime_type, size_bytes, sha256,
                          scan_status, source_attachment_id, created_at, updated_at
                "#,
            )
            .bind(doc_id)
            .bind(claims.sub)
            .bind(req.folder_id)
            .bind(&target_name)
            .bind(&norm)
            .bind(&mime_type)
            .bind(size_bytes as i64)
            .bind(sha256.trim())
            .bind(&object_key)
            .bind(&scan_status)
            .bind(req.attachment_id)
            .fetch_one(&mut *tx)
            .await
            .map_err(|e| AppError::Internal(format!("save attachment to documents failed: {e}")))?;

            tx.commit()
                .await
                .map_err(|e| AppError::Internal(format!("commit save attachment failed: {e}")))?;
            document_from_row(&row)
        }
    };

    let _ = record_audit_event_ex(
        &state.store,
        Some(claims.sub),
        Some(claims.dev),
        "documents.save_from_attachment",
        AuditCategory::Media,
        AuditSeverity::Info,
        AuditOutcome::Success,
        "personal_document",
        Some(doc.id),
        serde_json::json!({
            "source_attachment_id": req.attachment_id,
            "filename": doc.name,
            "size_bytes": doc.size_bytes,
            "folder_id": doc.folder_id,
        }),
    )
    .await;

    Ok(Json(doc))
}

pub async fn update_document(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Path(doc_id): Path<Uuid>,
    Json(req): Json<UpdateDocumentRequest>,
) -> Result<Json<PersonalDocumentDto>, AppError> {
    let name = validate_document_name(&req.name)?;

    let doc = match &state.store {
        DataStore::Memory(mem) => {
            mem.update_personal_document(claims.sub, doc_id, &name, req.folder_id)
                .await?
        }
        DataStore::Postgres(pool) => {
            if let Some(fid) = req.folder_id {
                let exists: Option<Uuid> = sqlx::query_scalar(
                    "SELECT id FROM personal_folders WHERE id = $1 AND owner_id = $2",
                )
                .bind(fid)
                .bind(claims.sub)
                .fetch_optional(pool)
                .await
                .map_err(|e| AppError::Internal(format!("lookup folder failed: {e}")))?;
                if exists.is_none() {
                    return Err(AppError::NotFound("Target folder not found".to_string()));
                }
            }
            let norm = normalize_vietnamese(&name);
            let row = sqlx::query(
                r#"
                UPDATE personal_documents
                SET name = $1, name_normalized = $2, folder_id = $3, updated_at = NOW()
                WHERE id = $4 AND owner_id = $5
                RETURNING id, folder_id, name, mime_type, size_bytes, sha256,
                          scan_status, source_attachment_id, created_at, updated_at
                "#,
            )
            .bind(&name)
            .bind(&norm)
            .bind(req.folder_id)
            .bind(doc_id)
            .bind(claims.sub)
            .fetch_optional(pool)
            .await
            .map_err(|e| AppError::Internal(format!("update document failed: {e}")))?
            .ok_or_else(|| AppError::NotFound("Document not found".to_string()))?;
            document_from_row(&row)
        }
    };

    Ok(Json(doc))
}

pub async fn delete_document(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Path(doc_id): Path<Uuid>,
) -> Result<Json<StorageQuotaDto>, AppError> {
    let quota = match &state.store {
        DataStore::Memory(mem) => {
            let (unreferenced, quota) = mem.delete_personal_document(claims.sub, doc_id).await?;
            if let (Some(key), Some(minio)) = (unreferenced, &state.infra.minio)
                && let Err(e) = minio.delete_object(&key).await
            {
                tracing::warn!(object_key = %key, error = %e, "failed to delete unreferenced MinIO object");
            }
            quota
        }
        DataStore::Postgres(pool) => {
            let obj_key: String = sqlx::query_scalar(
                "DELETE FROM personal_documents WHERE id = $1 AND owner_id = $2 RETURNING object_key",
            )
            .bind(doc_id)
            .bind(claims.sub)
            .fetch_optional(pool)
            .await
            .map_err(|e| AppError::Internal(format!("delete document failed: {e}")))?
            .ok_or_else(|| AppError::NotFound("Document not found".to_string()))?;

            pg_cleanup_unreferenced_objects(&state, pool, &[obj_key]).await;
            pg_compute_quota(pool, claims.sub).await?
        }
    };

    let _ = record_audit_event_ex(
        &state.store,
        Some(claims.sub),
        Some(claims.dev),
        "documents.delete",
        AuditCategory::Media,
        AuditSeverity::Info,
        AuditOutcome::Success,
        "personal_document",
        Some(doc_id),
        serde_json::json!({ "remaining_used_bytes": quota.used_bytes }),
    )
    .await;

    Ok(Json(quota))
}

pub async fn download_document(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Path(doc_id): Path<Uuid>,
) -> Result<Json<DocumentDownloadResponse>, AppError> {
    let (doc, object_key, mem_bytes) = match &state.store {
        DataStore::Memory(mem) => {
            mem.get_personal_document_for_download(claims.sub, doc_id)
                .await?
        }
        DataStore::Postgres(pool) => {
            let row = sqlx::query(
                r#"
                SELECT id, folder_id, name, mime_type, size_bytes, sha256,
                       object_key, scan_status, source_attachment_id, created_at, updated_at
                FROM personal_documents
                WHERE id = $1 AND owner_id = $2
                "#,
            )
            .bind(doc_id)
            .bind(claims.sub)
            .fetch_optional(pool)
            .await
            .map_err(|e| AppError::Internal(format!("lookup document failed: {e}")))?
            .ok_or_else(|| AppError::NotFound("Document not found".to_string()))?;

            let obj_key: String = row.get("object_key");
            (document_from_row(&row), obj_key, None)
        }
    };

    if doc.scan_status == "infected" {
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
            .ok_or_else(|| AppError::NotFound("Document content not found in storage".to_string()))?
    } else {
        mem_bytes.ok_or_else(|| AppError::NotFound("Document content not available".to_string()))?
    };

    let _ = record_audit_event_ex(
        &state.store,
        Some(claims.sub),
        Some(claims.dev),
        "documents.download",
        AuditCategory::Media,
        AuditSeverity::Info,
        AuditOutcome::Success,
        "personal_document",
        Some(doc.id),
        serde_json::json!({ "filename": doc.name, "size_bytes": doc.size_bytes }),
    )
    .await;

    Ok(Json(DocumentDownloadResponse {
        id: doc.id,
        name: doc.name,
        mime_type: doc.mime_type,
        size_bytes: doc.size_bytes,
        sha256: doc.sha256,
        scan_status: doc.scan_status,
        content_base64: STANDARD.encode(bytes),
    }))
}

pub async fn document_to_attachment(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Path(doc_id): Path<Uuid>,
) -> Result<Json<DocumentToAttachmentResponse>, AppError> {
    let (attachment_id, doc) = match &state.store {
        DataStore::Memory(mem) => {
            mem.create_attachment_from_document(claims.sub, doc_id)
                .await?
        }
        DataStore::Postgres(pool) => {
            let row = sqlx::query(
                r#"
                SELECT id, folder_id, name, mime_type, size_bytes, sha256,
                       object_key, scan_status, source_attachment_id, created_at, updated_at
                FROM personal_documents
                WHERE id = $1 AND owner_id = $2
                "#,
            )
            .bind(doc_id)
            .bind(claims.sub)
            .fetch_optional(pool)
            .await
            .map_err(|e| AppError::Internal(format!("lookup document failed: {e}")))?
            .ok_or_else(|| AppError::NotFound("Document not found".to_string()))?;

            let doc = document_from_row(&row);
            if doc.scan_status == "infected" {
                return Err(AppError::Forbidden(
                    "This file was flagged as infected and cannot be shared".to_string(),
                ));
            }
            let object_key: String = row.get("object_key");
            let att_id = Uuid::now_v7();
            sqlx::query(
                r#"
                INSERT INTO attachments (
                    id, uploader_id, original_filename, mime_type, size_bytes,
                    sha256, object_key, scan_status, scanned_at
                )
                VALUES ($1, $2, $3, $4, $5, $6, $7, $8, NOW())
                "#,
            )
            .bind(att_id)
            .bind(claims.sub)
            .bind(&doc.name)
            .bind(&doc.mime_type)
            .bind(doc.size_bytes as i64)
            .bind(&doc.sha256)
            .bind(&object_key)
            .bind(&doc.scan_status)
            .execute(pool)
            .await
            .map_err(|e| AppError::Internal(format!("create attachment from document failed: {e}")))?;

            (att_id, doc)
        }
    };

    Ok(Json(DocumentToAttachmentResponse {
        attachment_id,
        file_name: doc.name,
        mime_type: doc.mime_type,
        size_bytes: doc.size_bytes,
        sha256: doc.sha256,
        scan_status: doc.scan_status,
    }))
}

/// Streams a personal document directly from MinIO (or memory fallback) without Base64 overhead.
pub async fn stream_document(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Path(doc_id): Path<Uuid>,
) -> Result<axum::response::Response, AppError> {
    use axum::body::Body;
    use axum::http::{HeaderValue, StatusCode, header};
    use axum::response::Response;

    let (doc, object_key, mem_bytes) = match &state.store {
        DataStore::Memory(mem) => {
            mem.get_personal_document_for_download(claims.sub, doc_id)
                .await?
        }
        DataStore::Postgres(pool) => {
            let row = sqlx::query(
                r#"
                SELECT id, folder_id, name, mime_type, size_bytes, sha256,
                       object_key, scan_status, source_attachment_id, created_at, updated_at
                FROM personal_documents
                WHERE id = $1 AND owner_id = $2
                "#,
            )
            .bind(doc_id)
            .bind(claims.sub)
            .fetch_optional(pool)
            .await
            .map_err(|e| AppError::Internal(format!("lookup document failed: {e}")))?
            .ok_or_else(|| AppError::NotFound("Document not found".to_string()))?;

            let obj_key: String = row.get("object_key");
            (document_from_row(&row), obj_key, None)
        }
    };

    if doc.scan_status == "infected" {
        return Err(AppError::Forbidden(
            "This file was flagged as infected and cannot be downloaded".to_string(),
        ));
    }

    let safe_name = sanitize_object_filename(&doc.name);
    let mut builder = Response::builder()
        .status(StatusCode::OK)
        .header(
            header::CONTENT_TYPE,
            HeaderValue::from_str(&doc.mime_type)
                .unwrap_or_else(|_| HeaderValue::from_static("application/octet-stream")),
        )
        .header(
            header::CONTENT_DISPOSITION,
            HeaderValue::from_str(&format!("attachment; filename=\"{safe_name}\""))
                .unwrap_or_else(|_| HeaderValue::from_static("attachment")),
        )
        .header(
            header::CACHE_CONTROL,
            HeaderValue::from_static("private, max-age=3600"),
        )
        .header(
            header::ETAG,
            HeaderValue::from_str(&format!("\"{}\"", doc.sha256))
                .unwrap_or_else(|_| HeaderValue::from_static("\"doc\"")),
        );

    if let Some(minio) = &state.infra.minio
        && let Some((_m, len, resp)) = minio.get_object_stream(&object_key).await?
    {
        if let Some(cl) = len {
            builder = builder.header(header::CONTENT_LENGTH, cl.to_string());
        }
        return builder
            .body(crate::infra::minio::response_to_stream_body(resp))
            .map_err(|e| AppError::Internal(format!("build document stream failed: {e}")));
    }

    let bytes = mem_bytes
        .ok_or_else(|| AppError::NotFound("Document content not available".to_string()))?;
    builder = builder.header(header::CONTENT_LENGTH, bytes.len().to_string());
    builder
        .body(Body::from(bytes))
        .map_err(|e| AppError::Internal(format!("build document response failed: {e}")))
}
