use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use uuid::Uuid;

/// Default personal document storage quota per user: 100 MiB.
pub const DEFAULT_STORAGE_QUOTA_BYTES: u64 = 100 * 1024 * 1024;
/// Maximum configurable storage quota per user: 100 GiB.
pub const MAX_STORAGE_QUOTA_BYTES: u64 = 100 * 1024 * 1024 * 1024;
/// Maximum single document file size: 25 MiB (fits within 35 MiB JSON base64 body limit).
pub const MAX_DOCUMENT_FILE_BYTES: u64 = 25 * 1024 * 1024;
/// Maximum folder tree nesting depth.
pub const MAX_FOLDER_DEPTH: usize = 10;

pub fn default_storage_quota_bytes() -> u64 {
    DEFAULT_STORAGE_QUOTA_BYTES
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct StorageQuotaDto {
    pub used_bytes: u64,
    pub quota_bytes: u64,
    pub file_count: u64,
    pub folder_count: u64,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct PersonalFolderDto {
    pub id: Uuid,
    pub parent_id: Option<Uuid>,
    pub name: String,
    pub created_at: DateTime<Utc>,
    pub updated_at: DateTime<Utc>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct PersonalDocumentDto {
    pub id: Uuid,
    pub folder_id: Option<Uuid>,
    pub name: String,
    pub mime_type: String,
    pub size_bytes: u64,
    pub sha256: String,
    pub scan_status: String,
    pub source_attachment_id: Option<Uuid>,
    pub created_at: DateTime<Utc>,
    pub updated_at: DateTime<Utc>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct DocumentsWorkspaceDto {
    pub quota: StorageQuotaDto,
    pub folders: Vec<PersonalFolderDto>,
    pub documents: Vec<PersonalDocumentDto>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct CreateFolderRequest {
    pub parent_id: Option<Uuid>,
    pub name: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct UpdateFolderRequest {
    pub name: String,
    pub parent_id: Option<Uuid>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct UploadDocumentRequest {
    pub folder_id: Option<Uuid>,
    pub filename: String,
    pub content_base64: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct SaveFromAttachmentRequest {
    pub attachment_id: Uuid,
    pub folder_id: Option<Uuid>,
    pub filename: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct UpdateDocumentRequest {
    pub name: String,
    pub folder_id: Option<Uuid>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct DocumentDownloadResponse {
    pub id: Uuid,
    pub name: String,
    pub mime_type: String,
    pub size_bytes: u64,
    pub sha256: String,
    pub scan_status: String,
    pub content_base64: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct DocumentToAttachmentResponse {
    pub attachment_id: Uuid,
    pub file_name: String,
    pub mime_type: String,
    pub size_bytes: u64,
    pub sha256: String,
    pub scan_status: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct UpdateUserStorageQuotaRequest {
    pub storage_quota_bytes: u64,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct UpdateUserStorageQuotaResponse {
    pub user_id: Uuid,
    pub storage_quota_bytes: u64,
    pub storage_used_bytes: u64,
}
