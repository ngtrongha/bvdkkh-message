use crate::error::AppError;
use crate::modules::access::{
    EffectiveUserAccess, seed_default_positions, would_create_department_cycle,
};
use crate::security::{
    EnvelopeEncryptor, hash_password_async, sha256_hex, verify_password_async,
};
use chrono::{DateTime, Duration, Utc};
use rand::RngCore;
use shared_protocol::auth::{
    AccountStatus, AdminUserSummary, AuditCategory, AuditChainVerifyResponse, AuditLogDto,
    AuditLogPageResponse, AuditLogSummaryDto, AuditOutcome, AuditSeverity, CreatePositionRequest,
    DeviceRegistration, POS_ADMIN_IT, Permission, PositionDto, ProvisionUserRequest,
    ProvisionUserResponse, UpdateAdminUserRequest, UpdatePositionRequest, UserRole,
    VisibilityScope,
};
use shared_protocol::crypto::{EnvelopePayload, normalize_vietnamese};
use shared_protocol::documents::{
    DEFAULT_STORAGE_QUOTA_BYTES, MAX_FOLDER_DEPTH, MAX_STORAGE_QUOTA_BYTES, PersonalDocumentDto,
    PersonalFolderDto, StorageQuotaDto,
};
use shared_protocol::messaging::{
    ConversationMemberDto, ConversationSummaryDto, ConversationType, MessageKind,
    MessageReactionDto, SyncMessageItem,
};
use shared_protocol::org::{
    CreateDepartmentRequest, DepartmentDto, DepartmentUnitType, PresenceStatus, StaffProfileDto,
    UpdateDepartmentRequest,
};
use std::collections::{HashMap, HashSet};
use std::sync::Arc;
use tokio::sync::RwLock;
use uuid::Uuid;

#[derive(Clone)]
pub struct StoredUser {
    pub id: Uuid,
    pub employee_code: String,
    pub password_hash: Option<String>,
    pub full_name: String,
    pub full_name_normalized: String,
    pub title: String,
    pub department_id: Uuid,
    pub role: UserRole,
    pub position_id: Option<Uuid>,
    pub visibility_scope_override: Option<VisibilityScope>,
    pub visible_department_ids_override: Option<Vec<Uuid>>,
    pub avatar_version: i64,
    pub avatar_object_key: Option<String>,
    pub avatar_mime_type: Option<String>,
    pub presence_preference: PresenceStatus,
    pub status: AccountStatus,
    pub must_change_password: bool,
    pub storage_quota_bytes: u64,
    pub updated_at: DateTime<Utc>,
}

#[derive(Clone)]
pub struct StoredPersonalFolder {
    pub id: Uuid,
    pub owner_id: Uuid,
    pub parent_id: Option<Uuid>,
    pub name: String,
    pub name_normalized: String,
    pub created_at: DateTime<Utc>,
    pub updated_at: DateTime<Utc>,
}

#[derive(Clone)]
pub struct StoredPersonalDocument {
    pub id: Uuid,
    pub owner_id: Uuid,
    pub folder_id: Option<Uuid>,
    pub name: String,
    pub name_normalized: String,
    pub mime_type: String,
    pub size_bytes: u64,
    pub sha256: String,
    pub object_key: String,
    pub scan_status: String,
    pub source_attachment_id: Option<Uuid>,
    pub created_at: DateTime<Utc>,
    pub updated_at: DateTime<Utc>,
}

#[derive(Clone)]
struct StoredAttachment {
    id: Uuid,
    uploader_id: Uuid,
    original_filename: String,
    mime_type: String,
    size_bytes: u64,
    sha256: String,
    object_key: String,
    scan_status: String,
    data: Option<Vec<u8>>,
    message_id: Option<Uuid>,
    conversation_id: Option<Uuid>,
}

#[derive(Clone)]
struct StoredCallSession {
    id: Uuid,
    conversation_id: Uuid,
    room_name: String,
    initiator_id: Uuid,
    media_type: String,
    status: String,
    started_at: DateTime<Utc>,
    ended_at: Option<DateTime<Utc>>,
}

#[derive(Clone)]
struct StoredAvatar {
    mime_type: String,
    data: Vec<u8>,
    #[allow(dead_code)]
    sha256: String,
}

#[derive(Clone)]
struct StoredActivationCode {
    user_id: Uuid,
    code_hash: String,
    expires_at: DateTime<Utc>,
    used_at: Option<DateTime<Utc>>,
}

#[derive(Clone)]
struct StoredDevice {
    user_id: Uuid,
    refresh_token_hash: String,
    token_family_id: Uuid,
    revoked_at: Option<DateTime<Utc>>,
    last_seen_at: DateTime<Utc>,
}

#[derive(Clone)]
struct StoredConversation {
    id: Uuid,
    conv_type: ConversationType,
    title: Option<String>,
    department_id: Option<Uuid>,
    is_e2ee: bool,
    last_seq_id: i64,
    owner_id: Uuid,
    member_ids: HashSet<Uuid>,
    last_message_preview: Option<String>,
    last_message_at: Option<DateTime<Utc>>,
    updated_at: DateTime<Utc>,
}

#[derive(Clone)]
struct StoredMessage {
    id: Uuid,
    conversation_id: Uuid,
    seq_id: i64,
    client_msg_id: Uuid,
    sender_id: Uuid,
    kind: MessageKind,
    envelope: EnvelopePayload,
    search_normalized: Option<String>,
    reply_to_id: Option<Uuid>,
    is_urgent: bool,
    recalled_at: Option<DateTime<Utc>>,
    created_at: DateTime<Utc>,
}

#[derive(Default)]
struct MemoryDb {
    departments: HashMap<Uuid, DepartmentDto>,
    positions: HashMap<Uuid, PositionDto>,
    users: HashMap<Uuid, StoredUser>,
    avatars: HashMap<Uuid, StoredAvatar>,
    employee_code_index: HashMap<String, Uuid>,
    activation_codes: Vec<StoredActivationCode>,
    devices: HashMap<(Uuid, Uuid), StoredDevice>,
    conversations: HashMap<Uuid, StoredConversation>,
    read_cursors: HashMap<(Uuid, Uuid), i64>,
    messages: Vec<StoredMessage>,
    reactions: HashSet<(Uuid, Uuid, String)>,
    message_acks: HashMap<(Uuid, Uuid), DateTime<Utc>>,
    attachments: HashMap<Uuid, StoredAttachment>,
    personal_folders: HashMap<Uuid, StoredPersonalFolder>,
    personal_documents: HashMap<Uuid, StoredPersonalDocument>,
    object_blobs: HashMap<String, Vec<u8>>,
    call_sessions: HashMap<String, StoredCallSession>,
    audit_logs: Vec<AuditLogDto>,
}

pub fn generate_hex_token(byte_len: usize) -> String {
    let mut bytes = vec![0u8; byte_len];
    rand::thread_rng().fill_bytes(&mut bytes);
    hex::encode(bytes)
}

#[derive(Clone)]
pub struct MemoryStore {
    inner: Arc<RwLock<MemoryDb>>,
}

pub struct AuthUserRecord {
    pub user_id: Uuid,
    pub employee_code: String,
    pub full_name: String,
    pub role: UserRole,
    pub must_change_password: bool,
    pub refresh_token: String,
}

impl Default for MemoryStore {
    fn default() -> Self {
        Self::new()
    }
}

impl MemoryStore {
    pub fn new() -> Self {
        Self {
            inner: Arc::new(RwLock::new(MemoryDb::default())),
        }
    }

    fn ensure_positions_seeded(db: &mut MemoryDb) {
        if db.positions.is_empty() {
            for pos in seed_default_positions() {
                db.positions.insert(pos.id, pos);
            }
        }
    }

    fn ensure_dept_counts(db: &MemoryDb, dept: &mut DepartmentDto) {
        dept.staff_count = db
            .users
            .values()
            .filter(|u| u.department_id == dept.id && u.status != AccountStatus::Deactivated)
            .count() as u32;
    }

    /// Seeds hospital departments, system positions, and development bootstrap admin account
    /// (`ADMIN001` / `Admin#2026!`). Never called in `APP_ENV=production`.
    pub async fn seed_dev_defaults(&self, envelope: &EnvelopeEncryptor) -> Result<(), AppError> {
        let mut db = self.inner.write().await;
        Self::ensure_positions_seeded(&mut db);
        if !db.departments.is_empty() {
            return Ok(());
        }

        let now = Utc::now();
        let bgd_id = Uuid::now_v7();
        let cc_id = Uuid::now_v7();
        let noi_id = Uuid::now_v7();
        let cdha_id = Uuid::now_v7();
        let cntt_id = Uuid::now_v7();
        let ttxn_id = Uuid::now_v7();

        let depts = vec![
            DepartmentDto {
                id: bgd_id,
                parent_id: None,
                code: "BGD".to_string(),
                name: "Ban Giám đốc".to_string(),
                sort_order: 1,
                unit_type: DepartmentUnitType::Board,
                description: "Ban lãnh đạo bệnh viện".to_string(),
                is_active: true,
                staff_count: 0,
            },
            DepartmentDto {
                id: cc_id,
                parent_id: Some(bgd_id),
                code: "CC".to_string(),
                name: "Khoa Cấp cứu".to_string(),
                sort_order: 2,
                unit_type: DepartmentUnitType::Khoa,
                description: "Tiếp nhận và xử trí cấp cứu 24/7".to_string(),
                is_active: true,
                staff_count: 0,
            },
            DepartmentDto {
                id: noi_id,
                parent_id: Some(bgd_id),
                code: "NOI".to_string(),
                name: "Khoa Nội Tổng hợp".to_string(),
                sort_order: 3,
                unit_type: DepartmentUnitType::Khoa,
                description: "Điều trị nội khoa tổng hợp".to_string(),
                is_active: true,
                staff_count: 0,
            },
            DepartmentDto {
                id: cdha_id,
                parent_id: Some(bgd_id),
                code: "CDHA".to_string(),
                name: "Khoa Chẩn đoán Hình ảnh".to_string(),
                sort_order: 4,
                unit_type: DepartmentUnitType::Khoa,
                description: "X-Quang, CT, MRI và siêu âm".to_string(),
                is_active: true,
                staff_count: 0,
            },
            DepartmentDto {
                id: cntt_id,
                parent_id: Some(bgd_id),
                code: "CNTT".to_string(),
                name: "Phòng Công nghệ Thông tin".to_string(),
                sort_order: 5,
                unit_type: DepartmentUnitType::Phong,
                description: "Quản trị hạ tầng LAN, bảo mật và phần mềm nội bộ".to_string(),
                is_active: true,
                staff_count: 0,
            },
            DepartmentDto {
                id: ttxn_id,
                parent_id: Some(bgd_id),
                code: "TTXN".to_string(),
                name: "Trung tâm Xét nghiệm".to_string(),
                sort_order: 6,
                unit_type: DepartmentUnitType::TrungTam,
                description: "Xét nghiệm huyết học, sinh hóa và vi sinh".to_string(),
                is_active: true,
                staff_count: 0,
            },
        ];

        for d in depts {
            db.departments.insert(d.id, d);
        }

        let admin_id = Uuid::now_v7();
        let admin_hash = hash_password_async("Admin#2026!".to_string()).await?;
        let admin_user = StoredUser {
            id: admin_id,
            employee_code: "ADMIN001".to_string(),
            password_hash: Some(admin_hash),
            full_name: "Quản trị viên CNTT".to_string(),
            full_name_normalized: normalize_vietnamese("Quản trị viên CNTT"),
            title: "Trưởng phòng CNTT".to_string(),
            department_id: cntt_id,
            role: UserRole::Admin,
            position_id: Some(POS_ADMIN_IT),
            visibility_scope_override: None,
            visible_department_ids_override: None,
            avatar_version: 0,
            avatar_object_key: None,
            avatar_mime_type: None,
            presence_preference: PresenceStatus::Online,
            status: AccountStatus::Active,
            must_change_password: false,
            storage_quota_bytes: DEFAULT_STORAGE_QUOTA_BYTES,
            updated_at: now,
        };
        db.employee_code_index
            .insert(admin_user.employee_code.clone(), admin_id);
        db.users.insert(admin_id, admin_user);

        // Seed a sample department room with an envelope-encrypted welcome message
        let conv_id = Uuid::now_v7();
        let welcome = "Chào mừng đến hệ thống trao đổi nội bộ BVDKKH (mạng LAN cách ly 100%).";
        let payload = envelope.encrypt(welcome.as_bytes())?;
        let mut members = HashSet::new();
        members.insert(admin_id);
        db.conversations.insert(
            conv_id,
            StoredConversation {
                id: conv_id,
                conv_type: ConversationType::Department,
                title: Some("Thông báo toàn viện".to_string()),
                department_id: Some(bgd_id),
                is_e2ee: false,
                last_seq_id: 1,
                owner_id: admin_id,
                member_ids: members,
                last_message_preview: Some(welcome.to_string()),
                last_message_at: Some(now),
                updated_at: now,
            },
        );
        db.messages.push(StoredMessage {
            id: Uuid::now_v7(),
            conversation_id: conv_id,
            seq_id: 1,
            client_msg_id: Uuid::now_v7(),
            sender_id: admin_id,
            kind: MessageKind::Text,
            envelope: payload,
            search_normalized: Some(normalize_vietnamese(welcome)),
            reply_to_id: None,
            is_urgent: false,
            recalled_at: None,
            created_at: now,
        });

        Ok(())
    }

    pub async fn get_user_by_id(&self, user_id: Uuid) -> Option<StoredUser> {
        self.inner.read().await.users.get(&user_id).cloned()
    }

    pub async fn resolve_user_access(&self, user_id: Uuid) -> Result<EffectiveUserAccess, AppError> {
        let mut db = self.inner.write().await;
        Self::ensure_positions_seeded(&mut db);
        let user = db
            .users
            .get(&user_id)
            .cloned()
            .ok_or_else(|| AppError::Unauthorized("User not found".to_string()))?;

        let pos = user
            .position_id
            .and_then(|pid| db.positions.get(&pid).cloned());
        let mut permissions: HashSet<Permission> = pos
            .as_ref()
            .map(|p| p.permissions.iter().copied().collect())
            .unwrap_or_default();
        if user.role.is_admin() {
            permissions.extend(Permission::all());
        }

        let effective_scope = if user.role.is_admin() || permissions.contains(&Permission::ViewAllUsers)
        {
            VisibilityScope::AllHospital
        } else if let Some(s) = user.visibility_scope_override {
            s
        } else if let Some(ref p) = pos {
            p.default_visibility_scope
        } else {
            VisibilityScope::SameDepartment
        };

        let effective_visible_department_ids: HashSet<Uuid> =
            if let Some(ids) = &user.visible_department_ids_override {
                ids.iter().copied().collect()
            } else if let Some(ref p) = pos {
                p.default_visible_department_ids.iter().copied().collect()
            } else {
                HashSet::new()
            };

        Ok(EffectiveUserAccess {
            user_id: user.id,
            employee_code: user.employee_code,
            full_name: user.full_name,
            title: user.title,
            role: user.role,
            department_id: user.department_id,
            position_id: user.position_id,
            position_name: pos.map(|p| p.name).unwrap_or_default(),
            permissions,
            effective_scope,
            effective_visible_department_ids,
            avatar_version: user.avatar_version,
            presence_preference: user.presence_preference,
        })
    }

    pub async fn set_presence_preference(
        &self,
        user_id: Uuid,
        presence: PresenceStatus,
    ) -> Result<(), AppError> {
        let mut db = self.inner.write().await;
        let user = db
            .users
            .get_mut(&user_id)
            .ok_or_else(|| AppError::NotFound("User not found".to_string()))?;
        user.presence_preference = presence;
        user.updated_at = Utc::now();
        Ok(())
    }

    pub async fn update_my_profile(
        &self,
        user_id: Uuid,
        full_name: &str,
        title: &str,
    ) -> Result<(), AppError> {
        let mut db = self.inner.write().await;
        let user = db
            .users
            .get_mut(&user_id)
            .ok_or_else(|| AppError::NotFound("User not found".to_string()))?;
        user.full_name = full_name.trim().to_string();
        user.full_name_normalized = normalize_vietnamese(&user.full_name);
        user.title = title.trim().to_string();
        user.updated_at = Utc::now();
        Ok(())
    }

    pub async fn change_my_password(
        &self,
        user_id: Uuid,
        current_password: &str,
        new_password_hash: String,
    ) -> Result<(), AppError> {
        let stored_hash = {
            let db = self.inner.read().await;
            let user = db
                .users
                .get(&user_id)
                .ok_or_else(|| AppError::NotFound("User not found".to_string()))?;
            user.password_hash
                .clone()
                .ok_or_else(|| AppError::Unauthorized("Password not set for account".to_string()))?
        };
        if !verify_password_async(current_password.to_string(), stored_hash).await? {
            return Err(AppError::Unauthorized("Current password is incorrect".to_string()));
        }
        let mut db = self.inner.write().await;
        let user = db
            .users
            .get_mut(&user_id)
            .ok_or_else(|| AppError::NotFound("User not found".to_string()))?;
        user.password_hash = Some(new_password_hash);
        user.must_change_password = false;
        user.updated_at = Utc::now();
        Ok(())
    }

    pub async fn peek_next_avatar_version(
        &self,
        user_id: Uuid,
    ) -> Result<(i64, Option<String>), AppError> {
        let db = self.inner.read().await;
        let user = db
            .users
            .get(&user_id)
            .ok_or_else(|| AppError::NotFound("User not found".to_string()))?;
        Ok((user.avatar_version + 1, user.avatar_object_key.clone()))
    }

    pub async fn set_user_avatar_object(
        &self,
        user_id: Uuid,
        version: i64,
        mime_type: &str,
        object_key: String,
    ) -> Result<(), AppError> {
        let mut db = self.inner.write().await;
        let user = db
            .users
            .get_mut(&user_id)
            .ok_or_else(|| AppError::NotFound("User not found".to_string()))?;
        user.avatar_version = version;
        user.avatar_object_key = Some(object_key);
        user.avatar_mime_type = Some(mime_type.to_string());
        user.updated_at = Utc::now();
        db.avatars.remove(&user_id);
        Ok(())
    }

    pub async fn get_user_avatar_object(
        &self,
        user_id: Uuid,
    ) -> Option<(i64, String, String)> {
        let db = self.inner.read().await;
        let user = db.users.get(&user_id)?;
        let key = user.avatar_object_key.clone()?;
        let mime = user.avatar_mime_type.clone().unwrap_or_default();
        Some((user.avatar_version, mime, key))
    }

    pub async fn set_user_avatar(
        &self,
        user_id: Uuid,
        mime_type: &str,
        data: Vec<u8>,
        sha256: String,
    ) -> Result<i64, AppError> {
        let mut db = self.inner.write().await;
        let version = {
            let user = db
                .users
                .get_mut(&user_id)
                .ok_or_else(|| AppError::NotFound("User not found".to_string()))?;
            user.avatar_version += 1;
            user.avatar_object_key = None;
            user.avatar_mime_type = Some(mime_type.to_string());
            user.updated_at = Utc::now();
            user.avatar_version
        };
        db.avatars.insert(
            user_id,
            StoredAvatar {
                mime_type: mime_type.to_string(),
                data,
                sha256,
            },
        );
        Ok(version)
    }

    pub async fn delete_user_avatar(&self, user_id: Uuid) -> Result<Option<String>, AppError> {
        let mut db = self.inner.write().await;
        let user = db
            .users
            .get_mut(&user_id)
            .ok_or_else(|| AppError::NotFound("User not found".to_string()))?;
        let old_key = user.avatar_object_key.take();
        user.avatar_mime_type = None;
        user.avatar_version = 0;
        user.updated_at = Utc::now();
        db.avatars.remove(&user_id);
        Ok(old_key)
    }

    pub async fn get_user_avatar(&self, user_id: Uuid) -> Option<(i64, String, Vec<u8>)> {
        let db = self.inner.read().await;
        let user = db.users.get(&user_id)?;
        let avatar = db.avatars.get(&user_id)?;
        Some((user.avatar_version, avatar.mime_type.clone(), avatar.data.clone()))
    }

    pub async fn shares_conversation(&self, user_a: Uuid, user_b: Uuid) -> bool {
        let db = self.inner.read().await;
        db.conversations.values().any(|c| {
            !(c.conv_type == ConversationType::Department
                && c.title.as_deref() == Some("Thông báo toàn viện"))
                && c.member_ids.contains(&user_a)
                && c.member_ids.contains(&user_b)
        })
    }

    pub async fn login(
        &self,
        employee_code: &str,
        password: &str,
        device: &DeviceRegistration,
    ) -> Result<AuthUserRecord, AppError> {
        let code = employee_code.trim().to_uppercase();
        let (user_id, user, hash) = {
            let mut db = self.inner.write().await;
            Self::ensure_positions_seeded(&mut db);
            let user_id = *db
                .employee_code_index
                .get(&code)
                .ok_or_else(|| AppError::Unauthorized("Invalid credentials".to_string()))?;
            let user = db
                .users
                .get(&user_id)
                .cloned()
                .ok_or_else(|| AppError::Unauthorized("Invalid credentials".to_string()))?;

            if user.status != AccountStatus::Active {
                return Err(AppError::Forbidden(
                    "Account is not active. Please contact IT Admin.".to_string(),
                ));
            }
            let hash = user.password_hash.clone().ok_or_else(|| {
                AppError::Forbidden("Account requires activation first".to_string())
            })?;
            (user_id, user, hash)
        };
        if !verify_password_async(password.to_string(), hash).await? {
            return Err(AppError::Unauthorized("Invalid credentials".to_string()));
        }

        let mut db = self.inner.write().await;
        let refresh_token = generate_hex_token(32);
        let refresh_hash = sha256_hex(refresh_token.as_bytes());
        db.devices.insert(
            (user_id, device.device_id),
            StoredDevice {
                user_id,
                refresh_token_hash: refresh_hash,
                token_family_id: Uuid::now_v7(),
                revoked_at: None,
                last_seen_at: Utc::now(),
            },
        );

        Ok(AuthUserRecord {
            user_id,
            employee_code: user.employee_code,
            full_name: user.full_name,
            role: user.role,
            must_change_password: user.must_change_password,
            refresh_token,
        })
    }

    pub async fn activate(
        &self,
        employee_code: &str,
        activation_code: &str,
        new_password_hash: String,
        device: &DeviceRegistration,
    ) -> Result<AuthUserRecord, AppError> {
        let code = employee_code.trim().to_uppercase();
        let code_hash = sha256_hex(activation_code.trim().as_bytes());
        let now = Utc::now();

        let mut db = self.inner.write().await;
        Self::ensure_positions_seeded(&mut db);
        let user_id = *db
            .employee_code_index
            .get(&code)
            .ok_or_else(|| AppError::Unauthorized("Invalid activation request".to_string()))?;

        let matching = db
            .activation_codes
            .iter_mut()
            .find(|c| c.user_id == user_id && c.code_hash == code_hash)
            .ok_or_else(|| {
                AppError::Unauthorized("Invalid or expired activation code".to_string())
            })?;

        if matching.used_at.is_some() || matching.expires_at < now {
            return Err(AppError::Unauthorized(
                "Invalid or expired activation code".to_string(),
            ));
        }
        matching.used_at = Some(now);

        let user = db
            .users
            .get_mut(&user_id)
            .ok_or_else(|| AppError::Unauthorized("Invalid activation request".to_string()))?;
        user.password_hash = Some(new_password_hash);
        user.status = AccountStatus::Active;
        user.must_change_password = false;
        user.updated_at = now;
        let full_name = user.full_name.clone();
        let role = user.role;
        let emp = user.employee_code.clone();

        let refresh_token = generate_hex_token(32);
        let refresh_hash = sha256_hex(refresh_token.as_bytes());
        db.devices.insert(
            (user_id, device.device_id),
            StoredDevice {
                user_id,
                refresh_token_hash: refresh_hash,
                token_family_id: Uuid::now_v7(),
                revoked_at: None,
                last_seen_at: now,
            },
        );

        Ok(AuthUserRecord {
            user_id,
            employee_code: emp,
            full_name,
            role,
            must_change_password: false,
            refresh_token,
        })
    }

    pub async fn refresh(
        &self,
        device_id: Uuid,
        presented_refresh: &str,
    ) -> Result<AuthUserRecord, (Uuid, AppError)> {
        let presented_hash = sha256_hex(presented_refresh.trim().as_bytes());
        let now = Utc::now();
        let mut db = self.inner.write().await;

        let key = db
            .devices
            .iter()
            .filter(|((_, d_id), _)| *d_id == device_id)
            .max_by_key(|(_, entry)| {
                (
                    entry.refresh_token_hash == presented_hash,
                    entry.revoked_at.is_none(),
                    entry.last_seen_at,
                )
            })
            .map(|(k, _)| *k)
            .ok_or_else(|| {
                (
                    Uuid::nil(),
                    AppError::Unauthorized("Invalid refresh session".to_string()),
                )
            })?;

        let device = db.devices.get(&key).cloned().expect("device exists");
        if device.revoked_at.is_some() || device.refresh_token_hash != presented_hash {
            let family = device.token_family_id;
            for entry in db.devices.values_mut() {
                if entry.user_id == device.user_id && entry.token_family_id == family {
                    entry.revoked_at = Some(now);
                }
            }
            return Err((
                device.user_id,
                AppError::Unauthorized("Session revoked".to_string()),
            ));
        }

        let user = db.users.get(&device.user_id).cloned().ok_or_else(|| {
            (
                device.user_id,
                AppError::Unauthorized("Account not found".to_string()),
            )
        })?;
        if user.status != AccountStatus::Active {
            return Err((
                device.user_id,
                AppError::Forbidden("Account is not active".to_string()),
            ));
        }

        let new_refresh = generate_hex_token(32);
        let new_hash = sha256_hex(new_refresh.as_bytes());
        if let Some(entry) = db.devices.get_mut(&key) {
            entry.refresh_token_hash = new_hash;
            entry.last_seen_at = now;
        }

        Ok(AuthUserRecord {
            user_id: user.id,
            employee_code: user.employee_code,
            full_name: user.full_name,
            role: user.role,
            must_change_password: user.must_change_password,
            refresh_token: new_refresh,
        })
    }

    pub async fn logout(&self, user_id: Uuid, device_id: Uuid) {
        let mut db = self.inner.write().await;
        if let Some(entry) = db.devices.get_mut(&(user_id, device_id)) {
            entry.revoked_at = Some(Utc::now());
        }
    }

    pub async fn provision_user(
        &self,
        req: &ProvisionUserRequest,
    ) -> Result<ProvisionUserResponse, AppError> {
        let employee_code = req.employee_code.trim().to_uppercase();
        if employee_code.is_empty() || req.full_name.trim().is_empty() {
            return Err(AppError::BadRequest(
                "employee_code and full_name are required".to_string(),
            ));
        }

        let mut db = self.inner.write().await;
        Self::ensure_positions_seeded(&mut db);
        if !db.departments.contains_key(&req.department_id) {
            return Err(AppError::BadRequest("Department not found".to_string()));
        }
        if db.employee_code_index.contains_key(&employee_code) {
            return Err(AppError::Conflict("Employee code already exists".to_string()));
        }

        let position_id = req.position_id.unwrap_or_else(|| req.role.default_position_id());
        if !db.positions.contains_key(&position_id) {
            return Err(AppError::BadRequest("Position not found".to_string()));
        }

        let now = Utc::now();
        let user_id = Uuid::now_v7();
        let activation_code = generate_hex_token(6).to_uppercase();
        let expires_at =
            now + Duration::hours(i64::from(req.activation_ttl_hours.unwrap_or(24).clamp(1, 168)));

        let quota_bytes = req.storage_quota_bytes.unwrap_or(DEFAULT_STORAGE_QUOTA_BYTES);
        if quota_bytes > MAX_STORAGE_QUOTA_BYTES {
            return Err(AppError::BadRequest(
                "storage_quota_bytes exceeds maximum allowed limit".to_string(),
            ));
        }

        let user = StoredUser {
            id: user_id,
            employee_code: employee_code.clone(),
            password_hash: None,
            full_name: req.full_name.trim().to_string(),
            full_name_normalized: normalize_vietnamese(&req.full_name),
            title: req.title.trim().to_string(),
            department_id: req.department_id,
            role: req.role,
            position_id: Some(position_id),
            visibility_scope_override: req.visibility_scope_override,
            visible_department_ids_override: req.visible_department_ids_override.clone(),
            avatar_version: 0,
            avatar_object_key: None,
            avatar_mime_type: None,
            presence_preference: PresenceStatus::Online,
            status: AccountStatus::PendingActivation,
            must_change_password: true,
            storage_quota_bytes: quota_bytes,
            updated_at: now,
        };
        db.employee_code_index.insert(employee_code.clone(), user_id);
        db.users.insert(user_id, user);
        db.activation_codes.push(StoredActivationCode {
            user_id,
            code_hash: sha256_hex(activation_code.as_bytes()),
            expires_at,
            used_at: None,
        });

        // Auto-join hospital announcement room and the user's own department room
        for conv in db.conversations.values_mut() {
            if conv.conv_type == ConversationType::Department
                && (conv.title.as_deref() == Some("Thông báo toàn viện")
                    || conv.department_id == Some(req.department_id))
            {
                conv.member_ids.insert(user_id);
            }
        }

        Ok(ProvisionUserResponse {
            user_id,
            employee_code,
            activation_code,
            expires_at,
        })
    }

    pub async fn update_user(
        &self,
        user_id: Uuid,
        req: &UpdateAdminUserRequest,
    ) -> Result<AdminUserSummary, AppError> {
        let mut db = self.inner.write().await;
        Self::ensure_positions_seeded(&mut db);
        if req.full_name.trim().is_empty() {
            return Err(AppError::BadRequest("full_name is required".to_string()));
        }
        if !db.departments.contains_key(&req.department_id) {
            return Err(AppError::BadRequest("Department not found".to_string()));
        }
        let position_id = req.position_id.unwrap_or_else(|| req.role.default_position_id());
        if !db.positions.contains_key(&position_id) {
            return Err(AppError::BadRequest("Position not found".to_string()));
        }

        let old_dept_id = {
            let user = db
                .users
                .get_mut(&user_id)
                .ok_or_else(|| AppError::NotFound("User not found".to_string()))?;
            let old_dept = user.department_id;
            user.full_name = req.full_name.trim().to_string();
            user.full_name_normalized = normalize_vietnamese(&req.full_name);
            user.title = req.title.trim().to_string();
            user.department_id = req.department_id;
            user.role = req.role;
            user.position_id = Some(position_id);
            user.visibility_scope_override = req.visibility_scope_override;
            user.visible_department_ids_override = req.visible_department_ids_override.clone();
            user.updated_at = Utc::now();
            old_dept
        };

        if old_dept_id != req.department_id {
            for conv in db.conversations.values_mut() {
                if conv.conv_type == ConversationType::Department
                    && conv.title.as_deref() != Some("Thông báo toàn viện")
                {
                    if conv.department_id == Some(old_dept_id) {
                        conv.member_ids.remove(&user_id);
                    }
                    if conv.department_id == Some(req.department_id) {
                        conv.member_ids.insert(user_id);
                    }
                }
            }
        }

        let user = db.users.get(&user_id).expect("user exists");
        Ok(Self::build_admin_summary(&db, user))
    }

    fn build_admin_summary(db: &MemoryDb, u: &StoredUser) -> AdminUserSummary {
        let dept_name = db
            .departments
            .get(&u.department_id)
            .map(|d| d.name.clone())
            .unwrap_or_default();
        let pos = u.position_id.and_then(|pid| db.positions.get(&pid));
        let position_name = pos.map(|p| p.name.clone()).unwrap_or_default();
        let effective_visibility_scope = if u.role.is_admin()
            || pos
                .map(|p| p.permissions.contains(&Permission::ViewAllUsers))
                .unwrap_or(false)
        {
            VisibilityScope::AllHospital
        } else {
            u.visibility_scope_override
                .or_else(|| pos.map(|p| p.default_visibility_scope))
                .unwrap_or(VisibilityScope::SameDepartment)
        };
        let active_devices = db
            .devices
            .values()
            .filter(|d| d.user_id == u.id && d.revoked_at.is_none())
            .count() as u32;
        let storage_used_bytes: u64 = db
            .personal_documents
            .values()
            .filter(|doc| doc.owner_id == u.id)
            .map(|doc| doc.size_bytes)
            .sum();
        AdminUserSummary {
            id: u.id,
            employee_code: u.employee_code.clone(),
            full_name: u.full_name.clone(),
            title: u.title.clone(),
            department_id: u.department_id,
            department_name: dept_name,
            role: u.role,
            status: u.status,
            active_devices,
            updated_at: u.updated_at,
            position_id: u.position_id,
            position_name,
            visibility_scope_override: u.visibility_scope_override,
            visible_department_ids_override: u.visible_department_ids_override.clone(),
            effective_visibility_scope,
            avatar_version: u.avatar_version,
            presence: PresenceStatus::Offline,
            storage_quota_bytes: u.storage_quota_bytes,
            storage_used_bytes,
        }
    }

    pub async fn reset_activation(
        &self,
        user_id: Uuid,
        ttl_hours: u32,
    ) -> Result<ProvisionUserResponse, AppError> {
        let mut db = self.inner.write().await;
        let emp = db
            .users
            .get(&user_id)
            .map(|u| u.employee_code.clone())
            .ok_or_else(|| AppError::NotFound("User not found".to_string()))?;

        let now = Utc::now();
        for c in db.activation_codes.iter_mut() {
            if c.user_id == user_id && c.used_at.is_none() {
                c.used_at = Some(now);
            }
        }
        let activation_code = generate_hex_token(6).to_uppercase();
        let expires_at = now + Duration::hours(i64::from(ttl_hours.clamp(1, 168)));
        db.activation_codes.push(StoredActivationCode {
            user_id,
            code_hash: sha256_hex(activation_code.as_bytes()),
            expires_at,
            used_at: None,
        });
        if let Some(u) = db.users.get_mut(&user_id) {
            u.status = AccountStatus::PendingActivation;
            u.must_change_password = true;
            u.updated_at = now;
        }
        Ok(ProvisionUserResponse {
            user_id,
            employee_code: emp,
            activation_code,
            expires_at,
        })
    }

    pub async fn update_user_status(
        &self,
        user_id: Uuid,
        status: AccountStatus,
    ) -> Result<(), AppError> {
        let mut db = self.inner.write().await;
        let user = db
            .users
            .get_mut(&user_id)
            .ok_or_else(|| AppError::NotFound("User not found".to_string()))?;
        user.status = status;
        user.updated_at = Utc::now();
        Ok(())
    }

    pub async fn revoke_user_sessions(&self, user_id: Uuid) -> u64 {
        let mut db = self.inner.write().await;
        let now = Utc::now();
        let mut count = 0u64;
        for entry in db.devices.values_mut() {
            if entry.user_id == user_id && entry.revoked_at.is_none() {
                entry.revoked_at = Some(now);
                count += 1;
            }
        }
        count
    }

    pub async fn list_admin_users(&self) -> Vec<AdminUserSummary> {
        let mut db = self.inner.write().await;
        Self::ensure_positions_seeded(&mut db);
        let mut out: Vec<AdminUserSummary> = db
            .users
            .values()
            .map(|u| Self::build_admin_summary(&db, u))
            .collect();
        out.sort_by(|a, b| a.employee_code.cmp(&b.employee_code));
        out
    }

    pub async fn create_department(
        &self,
        creator_id: Uuid,
        req: &CreateDepartmentRequest,
    ) -> Result<DepartmentDto, AppError> {
        let code = req.code.trim().to_uppercase();
        if code.is_empty() || req.name.trim().is_empty() {
            return Err(AppError::BadRequest(
                "department code and name are required".to_string(),
            ));
        }
        let mut db = self.inner.write().await;
        if db.departments.values().any(|d| d.code == code) {
            return Err(AppError::Conflict("Department code already exists".to_string()));
        }
        if let Some(pid) = req.parent_id
            && !db.departments.contains_key(&pid)
        {
            return Err(AppError::BadRequest("Parent department not found".to_string()));
        }
        let dto = DepartmentDto {
            id: Uuid::now_v7(),
            parent_id: req.parent_id,
            code,
            name: req.name.trim().to_string(),
            sort_order: req.sort_order.unwrap_or(0),
            unit_type: req.unit_type,
            description: req.description.trim().to_string(),
            is_active: req.is_active.unwrap_or(true),
            staff_count: 0,
        };
        db.departments.insert(dto.id, dto.clone());

        if req.auto_create_room.unwrap_or(true) {
            let now = Utc::now();
            let mut members = HashSet::new();
            members.insert(creator_id);
            let conv_id = Uuid::now_v7();
            db.conversations.insert(
                conv_id,
                StoredConversation {
                    id: conv_id,
                    conv_type: ConversationType::Department,
                    title: Some(dto.name.clone()),
                    department_id: Some(dto.id),
                    is_e2ee: false,
                    last_seq_id: 0,
                    owner_id: creator_id,
                    member_ids: members,
                    last_message_preview: None,
                    last_message_at: None,
                    updated_at: now,
                },
            );
        }

        Ok(dto)
    }

    pub async fn update_department(
        &self,
        dept_id: Uuid,
        req: &UpdateDepartmentRequest,
    ) -> Result<DepartmentDto, AppError> {
        let code = req.code.trim().to_uppercase();
        if code.is_empty() || req.name.trim().is_empty() {
            return Err(AppError::BadRequest(
                "department code and name are required".to_string(),
            ));
        }
        let mut db = self.inner.write().await;
        if !db.departments.contains_key(&dept_id) {
            return Err(AppError::NotFound("Department not found".to_string()));
        }
        if db
            .departments
            .values()
            .any(|d| d.id != dept_id && d.code == code)
        {
            return Err(AppError::Conflict("Department code already exists".to_string()));
        }
        if let Some(pid) = req.parent_id
            && !db.departments.contains_key(&pid)
        {
            return Err(AppError::BadRequest("Parent department not found".to_string()));
        }
        let all_depts: Vec<DepartmentDto> = db.departments.values().cloned().collect();
        if would_create_department_cycle(&all_depts, dept_id, req.parent_id) {
            return Err(AppError::BadRequest(
                "Cannot assign parent department that creates a cycle".to_string(),
            ));
        }

        let new_name = req.name.trim().to_string();
        let mut updated = {
            let entry = db.departments.get_mut(&dept_id).expect("dept exists");
            entry.parent_id = req.parent_id;
            entry.code = code;
            entry.name = new_name.clone();
            entry.unit_type = req.unit_type;
            entry.description = req.description.trim().to_string();
            entry.sort_order = req.sort_order.unwrap_or(entry.sort_order);
            entry.is_active = req.is_active.unwrap_or(entry.is_active);
            entry.clone()
        };
        for conv in db.conversations.values_mut() {
            if conv.conv_type == ConversationType::Department
                && conv.department_id == Some(dept_id)
                && conv.title.as_deref() != Some("Thông báo toàn viện")
            {
                conv.title = Some(new_name.clone());
            }
        }
        Self::ensure_dept_counts(&db, &mut updated);
        Ok(updated)
    }

    pub async fn delete_department(&self, dept_id: Uuid) -> Result<(), AppError> {
        let mut db = self.inner.write().await;
        if !db.departments.contains_key(&dept_id) {
            return Err(AppError::NotFound("Department not found".to_string()));
        }
        if db.users.values().any(|u| u.department_id == dept_id) {
            return Err(AppError::Conflict(
                "Cannot delete department that still has assigned staff".to_string(),
            ));
        }
        if db.departments.values().any(|d| d.parent_id == Some(dept_id)) {
            return Err(AppError::Conflict(
                "Cannot delete department that still has child units".to_string(),
            ));
        }
        db.departments.remove(&dept_id);
        Ok(())
    }

    pub async fn list_departments(&self, include_inactive: bool) -> Vec<DepartmentDto> {
        let db = self.inner.read().await;
        let mut items: Vec<DepartmentDto> = db
            .departments
            .values()
            .filter(|d| include_inactive || d.is_active)
            .cloned()
            .collect();
        for d in &mut items {
            Self::ensure_dept_counts(&db, d);
        }
        items.sort_by(|a, b| a.sort_order.cmp(&b.sort_order).then(a.name.cmp(&b.name)));
        items
    }

    pub async fn list_positions(&self) -> Vec<PositionDto> {
        let mut db = self.inner.write().await;
        Self::ensure_positions_seeded(&mut db);
        let mut items: Vec<PositionDto> = db
            .positions
            .values()
            .map(|p| {
                let mut cloned = p.clone();
                cloned.user_count = db
                    .users
                    .values()
                    .filter(|u| u.position_id == Some(p.id))
                    .count() as u32;
                cloned
            })
            .collect();
        items.sort_by(|a, b| a.level.cmp(&b.level).then(a.name.cmp(&b.name)));
        items
    }

    pub async fn create_position(
        &self,
        req: &CreatePositionRequest,
    ) -> Result<PositionDto, AppError> {
        let code = req.code.trim().to_uppercase();
        if code.is_empty() || req.name.trim().is_empty() {
            return Err(AppError::BadRequest(
                "position code and name are required".to_string(),
            ));
        }
        let mut db = self.inner.write().await;
        Self::ensure_positions_seeded(&mut db);
        if db.positions.values().any(|p| p.code == code) {
            return Err(AppError::Conflict("Position code already exists".to_string()));
        }
        let dto = PositionDto {
            id: Uuid::now_v7(),
            code,
            name: req.name.trim().to_string(),
            description: req.description.trim().to_string(),
            level: req.level.unwrap_or(100),
            is_system: false,
            permissions: req.permissions.clone(),
            default_visibility_scope: req.default_visibility_scope,
            default_visible_department_ids: req.default_visible_department_ids.clone(),
            user_count: 0,
        };
        db.positions.insert(dto.id, dto.clone());
        Ok(dto)
    }

    pub async fn update_position(
        &self,
        pos_id: Uuid,
        req: &UpdatePositionRequest,
    ) -> Result<PositionDto, AppError> {
        let code = req.code.trim().to_uppercase();
        if code.is_empty() || req.name.trim().is_empty() {
            return Err(AppError::BadRequest(
                "position code and name are required".to_string(),
            ));
        }
        let mut db = self.inner.write().await;
        Self::ensure_positions_seeded(&mut db);
        let existing = db
            .positions
            .get(&pos_id)
            .cloned()
            .ok_or_else(|| AppError::NotFound("Position not found".to_string()))?;
        if db
            .positions
            .values()
            .any(|p| p.id != pos_id && p.code == code)
        {
            return Err(AppError::Conflict("Position code already exists".to_string()));
        }

        let mut perms = req.permissions.clone();
        if existing.id == POS_ADMIN_IT {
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

        let updated = PositionDto {
            id: pos_id,
            code: if existing.is_system {
                existing.code
            } else {
                code
            },
            name: req.name.trim().to_string(),
            description: req.description.trim().to_string(),
            level: req.level.unwrap_or(existing.level),
            is_system: existing.is_system,
            permissions: perms,
            default_visibility_scope: if existing.id == POS_ADMIN_IT {
                VisibilityScope::AllHospital
            } else {
                req.default_visibility_scope
            },
            default_visible_department_ids: req.default_visible_department_ids.clone(),
            user_count: db
                .users
                .values()
                .filter(|u| u.position_id == Some(pos_id))
                .count() as u32,
        };
        db.positions.insert(pos_id, updated.clone());
        Ok(updated)
    }

    pub async fn delete_position(&self, pos_id: Uuid) -> Result<(), AppError> {
        let mut db = self.inner.write().await;
        Self::ensure_positions_seeded(&mut db);
        let pos = db
            .positions
            .get(&pos_id)
            .ok_or_else(|| AppError::NotFound("Position not found".to_string()))?;
        if pos.is_system {
            return Err(AppError::BadRequest(
                "System positions cannot be deleted".to_string(),
            ));
        }
        if db.users.values().any(|u| u.position_id == Some(pos_id)) {
            return Err(AppError::Conflict(
                "Cannot delete position that is still assigned to users".to_string(),
            ));
        }
        db.positions.remove(&pos_id);
        Ok(())
    }

    pub async fn list_staff(&self) -> Vec<StaffProfileDto> {
        let mut db = self.inner.write().await;
        Self::ensure_positions_seeded(&mut db);
        let mut items: Vec<StaffProfileDto> = db
            .users
            .values()
            .filter(|u| u.status == AccountStatus::Active)
            .map(|u| StaffProfileDto {
                id: u.id,
                employee_code: u.employee_code.clone(),
                full_name: u.full_name.clone(),
                title: u.title.clone(),
                department_id: u.department_id,
                presence: PresenceStatus::Offline,
                role: u.role,
                position_id: u.position_id,
                position_name: u
                    .position_id
                    .and_then(|pid| db.positions.get(&pid).map(|p| p.name.clone()))
                    .unwrap_or_default(),
                avatar_version: u.avatar_version,
            })
            .collect();
        items.sort_by(|a, b| a.full_name.cmp(&b.full_name));
        items
    }

    pub async fn create_conversation(
        &self,
        creator_id: Uuid,
        conv_type: ConversationType,
        title: Option<String>,
        member_ids: Vec<Uuid>,
        department_id: Option<Uuid>,
        is_e2ee: bool,
    ) -> Result<ConversationSummaryDto, AppError> {
        let mut db = self.inner.write().await;
        let mut members: HashSet<Uuid> = member_ids.into_iter().collect();
        members.insert(creator_id);

        if conv_type == ConversationType::Direct && members.len() != 2 {
            return Err(AppError::BadRequest(
                "Không thể tự nhắn tin cho chính mình; cần chọn 1 người nhận khác".to_string(),
            ));
        }
        if conv_type == ConversationType::SecretE2ee && members.len() < 2 {
            return Err(AppError::BadRequest(
                "Không thể tự tạo hội thoại bí mật với chính mình".to_string(),
            ));
        }

        // Reuse existing direct conversation between the exact same two users
        if conv_type == ConversationType::Direct
            && members.len() == 2
            && let Some(existing) = db
                .conversations
                .values()
                .find(|c| c.conv_type == ConversationType::Direct && c.member_ids == members)
        {
            let peer_user_id = existing.member_ids.iter().copied().find(|id| *id != creator_id);
            let display_title = peer_user_id
                .and_then(|pid| db.users.get(&pid).map(|u| u.full_name.clone()))
                .or_else(|| existing.title.clone());
            return Ok(ConversationSummaryDto {
                id: existing.id,
                conv_type: existing.conv_type,
                title: display_title,
                department_id: existing.department_id,
                is_e2ee: existing.is_e2ee,
                last_seq_id: existing.last_seq_id,
                last_message_preview: existing.last_message_preview.clone(),
                last_message_at: existing.last_message_at,
                member_count: existing.member_ids.len() as u32,
                peer_user_id,
                unread_count: existing
                    .last_seq_id
                    .saturating_sub(*db.read_cursors.get(&(existing.id, creator_id)).unwrap_or(&0))
                    as u32,
            });
        }

        let id = Uuid::now_v7();
        let now = Utc::now();
        let conv = StoredConversation {
            id,
            conv_type,
            title: title.clone(),
            department_id,
            is_e2ee,
            last_seq_id: 0,
            owner_id: creator_id,
            member_ids: members.clone(),
            last_message_preview: None,
            last_message_at: None,
            updated_at: now,
        };
        db.conversations.insert(id, conv);
        let peer_user_id = if matches!(conv_type, ConversationType::Direct | ConversationType::SecretE2ee)
            && members.len() == 2
        {
            members.iter().copied().find(|id| *id != creator_id)
        } else {
            None
        };
        let display_title = if conv_type == ConversationType::Direct {
            peer_user_id
                .and_then(|pid| db.users.get(&pid).map(|u| u.full_name.clone()))
                .or(title)
        } else {
            title
        };
        Ok(ConversationSummaryDto {
            id,
            conv_type,
            title: display_title,
            department_id,
            is_e2ee,
            last_seq_id: 0,
            last_message_preview: None,
            last_message_at: None,
            member_count: members.len() as u32,
            peer_user_id,
            unread_count: 0,
        })
    }

    pub async fn list_conversations(&self, user_id: Uuid) -> Vec<ConversationSummaryDto> {
        let db = self.inner.read().await;
        let mut items: Vec<ConversationSummaryDto> = db
            .conversations
            .values()
            .filter(|c| {
                c.member_ids.contains(&user_id)
                    && !(c.conv_type == ConversationType::Direct && c.member_ids.len() <= 1)
            })
            .map(|c| {
                let peer_user_id = if matches!(
                    c.conv_type,
                    ConversationType::Direct | ConversationType::SecretE2ee
                ) && c.member_ids.len() == 2
                {
                    c.member_ids.iter().copied().find(|id| *id != user_id)
                } else {
                    None
                };
                let title = if c.conv_type == ConversationType::Direct {
                    peer_user_id
                        .and_then(|pid| db.users.get(&pid).map(|u| u.full_name.clone()))
                        .or_else(|| c.title.clone())
                } else {
                    c.title.clone()
                };
                ConversationSummaryDto {
                    id: c.id,
                    conv_type: c.conv_type,
                    title,
                    department_id: c.department_id,
                    is_e2ee: c.is_e2ee,
                    last_seq_id: c.last_seq_id,
                    last_message_preview: c.last_message_preview.clone(),
                    last_message_at: c.last_message_at,
                    member_count: c.member_ids.len() as u32,
                    peer_user_id,
                    unread_count: c
                        .last_seq_id
                        .saturating_sub(*db.read_cursors.get(&(c.id, user_id)).unwrap_or(&0))
                        as u32,
                }
            })
            .collect();
        items.sort_by_key(|a| std::cmp::Reverse(a.last_message_at));
        items
    }

    pub async fn mark_conversation_read(
        &self,
        conversation_id: Uuid,
        user_id: Uuid,
        last_read_seq_id: i64,
    ) {
        let mut db = self.inner.write().await;
        let entry = db
            .read_cursors
            .entry((conversation_id, user_id))
            .or_insert(0);
        if last_read_seq_id > *entry {
            *entry = last_read_seq_id;
        }
    }

    pub async fn conversation_members(&self, conversation_id: Uuid) -> Option<Vec<Uuid>> {
        self.inner
            .read()
            .await
            .conversations
            .get(&conversation_id)
            .map(|c| c.member_ids.iter().copied().collect())
    }

    pub async fn list_conversation_members(
        &self,
        requester_id: Uuid,
        conversation_id: Uuid,
    ) -> Result<Vec<ConversationMemberDto>, AppError> {
        let db = self.inner.read().await;
        let conv = db
            .conversations
            .get(&conversation_id)
            .ok_or_else(|| AppError::NotFound("Conversation not found".to_string()))?;
        if !conv.member_ids.contains(&requester_id) {
            return Err(AppError::Forbidden(
                "Not a member of this conversation".to_string(),
            ));
        }
        let mut out: Vec<ConversationMemberDto> = conv
            .member_ids
            .iter()
            .filter_map(|uid| db.users.get(uid))
            .map(|u| ConversationMemberDto {
                user_id: u.id,
                employee_code: u.employee_code.clone(),
                full_name: u.full_name.clone(),
                title: u.title.clone(),
                department_id: u.department_id,
                role: u.role,
                member_role: if u.id == conv.owner_id {
                    "owner".to_string()
                } else {
                    "member".to_string()
                },
                presence: u.presence_preference,
                avatar_version: u.avatar_version,
            })
            .collect();
        out.sort_by(|a, b| {
            let a_owner = a.member_role == "owner";
            let b_owner = b.member_role == "owner";
            b_owner.cmp(&a_owner).then_with(|| a.full_name.cmp(&b.full_name))
        });
        Ok(out)
    }

    pub async fn add_conversation_members(
        &self,
        requester_id: Uuid,
        conversation_id: Uuid,
        new_member_ids: &[Uuid],
    ) -> Result<Vec<ConversationMemberDto>, AppError> {
        {
            let mut db = self.inner.write().await;
            let conv = db
                .conversations
                .get_mut(&conversation_id)
                .ok_or_else(|| AppError::NotFound("Conversation not found".to_string()))?;
            if !conv.member_ids.contains(&requester_id) {
                return Err(AppError::Forbidden(
                    "Not a member of this conversation".to_string(),
                ));
            }
            if conv.conv_type == ConversationType::Direct {
                return Err(AppError::BadRequest(
                    "Không thể thêm thành viên vào cuộc trò chuyện cá nhân 1-1".to_string(),
                ));
            }
            for uid in new_member_ids {
                conv.member_ids.insert(*uid);
            }
            conv.updated_at = Utc::now();
        }
        self.list_conversation_members(requester_id, conversation_id)
            .await
    }

    pub async fn remove_conversation_member(
        &self,
        requester_id: Uuid,
        requester_is_admin: bool,
        conversation_id: Uuid,
        target_user_id: Uuid,
    ) -> Result<Vec<ConversationMemberDto>, AppError> {
        let removed_self = requester_id == target_user_id;
        {
            let mut db = self.inner.write().await;
            let conv = db
                .conversations
                .get_mut(&conversation_id)
                .ok_or_else(|| AppError::NotFound("Conversation not found".to_string()))?;
            if !conv.member_ids.contains(&requester_id) {
                return Err(AppError::Forbidden(
                    "Not a member of this conversation".to_string(),
                ));
            }
            if conv.conv_type == ConversationType::Direct {
                return Err(AppError::BadRequest(
                    "Không thể xóa thành viên khỏi cuộc trò chuyện cá nhân 1-1".to_string(),
                ));
            }
            if !removed_self && requester_id != conv.owner_id && !requester_is_admin {
                return Err(AppError::Forbidden(
                    "Chỉ trưởng nhóm hoặc quản trị viên mới có quyền xóa thành viên".to_string(),
                ));
            }
            conv.member_ids.remove(&target_user_id);
            conv.updated_at = Utc::now();
        }
        if removed_self {
            return Ok(Vec::new());
        }
        self.list_conversation_members(requester_id, conversation_id)
            .await
    }

    #[allow(clippy::too_many_arguments)]
    pub async fn save_message(
        &self,
        envelope: &EnvelopeEncryptor,
        conversation_id: Uuid,
        sender_id: Uuid,
        client_msg_id: Uuid,
        kind: MessageKind,
        body: &str,
        reply_to_id: Option<Uuid>,
        is_urgent: bool,
    ) -> Result<(SyncMessageItem, Vec<Uuid>), AppError> {
        let mut db = self.inner.write().await;
        let sender_name = db
            .users
            .get(&sender_id)
            .map(|u| u.full_name.clone())
            .unwrap_or_else(|| "Unknown".to_string());

        let (members, is_member) = {
            let conv = db
                .conversations
                .get(&conversation_id)
                .ok_or_else(|| AppError::NotFound("Conversation not found".to_string()))?;
            (
                conv.member_ids.iter().copied().collect::<Vec<_>>(),
                conv.member_ids.contains(&sender_id),
            )
        };
        if !is_member {
            return Err(AppError::Forbidden(
                "Not a member of this conversation".to_string(),
            ));
        }

        if let Some(existing) = db
            .messages
            .iter()
            .find(|m| m.sender_id == sender_id && m.client_msg_id == client_msg_id)
            .cloned()
        {
            let plain = envelope.decrypt(&existing.envelope)?;
            let text = String::from_utf8(plain)
                .map_err(|_| AppError::Internal("corrupted utf8".to_string()))?;
            return Ok((
                SyncMessageItem {
                    id: existing.id,
                    conversation_id: existing.conversation_id,
                    seq_id: existing.seq_id,
                    client_msg_id: existing.client_msg_id,
                    sender_id: existing.sender_id,
                    sender_name,
                    kind: existing.kind,
                    body: text,
                    reply_to_id: existing.reply_to_id,
                    is_urgent: existing.is_urgent,
                    recalled_at: existing.recalled_at,
                    created_at: existing.created_at,
                },
                members,
            ));
        }

        let encrypted = envelope.encrypt(body.as_bytes())?;
        let now = Utc::now();
        let msg_id = Uuid::now_v7();
        if matches!(kind, MessageKind::Image | MessageKind::File | MessageKind::Voice)
            && let Ok(parsed) = serde_json::from_str::<serde_json::Value>(body)
            && let Some(att_str) = parsed.get("attachment_id").and_then(|v| v.as_str())
            && let Ok(att_id) = Uuid::parse_str(att_str)
            && let Some(att) = db.attachments.get_mut(&att_id)
            && att.uploader_id == sender_id
        {
            att.message_id = Some(msg_id);
            att.conversation_id = Some(conversation_id);
        }

        let preview = match kind {
            MessageKind::Image => "[Hình ảnh]".to_string(),
            MessageKind::File => {
                let name = serde_json::from_str::<serde_json::Value>(body)
                    .ok()
                    .and_then(|v| v.get("file_name").and_then(|n| n.as_str()).map(str::to_string))
                    .unwrap_or_else(|| "tệp đính kèm".to_string());
                format!("[Tệp] {name}")
            }
            MessageKind::Voice => "[Tin nhắn thoại]".to_string(),
            MessageKind::Recalled => "Tin nhắn đã thu hồi".to_string(),
            _ if is_urgent => format!("[KHẨN] {body}"),
            _ => body.to_string(),
        };

        let conv = db
            .conversations
            .get_mut(&conversation_id)
            .expect("conv exists");
        conv.last_seq_id += 1;
        let seq_id = conv.last_seq_id;
        conv.last_message_preview = Some(preview);
        conv.last_message_at = Some(now);
        conv.updated_at = now;

        db.messages.push(StoredMessage {
            id: msg_id,
            conversation_id,
            seq_id,
            client_msg_id,
            sender_id,
            kind,
            envelope: encrypted,
            search_normalized: Some(normalize_vietnamese(body)),
            reply_to_id,
            is_urgent,
            recalled_at: None,
            created_at: now,
        });

        Ok((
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
        ))
    }

    pub async fn get_messages(
        &self,
        envelope: &EnvelopeEncryptor,
        user_id: Uuid,
        conversation_id: Uuid,
        after_seq_id: i64,
        limit: usize,
    ) -> Result<Vec<SyncMessageItem>, AppError> {
        let db = self.inner.read().await;
        let conv = db
            .conversations
            .get(&conversation_id)
            .ok_or_else(|| AppError::NotFound("Conversation not found".to_string()))?;
        if !conv.member_ids.contains(&user_id) {
            return Err(AppError::Forbidden(
                "Not a member of this conversation".to_string(),
            ));
        }

        let mut items = Vec::new();
        for m in db
            .messages
            .iter()
            .filter(|m| m.conversation_id == conversation_id && m.seq_id > after_seq_id)
            .take(limit)
        {
            let plain = envelope.decrypt(&m.envelope)?;
            let body = if m.recalled_at.is_some() {
                String::new()
            } else {
                String::from_utf8(plain)
                    .map_err(|_| AppError::Internal("corrupted utf8".to_string()))?
            };
            let sender_name = db
                .users
                .get(&m.sender_id)
                .map(|u| u.full_name.clone())
                .unwrap_or_else(|| "Unknown".to_string());
            items.push(SyncMessageItem {
                id: m.id,
                conversation_id: m.conversation_id,
                seq_id: m.seq_id,
                client_msg_id: m.client_msg_id,
                sender_id: m.sender_id,
                sender_name,
                kind: m.kind,
                body,
                reply_to_id: m.reply_to_id,
                is_urgent: m.is_urgent,
                recalled_at: m.recalled_at,
                created_at: m.created_at,
            });
        }
        Ok(items)
    }

    pub async fn get_messages_before(
        &self,
        envelope: &EnvelopeEncryptor,
        user_id: Uuid,
        conversation_id: Uuid,
        before_seq_id: i64,
        limit: usize,
    ) -> Result<Vec<SyncMessageItem>, AppError> {
        let db = self.inner.read().await;
        let conv = db
            .conversations
            .get(&conversation_id)
            .ok_or_else(|| AppError::NotFound("Conversation not found".to_string()))?;
        if !conv.member_ids.contains(&user_id) {
            return Err(AppError::Forbidden(
                "Not a member of this conversation".to_string(),
            ));
        }

        let mut selected: Vec<&StoredMessage> = db
            .messages
            .iter()
            .filter(|m| m.conversation_id == conversation_id && m.seq_id < before_seq_id)
            .collect();
        selected.sort_by_key(|m| std::cmp::Reverse(m.seq_id));
        selected.truncate(limit);
        selected.reverse();

        let mut items = Vec::with_capacity(selected.len());
        for m in selected {
            let plain = envelope.decrypt(&m.envelope)?;
            let body = if m.recalled_at.is_some() {
                String::new()
            } else {
                String::from_utf8(plain)
                    .map_err(|_| AppError::Internal("corrupted utf8".to_string()))?
            };
            let sender_name = db
                .users
                .get(&m.sender_id)
                .map(|u| u.full_name.clone())
                .unwrap_or_else(|| "Unknown".to_string());
            items.push(SyncMessageItem {
                id: m.id,
                conversation_id: m.conversation_id,
                seq_id: m.seq_id,
                client_msg_id: m.client_msg_id,
                sender_id: m.sender_id,
                sender_name,
                kind: m.kind,
                body,
                reply_to_id: m.reply_to_id,
                is_urgent: m.is_urgent,
                recalled_at: m.recalled_at,
                created_at: m.created_at,
            });
        }
        Ok(items)
    }

    pub async fn ack_urgent_message(
        &self,
        user_id: Uuid,
        conversation_id: Uuid,
        message_id: Uuid,
    ) -> Result<(shared_protocol::messaging::UrgentMessageAckDto, Vec<Uuid>), AppError> {
        let mut db = self.inner.write().await;
        let conv = db
            .conversations
            .get(&conversation_id)
            .ok_or_else(|| AppError::NotFound("Conversation not found".to_string()))?;
        if !conv.member_ids.contains(&user_id) {
            return Err(AppError::Forbidden(
                "Not a member of this conversation".to_string(),
            ));
        }
        let members: Vec<Uuid> = conv.member_ids.iter().copied().collect();
        let exists = db
            .messages
            .iter()
            .any(|m| m.id == message_id && m.conversation_id == conversation_id);
        if !exists {
            return Err(AppError::NotFound(
                "Message not found in this conversation".to_string(),
            ));
        }
        let now = Utc::now();
        let acked_at = *db.message_acks.entry((message_id, user_id)).or_insert(now);
        let full_name = db
            .users
            .get(&user_id)
            .map(|u| u.full_name.clone())
            .unwrap_or_else(|| "Nhân viên".to_string());
        Ok((
            shared_protocol::messaging::UrgentMessageAckDto {
                message_id,
                user_id,
                full_name,
                acked_at,
            },
            members,
        ))
    }

    pub async fn list_urgent_message_acks(
        &self,
        user_id: Uuid,
        conversation_id: Uuid,
        message_id: Uuid,
    ) -> Result<Vec<shared_protocol::messaging::UrgentMessageAckDto>, AppError> {
        let db = self.inner.read().await;
        let conv = db
            .conversations
            .get(&conversation_id)
            .ok_or_else(|| AppError::NotFound("Conversation not found".to_string()))?;
        if !conv.member_ids.contains(&user_id) {
            return Err(AppError::Forbidden(
                "Not a member of this conversation".to_string(),
            ));
        }
        let mut acks: Vec<shared_protocol::messaging::UrgentMessageAckDto> = db
            .message_acks
            .iter()
            .filter(|((mid, _), _)| *mid == message_id)
            .map(|((mid, uid), acked_at)| {
                let full_name = db
                    .users
                    .get(uid)
                    .map(|u| u.full_name.clone())
                    .unwrap_or_else(|| "Nhân viên".to_string());
                shared_protocol::messaging::UrgentMessageAckDto {
                    message_id: *mid,
                    user_id: *uid,
                    full_name,
                    acked_at: *acked_at,
                }
            })
            .collect();
        acks.sort_by_key(|a| a.acked_at);
        Ok(acks)
    }

    pub async fn search_messages(
        &self,
        envelope: &EnvelopeEncryptor,
        user_id: Uuid,
        query: &str,
        limit: usize,
    ) -> Result<Vec<SyncMessageItem>, AppError> {
        let needle = normalize_vietnamese(query);
        if needle.is_empty() {
            return Ok(Vec::new());
        }
        let tokens: Vec<&str> = needle.split_whitespace().collect();
        let db = self.inner.read().await;
        let allowed_convs: HashSet<Uuid> = db
            .conversations
            .values()
            .filter(|c| c.member_ids.contains(&user_id))
            .map(|c| c.id)
            .collect();

        let mut results = Vec::new();
        for m in db.messages.iter().rev() {
            if !allowed_convs.contains(&m.conversation_id) || m.recalled_at.is_some() {
                continue;
            }
            if let Some(norm) = &m.search_normalized
                && tokens.iter().all(|t| norm.contains(t))
            {
                let plain = envelope.decrypt(&m.envelope)?;
                let body = String::from_utf8(plain)
                    .map_err(|_| AppError::Internal("corrupted utf8".to_string()))?;
                let sender_name = db
                    .users
                    .get(&m.sender_id)
                    .map(|u| u.full_name.clone())
                    .unwrap_or_else(|| "Unknown".to_string());
                results.push(SyncMessageItem {
                    id: m.id,
                    conversation_id: m.conversation_id,
                    seq_id: m.seq_id,
                    client_msg_id: m.client_msg_id,
                    sender_id: m.sender_id,
                    sender_name,
                    kind: m.kind,
                    body,
                    reply_to_id: m.reply_to_id,
                    is_urgent: m.is_urgent,
                    recalled_at: None,
                    created_at: m.created_at,
                });
                if results.len() >= limit {
                    break;
                }
            }
        }
        Ok(results)
    }

    pub async fn recall_message(
        &self,
        envelope: &EnvelopeEncryptor,
        user_id: Uuid,
        conversation_id: Uuid,
        message_id: Uuid,
    ) -> Result<(DateTime<Utc>, Vec<Uuid>), AppError> {
        let mut db = self.inner.write().await;
        let members = db
            .conversations
            .get(&conversation_id)
            .map(|c| c.member_ids.iter().copied().collect::<Vec<_>>())
            .ok_or_else(|| AppError::NotFound("Conversation not found".to_string()))?;
        let msg = db
            .messages
            .iter_mut()
            .find(|m| m.id == message_id && m.conversation_id == conversation_id)
            .ok_or_else(|| AppError::NotFound("Message not found".to_string()))?;
        if msg.sender_id != user_id {
            return Err(AppError::Forbidden(
                "Only the sender can recall this message".to_string(),
            ));
        }
        let now = Utc::now();
        msg.kind = MessageKind::Recalled;
        msg.recalled_at = Some(now);
        msg.envelope = envelope.encrypt(b"")?;
        msg.search_normalized = None;
        Ok((now, members))
    }

    pub async fn toggle_reaction(
        &self,
        user_id: Uuid,
        conversation_id: Uuid,
        message_id: Uuid,
        reaction: &str,
    ) -> Result<(MessageReactionDto, Vec<Uuid>), AppError> {
        let mut db = self.inner.write().await;
        let conv = db
            .conversations
            .get(&conversation_id)
            .ok_or_else(|| AppError::NotFound("Conversation not found".to_string()))?;
        if !conv.member_ids.contains(&user_id) {
            return Err(AppError::Forbidden(
                "Not a member of this conversation".to_string(),
            ));
        }
        let members: Vec<Uuid> = conv.member_ids.iter().copied().collect();
        let key = (message_id, user_id, reaction.to_string());
        let added = if db.reactions.contains(&key) {
            db.reactions.remove(&key);
            false
        } else {
            db.reactions.insert(key);
            true
        };
        Ok((
            MessageReactionDto {
                message_id,
                user_id,
                reaction: reaction.to_string(),
                added,
            },
            members,
        ))
    }

    #[allow(clippy::too_many_arguments)]
    pub async fn record_audit_chained(
        &self,
        id: Uuid,
        created_at: DateTime<Utc>,
        actor_user_id: Option<Uuid>,
        actor_device_id: Option<Uuid>,
        actor_ip: Option<String>,
        user_agent: Option<String>,
        request_id: Option<String>,
        category: AuditCategory,
        severity: AuditSeverity,
        outcome: AuditOutcome,
        action: &str,
        target_type: &str,
        target_id: Option<Uuid>,
        metadata_json: String,
    ) {
        let mut db = self.inner.write().await;
        let (actor_employee_code, actor_full_name) = actor_user_id
            .and_then(|uid| db.users.get(&uid))
            .map(|u| (Some(u.employee_code.clone()), Some(u.full_name.clone())))
            .unwrap_or((None, None));
        let (seq_no, prev_hash) = db
            .audit_logs
            .last()
            .map(|last| (last.seq_no + 1, last.entry_hash.clone()))
            .unwrap_or_else(|| (1, crate::modules::audit::GENESIS_HASH.to_string()));
        let entry_hash = crate::modules::audit::compute_audit_entry_hash(
            seq_no,
            &prev_hash,
            id,
            created_at,
            actor_user_id,
            actor_device_id,
            actor_ip.as_deref(),
            action,
            category,
            severity,
            outcome,
            target_type,
            target_id,
            request_id.as_deref(),
            &metadata_json,
        );
        db.audit_logs.push(AuditLogDto {
            id,
            seq_no,
            actor_user_id,
            actor_employee_code,
            actor_full_name,
            actor_device_id,
            actor_ip,
            user_agent,
            request_id,
            category,
            severity,
            outcome,
            action: action.to_string(),
            target_type: target_type.to_string(),
            target_id,
            metadata_json,
            prev_hash,
            entry_hash,
            created_at,
        });
    }

    pub async fn query_audit_logs(
        &self,
        filter: &crate::modules::audit::AuditQueryFilter,
        limit: usize,
        offset: usize,
    ) -> AuditLogPageResponse {
        let db = self.inner.read().await;
        let cutoff_24h = Utc::now() - Duration::hours(24);
        let mut summary = AuditLogSummaryDto::default();
        for e in &db.audit_logs {
            if e.created_at >= cutoff_24h {
                summary.total_24h += 1;
                if e.severity == AuditSeverity::Critical {
                    summary.critical_24h += 1;
                }
                if e.severity == AuditSeverity::Warning {
                    summary.warning_24h += 1;
                }
                if matches!(e.outcome, AuditOutcome::Failure | AuditOutcome::Denied) {
                    summary.failure_24h += 1;
                }
            }
        }

        let q_lower = filter
            .q
            .as_deref()
            .map(str::trim)
            .filter(|s| !s.is_empty())
            .map(str::to_lowercase);
        let action_lower = filter
            .action
            .as_deref()
            .map(str::trim)
            .filter(|s| !s.is_empty())
            .map(str::to_lowercase);
        let target_type_eq = filter
            .target_type
            .as_deref()
            .map(str::trim)
            .filter(|s| !s.is_empty());

        let filtered: Vec<AuditLogDto> = db
            .audit_logs
            .iter()
            .rev()
            .filter(|e| {
                if let Some(cat) = filter.category
                    && e.category != cat
                {
                    return false;
                }
                if let Some(sev) = filter.severity
                    && e.severity != sev
                {
                    return false;
                }
                if let Some(out) = filter.outcome
                    && e.outcome != out
                {
                    return false;
                }
                if let Some(uid) = filter.actor_user_id
                    && e.actor_user_id != Some(uid)
                {
                    return false;
                }
                if let Some(ref act) = action_lower
                    && !e.action.to_lowercase().contains(act)
                {
                    return false;
                }
                if let Some(tt) = target_type_eq
                    && e.target_type != tt
                {
                    return false;
                }
                if let Some(from) = filter.from
                    && e.created_at < from
                {
                    return false;
                }
                if let Some(to) = filter.to
                    && e.created_at > to
                {
                    return false;
                }
                if let Some(ref q) = q_lower {
                    let hay = format!(
                        "{} {} {} {} {} {} {}",
                        e.action,
                        e.target_type,
                        e.metadata_json,
                        e.request_id.as_deref().unwrap_or_default(),
                        e.actor_ip.as_deref().unwrap_or_default(),
                        e.actor_employee_code.as_deref().unwrap_or_default(),
                        e.actor_full_name.as_deref().unwrap_or_default(),
                    )
                    .to_lowercase();
                    if !hay.contains(q) {
                        return false;
                    }
                }
                true
            })
            .cloned()
            .collect();

        let total = filtered.len() as i64;
        let items: Vec<AuditLogDto> = filtered.into_iter().skip(offset).take(limit).collect();
        let has_more = (offset as i64 + items.len() as i64) < total;

        AuditLogPageResponse {
            items,
            total,
            limit,
            offset,
            has_more,
            summary,
        }
    }

    pub async fn verify_audit_chain(&self) -> AuditChainVerifyResponse {
        let db = self.inner.read().await;
        let mut expected_prev = crate::modules::audit::GENESIS_HASH.to_string();
        let mut checked_count = 0i64;
        let mut latest_seq = 0i64;
        let mut latest_hash = None;

        for (expected_seq, e) in (1i64..).zip(db.audit_logs.iter()) {
            if e.seq_no != expected_seq {
                return AuditChainVerifyResponse {
                    valid: false,
                    checked_count,
                    legacy_count: 0,
                    first_broken_seq: Some(e.seq_no),
                    first_broken_id: Some(e.id),
                    latest_seq,
                    latest_hash,
                    message: format!(
                        "Phát hiện đứt gãy số thứ tự audit log tại seq #{} (kỳ vọng #{})",
                        e.seq_no, expected_seq
                    ),
                };
            }
            if e.prev_hash != expected_prev {
                return AuditChainVerifyResponse {
                    valid: false,
                    checked_count,
                    legacy_count: 0,
                    first_broken_seq: Some(e.seq_no),
                    first_broken_id: Some(e.id),
                    latest_seq,
                    latest_hash,
                    message: format!("Liên kết prev_hash không khớp tại seq #{}", e.seq_no),
                };
            }
            let canonical_meta = crate::modules::audit::canonicalize_metadata_str(&e.metadata_json);
            let computed = crate::modules::audit::compute_audit_entry_hash(
                e.seq_no,
                &e.prev_hash,
                e.id,
                e.created_at,
                e.actor_user_id,
                e.actor_device_id,
                e.actor_ip.as_deref(),
                &e.action,
                e.category,
                e.severity,
                e.outcome,
                &e.target_type,
                e.target_id,
                e.request_id.as_deref(),
                &canonical_meta,
            );
            if computed != e.entry_hash {
                return AuditChainVerifyResponse {
                    valid: false,
                    checked_count,
                    legacy_count: 0,
                    first_broken_seq: Some(e.seq_no),
                    first_broken_id: Some(e.id),
                    latest_seq,
                    latest_hash,
                    message: format!(
                        "Dữ liệu bị thay đổi hoặc hash không hợp lệ tại seq #{}",
                        e.seq_no
                    ),
                };
            }
            expected_prev = e.entry_hash.clone();
            checked_count += 1;
            latest_seq = e.seq_no;
            latest_hash = Some(e.entry_hash.clone());
        }

        AuditChainVerifyResponse {
            valid: true,
            checked_count,
            legacy_count: 0,
            first_broken_seq: None,
            first_broken_id: None,
            latest_seq,
            latest_hash,
            message: if checked_count == 0 {
                "Chưa có bản ghi audit log nào để kiểm tra.".to_string()
            } else {
                format!("Chuỗi băm SHA-256 toàn vẹn ({checked_count} bản ghi).")
            },
        }
    }

    #[allow(clippy::too_many_arguments)]
    pub async fn init_attachment(
        &self,
        id: Uuid,
        uploader_id: Uuid,
        original_filename: &str,
        mime_type: &str,
        size_bytes: u64,
        sha256: &str,
        default_object_key: &str,
    ) -> (bool, String, String) {
        let mut db = self.inner.write().await;
        // Security: never link an existing object_key during init; deduplication
        // is performed only after upload proves possession of the full file bytes.
        db.attachments.insert(
            id,
            StoredAttachment {
                id,
                uploader_id,
                original_filename: original_filename.to_string(),
                mime_type: mime_type.to_string(),
                size_bytes,
                sha256: sha256.to_string(),
                object_key: default_object_key.to_string(),
                scan_status: "pending".to_string(),
                data: None,
                message_id: None,
                conversation_id: None,
            },
        );
        (false, default_object_key.to_string(), "pending".to_string())
    }

    pub async fn find_verified_attachment_by_sha256(
        &self,
        exclude_id: Uuid,
        sha256: &str,
    ) -> Option<(String, String)> {
        let db = self.inner.read().await;
        db.attachments
            .values()
            .find(|a| {
                a.id != exclude_id
                    && a.sha256 == sha256
                    && matches!(a.scan_status.as_str(), "clean" | "skipped")
            })
            .map(|a| (a.object_key.clone(), a.scan_status.clone()))
    }

    pub async fn link_dedup_attachment(
        &self,
        id: Uuid,
        object_key: &str,
        scan_status: &str,
    ) {
        let mut db = self.inner.write().await;
        let existing_bytes = db.object_blobs.get(object_key).cloned();
        if let Some(a) = db.attachments.get_mut(&id) {
            a.object_key = object_key.to_string();
            a.scan_status = scan_status.to_string();
            if existing_bytes.is_some() {
                a.data = existing_bytes;
            }
        }
    }

    pub async fn get_attachment_meta(
        &self,
        id: Uuid,
    ) -> Option<(Uuid, String, u64, String, String)> {
        let db = self.inner.read().await;
        let a = db.attachments.get(&id)?;
        Some((
            a.uploader_id,
            a.original_filename.clone(),
            a.size_bytes,
            a.sha256.clone(),
            a.object_key.clone(),
        ))
    }

    pub async fn update_attachment_scan(
        &self,
        id: Uuid,
        scan_status: &str,
        data: Option<Vec<u8>>,
    ) {
        let mut db = self.inner.write().await;
        let obj_key = if let Some(a) = db.attachments.get_mut(&id) {
            a.scan_status = scan_status.to_string();
            if data.is_some() {
                a.data = data.clone();
            }
            Some(a.object_key.clone())
        } else {
            None
        };
        if let (Some(key), Some(bytes)) = (obj_key, data) {
            db.object_blobs.insert(key, bytes);
        }
    }

    pub async fn is_attachment_accessible_to(&self, attachment_id: Uuid, user_id: Uuid) -> bool {
        let db = self.inner.read().await;
        let Some(att) = db.attachments.get(&attachment_id) else {
            return false;
        };
        if att.uploader_id == user_id {
            return true;
        }
        if let Some(conv_id) = att.conversation_id
            && let Some(conv) = db.conversations.get(&conv_id)
        {
            return conv.member_ids.contains(&user_id);
        }
        false
    }

    #[allow(clippy::type_complexity)]
    pub async fn get_attachment_for_download(
        &self,
        id: Uuid,
    ) -> Option<(Uuid, String, String, u64, String, String, String, Option<Vec<u8>>)> {
        let db = self.inner.read().await;
        let a = db.attachments.get(&id)?;
        let _ = (a.id, a.message_id, a.conversation_id);
        let data = a
            .data
            .clone()
            .or_else(|| db.object_blobs.get(&a.object_key).cloned());
        Some((
            a.uploader_id,
            a.original_filename.clone(),
            a.mime_type.clone(),
            a.size_bytes,
            a.sha256.clone(),
            a.object_key.clone(),
            a.scan_status.clone(),
            data,
        ))
    }

    // --- Personal Documents & Storage Quota (My Document) ---

    fn compute_quota_locked(db: &MemoryDb, owner_id: Uuid) -> StorageQuotaDto {
        let quota_bytes = db
            .users
            .get(&owner_id)
            .map(|u| u.storage_quota_bytes)
            .unwrap_or(DEFAULT_STORAGE_QUOTA_BYTES);
        let mut used_bytes = 0u64;
        let mut file_count = 0u64;
        for doc in db.personal_documents.values() {
            if doc.owner_id == owner_id {
                used_bytes = used_bytes.saturating_add(doc.size_bytes);
                file_count += 1;
            }
        }
        let folder_count = db
            .personal_folders
            .values()
            .filter(|f| f.owner_id == owner_id)
            .count() as u64;
        StorageQuotaDto {
            used_bytes,
            quota_bytes,
            file_count,
            folder_count,
        }
    }

    fn folder_depth_locked(db: &MemoryDb, owner_id: Uuid, mut folder_id: Uuid) -> usize {
        let mut depth = 0usize;
        let mut seen = HashSet::new();
        while let Some(f) = db.personal_folders.get(&folder_id) {
            if f.owner_id != owner_id || !seen.insert(folder_id) {
                break;
            }
            depth += 1;
            match f.parent_id {
                Some(pid) => folder_id = pid,
                None => break,
            }
        }
        depth
    }

    fn subtree_height_locked(db: &MemoryDb, owner_id: Uuid, root_id: Uuid) -> usize {
        fn dfs(db: &MemoryDb, owner_id: Uuid, id: Uuid, visited: &mut HashSet<Uuid>) -> usize {
            if !visited.insert(id) {
                return 0;
            }
            let max_child = db
                .personal_folders
                .values()
                .filter(|f| f.owner_id == owner_id && f.parent_id == Some(id))
                .map(|f| dfs(db, owner_id, f.id, visited))
                .max()
                .unwrap_or(0);
            1 + max_child
        }
        let mut visited = HashSet::new();
        dfs(db, owner_id, root_id, &mut visited)
    }

    fn is_object_key_referenced(db: &MemoryDb, key: &str) -> bool {
        db.personal_documents.values().any(|d| d.object_key == key)
            || db.attachments.values().any(|a| a.object_key == key)
    }

    fn folder_to_dto(f: &StoredPersonalFolder) -> PersonalFolderDto {
        PersonalFolderDto {
            id: f.id,
            parent_id: f.parent_id,
            name: f.name.clone(),
            created_at: f.created_at,
            updated_at: f.updated_at,
        }
    }

    fn document_to_dto(d: &StoredPersonalDocument) -> PersonalDocumentDto {
        PersonalDocumentDto {
            id: d.id,
            folder_id: d.folder_id,
            name: d.name.clone(),
            mime_type: d.mime_type.clone(),
            size_bytes: d.size_bytes,
            sha256: d.sha256.clone(),
            scan_status: d.scan_status.clone(),
            source_attachment_id: d.source_attachment_id,
            created_at: d.created_at,
            updated_at: d.updated_at,
        }
    }

    pub async fn update_user_storage_quota(
        &self,
        user_id: Uuid,
        new_quota_bytes: u64,
    ) -> Result<(u64, u64), AppError> {
        let mut db = self.inner.write().await;
        let old_quota = {
            let user = db
                .users
                .get_mut(&user_id)
                .ok_or_else(|| AppError::NotFound("User not found".to_string()))?;
            let old = user.storage_quota_bytes;
            user.storage_quota_bytes = new_quota_bytes;
            user.updated_at = Utc::now();
            old
        };
        let used_bytes: u64 = db
            .personal_documents
            .values()
            .filter(|d| d.owner_id == user_id)
            .map(|d| d.size_bytes)
            .sum();
        Ok((old_quota, used_bytes))
    }

    pub async fn get_storage_quota(&self, owner_id: Uuid) -> StorageQuotaDto {
        let db = self.inner.read().await;
        Self::compute_quota_locked(&db, owner_id)
    }

    pub async fn get_documents_workspace(
        &self,
        owner_id: Uuid,
        query: Option<&str>,
    ) -> (StorageQuotaDto, Vec<PersonalFolderDto>, Vec<PersonalDocumentDto>) {
        let db = self.inner.read().await;
        let quota = Self::compute_quota_locked(&db, owner_id);
        let mut folders: Vec<PersonalFolderDto> = db
            .personal_folders
            .values()
            .filter(|f| f.owner_id == owner_id)
            .map(Self::folder_to_dto)
            .collect();
        folders.sort_by_key(|a| a.name.to_lowercase());

        let norm_q = query
            .map(str::trim)
            .filter(|s| !s.is_empty())
            .map(normalize_vietnamese);
        let mut documents: Vec<PersonalDocumentDto> = db
            .personal_documents
            .values()
            .filter(|d| d.owner_id == owner_id)
            .filter(|d| match &norm_q {
                Some(q) => d.name_normalized.contains(q.as_str()),
                None => true,
            })
            .map(Self::document_to_dto)
            .collect();
        documents.sort_by_key(|a| std::cmp::Reverse(a.updated_at));
        (quota, folders, documents)
    }

    pub async fn create_personal_folder(
        &self,
        owner_id: Uuid,
        parent_id: Option<Uuid>,
        name: &str,
    ) -> Result<PersonalFolderDto, AppError> {
        let mut db = self.inner.write().await;
        if let Some(pid) = parent_id {
            let parent = db
                .personal_folders
                .get(&pid)
                .ok_or_else(|| AppError::NotFound("Parent folder not found".to_string()))?;
            if parent.owner_id != owner_id {
                return Err(AppError::NotFound("Parent folder not found".to_string()));
            }
            if Self::folder_depth_locked(&db, owner_id, pid) >= MAX_FOLDER_DEPTH {
                return Err(AppError::BadRequest(format!(
                    "Maximum folder nesting depth ({MAX_FOLDER_DEPTH}) exceeded"
                )));
            }
        }
        let lower_name = name.to_lowercase();
        let dup = db.personal_folders.values().any(|f| {
            f.owner_id == owner_id
                && f.parent_id == parent_id
                && f.name.to_lowercase() == lower_name
        });
        if dup {
            return Err(AppError::Conflict(
                "A folder with this name already exists here".to_string(),
            ));
        }

        let now = Utc::now();
        let folder = StoredPersonalFolder {
            id: Uuid::now_v7(),
            owner_id,
            parent_id,
            name: name.to_string(),
            name_normalized: normalize_vietnamese(name),
            created_at: now,
            updated_at: now,
        };
        let dto = Self::folder_to_dto(&folder);
        db.personal_folders.insert(folder.id, folder);
        Ok(dto)
    }

    pub async fn update_personal_folder(
        &self,
        owner_id: Uuid,
        folder_id: Uuid,
        name: &str,
        parent_id: Option<Uuid>,
    ) -> Result<PersonalFolderDto, AppError> {
        let mut db = self.inner.write().await;
        let exists = db
            .personal_folders
            .get(&folder_id)
            .map(|f| f.owner_id == owner_id)
            .unwrap_or(false);
        if !exists {
            return Err(AppError::NotFound("Folder not found".to_string()));
        }

        if let Some(pid) = parent_id {
            if pid == folder_id {
                return Err(AppError::BadRequest(
                    "Cannot move a folder into itself".to_string(),
                ));
            }
            let parent = db
                .personal_folders
                .get(&pid)
                .ok_or_else(|| AppError::NotFound("Target folder not found".to_string()))?;
            if parent.owner_id != owner_id {
                return Err(AppError::NotFound("Target folder not found".to_string()));
            }
            // Cycle check: walk up from target parent
            let mut cursor = Some(pid);
            let mut seen = HashSet::new();
            while let Some(cur) = cursor {
                if cur == folder_id {
                    return Err(AppError::BadRequest(
                        "Cannot move a folder into one of its subfolders".to_string(),
                    ));
                }
                if !seen.insert(cur) {
                    break;
                }
                cursor = db.personal_folders.get(&cur).and_then(|f| f.parent_id);
            }
            let parent_depth = Self::folder_depth_locked(&db, owner_id, pid);
            let subtree_h = Self::subtree_height_locked(&db, owner_id, folder_id);
            if parent_depth + subtree_h > MAX_FOLDER_DEPTH {
                return Err(AppError::BadRequest(format!(
                    "Moving folder exceeds maximum nesting depth ({MAX_FOLDER_DEPTH})"
                )));
            }
        }

        let lower_name = name.to_lowercase();
        let dup = db.personal_folders.values().any(|f| {
            f.owner_id == owner_id
                && f.id != folder_id
                && f.parent_id == parent_id
                && f.name.to_lowercase() == lower_name
        });
        if dup {
            return Err(AppError::Conflict(
                "A folder with this name already exists here".to_string(),
            ));
        }

        let f = db.personal_folders.get_mut(&folder_id).expect("checked");
        f.name = name.to_string();
        f.name_normalized = normalize_vietnamese(name);
        f.parent_id = parent_id;
        f.updated_at = Utc::now();
        Ok(Self::folder_to_dto(f))
    }

    pub async fn delete_personal_folder(
        &self,
        owner_id: Uuid,
        folder_id: Uuid,
    ) -> Result<(Vec<String>, StorageQuotaDto), AppError> {
        let mut db = self.inner.write().await;
        let exists = db
            .personal_folders
            .get(&folder_id)
            .map(|f| f.owner_id == owner_id)
            .unwrap_or(false);
        if !exists {
            return Err(AppError::NotFound("Folder not found".to_string()));
        }

        // Collect subtree folder IDs via BFS
        let mut to_remove_folders = vec![folder_id];
        let mut idx = 0;
        while idx < to_remove_folders.len() {
            let cur = to_remove_folders[idx];
            idx += 1;
            let children: Vec<Uuid> = db
                .personal_folders
                .values()
                .filter(|f| f.owner_id == owner_id && f.parent_id == Some(cur))
                .map(|f| f.id)
                .collect();
            to_remove_folders.extend(children);
        }
        let folder_set: HashSet<Uuid> = to_remove_folders.iter().copied().collect();

        let doc_ids: Vec<Uuid> = db
            .personal_documents
            .values()
            .filter(|d| {
                d.owner_id == owner_id
                    && d.folder_id.map(|fid| folder_set.contains(&fid)).unwrap_or(false)
            })
            .map(|d| d.id)
            .collect();
        let mut candidate_keys = HashSet::new();
        for did in doc_ids {
            if let Some(d) = db.personal_documents.remove(&did) {
                candidate_keys.insert(d.object_key);
            }
        }
        for fid in to_remove_folders {
            db.personal_folders.remove(&fid);
        }

        let mut unreferenced_keys = Vec::new();
        for key in candidate_keys {
            if !Self::is_object_key_referenced(&db, &key) {
                db.object_blobs.remove(&key);
                unreferenced_keys.push(key);
            }
        }

        let quota = Self::compute_quota_locked(&db, owner_id);
        Ok((unreferenced_keys, quota))
    }

    #[allow(clippy::too_many_arguments)]
    pub async fn create_personal_document(
        &self,
        owner_id: Uuid,
        doc_id: Uuid,
        folder_id: Option<Uuid>,
        name: &str,
        mime_type: &str,
        size_bytes: u64,
        sha256: &str,
        object_key: &str,
        scan_status: &str,
        source_attachment_id: Option<Uuid>,
        fallback_bytes: Option<Vec<u8>>,
    ) -> Result<PersonalDocumentDto, AppError> {
        let mut db = self.inner.write().await;
        if let Some(fid) = folder_id {
            let ok = db
                .personal_folders
                .get(&fid)
                .map(|f| f.owner_id == owner_id)
                .unwrap_or(false);
            if !ok {
                return Err(AppError::NotFound("Folder not found".to_string()));
            }
        }

        let quota = Self::compute_quota_locked(&db, owner_id);
        if quota.used_bytes.saturating_add(size_bytes) > quota.quota_bytes {
            return Err(AppError::StorageQuotaExceeded(format!(
                "Vượt hạn mức dung lượng lưu trữ ({} + {} > {} bytes)",
                quota.used_bytes, size_bytes, quota.quota_bytes
            )));
        }

        if let Some(bytes) = fallback_bytes {
            db.object_blobs.insert(object_key.to_string(), bytes);
        }

        let now = Utc::now();
        let doc = StoredPersonalDocument {
            id: doc_id,
            owner_id,
            folder_id,
            name: name.to_string(),
            name_normalized: normalize_vietnamese(name),
            mime_type: mime_type.to_string(),
            size_bytes,
            sha256: sha256.to_string(),
            object_key: object_key.to_string(),
            scan_status: scan_status.to_string(),
            source_attachment_id,
            created_at: now,
            updated_at: now,
        };
        let dto = Self::document_to_dto(&doc);
        db.personal_documents.insert(doc.id, doc);
        Ok(dto)
    }

    pub async fn ensure_document_quota_and_folder(
        &self,
        owner_id: Uuid,
        folder_id: Option<Uuid>,
        incoming_bytes: u64,
    ) -> Result<(), AppError> {
        let db = self.inner.read().await;
        if let Some(fid) = folder_id {
            let ok = db
                .personal_folders
                .get(&fid)
                .map(|f| f.owner_id == owner_id)
                .unwrap_or(false);
            if !ok {
                return Err(AppError::NotFound("Folder not found".to_string()));
            }
        }
        let quota = Self::compute_quota_locked(&db, owner_id);
        if quota.used_bytes.saturating_add(incoming_bytes) > quota.quota_bytes {
            return Err(AppError::StorageQuotaExceeded(format!(
                "Vượt hạn mức dung lượng lưu trữ ({} + {} > {} bytes)",
                quota.used_bytes, incoming_bytes, quota.quota_bytes
            )));
        }
        Ok(())
    }

    pub async fn update_personal_document(
        &self,
        owner_id: Uuid,
        doc_id: Uuid,
        name: &str,
        folder_id: Option<Uuid>,
    ) -> Result<PersonalDocumentDto, AppError> {
        let mut db = self.inner.write().await;
        let exists = db
            .personal_documents
            .get(&doc_id)
            .map(|d| d.owner_id == owner_id)
            .unwrap_or(false);
        if !exists {
            return Err(AppError::NotFound("Document not found".to_string()));
        }
        if let Some(fid) = folder_id {
            let ok = db
                .personal_folders
                .get(&fid)
                .map(|f| f.owner_id == owner_id)
                .unwrap_or(false);
            if !ok {
                return Err(AppError::NotFound("Target folder not found".to_string()));
            }
        }
        let d = db.personal_documents.get_mut(&doc_id).expect("checked");
        d.name = name.to_string();
        d.name_normalized = normalize_vietnamese(name);
        d.folder_id = folder_id;
        d.updated_at = Utc::now();
        Ok(Self::document_to_dto(d))
    }

    pub async fn delete_personal_document(
        &self,
        owner_id: Uuid,
        doc_id: Uuid,
    ) -> Result<(Option<String>, StorageQuotaDto), AppError> {
        let mut db = self.inner.write().await;
        let belongs = db
            .personal_documents
            .get(&doc_id)
            .map(|d| d.owner_id == owner_id)
            .unwrap_or(false);
        if !belongs {
            return Err(AppError::NotFound("Document not found".to_string()));
        }
        let removed = db.personal_documents.remove(&doc_id).expect("checked");
        let unreferenced = if !Self::is_object_key_referenced(&db, &removed.object_key) {
            db.object_blobs.remove(&removed.object_key);
            Some(removed.object_key)
        } else {
            None
        };
        let quota = Self::compute_quota_locked(&db, owner_id);
        Ok((unreferenced, quota))
    }

    pub async fn get_personal_document_for_download(
        &self,
        owner_id: Uuid,
        doc_id: Uuid,
    ) -> Result<(PersonalDocumentDto, String, Option<Vec<u8>>), AppError> {
        let db = self.inner.read().await;
        let d = db
            .personal_documents
            .get(&doc_id)
            .ok_or_else(|| AppError::NotFound("Document not found".to_string()))?;
        if d.owner_id != owner_id {
            return Err(AppError::NotFound("Document not found".to_string()));
        }
        let bytes = db.object_blobs.get(&d.object_key).cloned().or_else(|| {
            db.attachments
                .values()
                .find(|a| a.object_key == d.object_key && a.data.is_some())
                .and_then(|a| a.data.clone())
        });
        Ok((Self::document_to_dto(d), d.object_key.clone(), bytes))
    }

    pub async fn create_attachment_from_document(
        &self,
        owner_id: Uuid,
        doc_id: Uuid,
    ) -> Result<(Uuid, PersonalDocumentDto), AppError> {
        let mut db = self.inner.write().await;
        let doc = db
            .personal_documents
            .get(&doc_id)
            .ok_or_else(|| AppError::NotFound("Document not found".to_string()))?
            .clone();
        if doc.owner_id != owner_id {
            return Err(AppError::NotFound("Document not found".to_string()));
        }
        if doc.scan_status == "infected" {
            return Err(AppError::Forbidden(
                "This file was flagged as infected and cannot be shared".to_string(),
            ));
        }

        let att_id = Uuid::now_v7();
        let data = db.object_blobs.get(&doc.object_key).cloned().or_else(|| {
            db.attachments
                .values()
                .find(|a| a.object_key == doc.object_key && a.data.is_some())
                .and_then(|a| a.data.clone())
        });
        if let Some(bytes) = &data {
            db.object_blobs
                .entry(doc.object_key.clone())
                .or_insert_with(|| bytes.clone());
        }
        db.attachments.insert(
            att_id,
            StoredAttachment {
                id: att_id,
                uploader_id: owner_id,
                original_filename: doc.name.clone(),
                mime_type: doc.mime_type.clone(),
                size_bytes: doc.size_bytes,
                sha256: doc.sha256.clone(),
                object_key: doc.object_key.clone(),
                scan_status: doc.scan_status.clone(),
                data,
                message_id: None,
                conversation_id: None,
            },
        );
        Ok((att_id, Self::document_to_dto(&doc)))
    }

    pub async fn upsert_call_session(
        &self,
        conversation_id: Uuid,
        room_name: &str,
        initiator_id: Uuid,
        media_type: &str,
    ) -> Uuid {
        let mut db = self.inner.write().await;
        if let Some(existing) = db.call_sessions.get_mut(room_name) {
            existing.media_type = media_type.to_string();
            if existing.status == "ended" {
                existing.status = "ringing".to_string();
                existing.ended_at = None;
            }
            return existing.id;
        }
        let id = Uuid::now_v7();
        db.call_sessions.insert(
            room_name.to_string(),
            StoredCallSession {
                id,
                conversation_id,
                room_name: room_name.to_string(),
                initiator_id,
                media_type: media_type.to_string(),
                status: "ringing".to_string(),
                started_at: Utc::now(),
                ended_at: None,
            },
        );
        id
    }

    pub async fn list_call_history(
        &self,
        user_id: Uuid,
    ) -> Vec<crate::modules::call::CallHistoryDto> {
        let db = self.inner.read().await;
        let mut items: Vec<crate::modules::call::CallHistoryDto> = db
            .call_sessions
            .values()
            .filter(|cs| {
                db.conversations
                    .get(&cs.conversation_id)
                    .map(|c| c.member_ids.contains(&user_id))
                    .unwrap_or(false)
            })
            .map(|cs| {
                let title = db
                    .conversations
                    .get(&cs.conversation_id)
                    .and_then(|c| c.title.clone())
                    .unwrap_or_else(|| "Cuộc gọi nội bộ".to_string());
                crate::modules::call::CallHistoryDto {
                    id: cs.id,
                    conversation_id: cs.conversation_id,
                    conversation_title: title,
                    room_name: cs.room_name.clone(),
                    initiator_id: cs.initiator_id,
                    media_type: cs.media_type.clone(),
                    status: cs.status.clone(),
                    started_at: cs.started_at,
                    ended_at: cs.ended_at,
                }
            })
            .collect();
        items.sort_by_key(|c| std::cmp::Reverse(c.started_at));
        items.truncate(50);
        items
    }

    pub async fn apply_livekit_webhook(
        &self,
        event: &str,
        room_name: &str,
        _participant_id: Option<Uuid>,
    ) {
        let mut db = self.inner.write().await;
        if let Some(cs) = db.call_sessions.get_mut(room_name) {
            match event {
                "room_started" => cs.status = "active".to_string(),
                "room_finished" => {
                    cs.status = "ended".to_string();
                    cs.ended_at = Some(Utc::now());
                }
                _ => {}
            }
        }
    }

    pub async fn apply_call_signal_status(
        &self,
        conversation_id: Uuid,
        signal: shared_protocol::messaging::CallSignalKind,
    ) {
        use shared_protocol::messaging::CallSignalKind;
        let room_name = format!("conv-{conversation_id}");
        let mut db = self.inner.write().await;
        if let Some(cs) = db.call_sessions.get_mut(&room_name) {
            match signal {
                CallSignalKind::Accept => cs.status = "active".to_string(),
                CallSignalKind::Decline | CallSignalKind::Hangup | CallSignalKind::Busy => {
                    cs.status = "ended".to_string();
                    cs.ended_at = Some(Utc::now());
                }
                CallSignalKind::OfferRing => {
                    cs.status = "ringing".to_string();
                    cs.ended_at = None;
                }
            }
        }
    }
}

#[cfg(test)]
mod audit_chain_tests {
    use super::*;
    use crate::modules::audit::now_truncated_millis;

    #[tokio::test]
    async fn hash_chain_detects_tampered_metadata() {
        let mem = MemoryStore::new();
        mem.record_audit_chained(
            Uuid::now_v7(),
            now_truncated_millis(),
            None,
            None,
            Some("10.0.2.10".to_string()),
            Some("test-agent".to_string()),
            Some("req-1".to_string()),
            AuditCategory::Auth,
            AuditSeverity::Info,
            AuditOutcome::Success,
            "auth.login",
            "user",
            None,
            r#"{"ok":true}"#.to_string(),
        )
        .await;
        mem.record_audit_chained(
            Uuid::now_v7(),
            now_truncated_millis(),
            None,
            None,
            Some("10.0.2.10".to_string()),
            Some("test-agent".to_string()),
            Some("req-2".to_string()),
            AuditCategory::Admin,
            AuditSeverity::Warning,
            AuditOutcome::Success,
            "admin.revoke_sessions",
            "user",
            None,
            r#"{"revoked_devices":1}"#.to_string(),
        )
        .await;

        let ok = mem.verify_audit_chain().await;
        assert!(ok.valid);
        assert_eq!(ok.checked_count, 2);

        // Tamper with entry #2 metadata
        let tampered_id = {
            let mut db = mem.inner.write().await;
            let e = &mut db.audit_logs[1];
            e.metadata_json = r#"{"revoked_devices":99}"#.to_string();
            e.id
        };

        let broken = mem.verify_audit_chain().await;
        assert!(!broken.valid);
        assert_eq!(broken.first_broken_seq, Some(2));
        assert_eq!(broken.first_broken_id, Some(tampered_id));
    }
}
