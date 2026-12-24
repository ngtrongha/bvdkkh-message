use crate::org::PresenceStatus;
use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use uuid::Uuid;

// Fixed UUIDs for the 8 seeded system hospital positions
pub const POS_ADMIN_IT: Uuid = Uuid::from_u128(0x00000000_0000_4000_8000_000000000001);
pub const POS_BOARD_DIRECTOR: Uuid = Uuid::from_u128(0x00000000_0000_4000_8000_000000000002);
pub const POS_DEPT_HEAD: Uuid = Uuid::from_u128(0x00000000_0000_4000_8000_000000000003);
pub const POS_DEPUTY_HEAD: Uuid = Uuid::from_u128(0x00000000_0000_4000_8000_000000000004);
pub const POS_HEAD_NURSE: Uuid = Uuid::from_u128(0x00000000_0000_4000_8000_000000000005);
pub const POS_DOCTOR: Uuid = Uuid::from_u128(0x00000000_0000_4000_8000_000000000006);
pub const POS_NURSE: Uuid = Uuid::from_u128(0x00000000_0000_4000_8000_000000000007);
pub const POS_STAFF: Uuid = Uuid::from_u128(0x00000000_0000_4000_8000_000000000008);

#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Permission {
    ManageUsers,
    ManageDepartments,
    ManagePositions,
    ViewAuditLogs,
    BroadcastAllHospital,
    CreateDepartmentRoom,
    CreateGroupChat,
    SendUrgentAlert,
    ViewAllUsers,
}

impl Permission {
    pub fn all() -> Vec<Self> {
        vec![
            Self::ManageUsers,
            Self::ManageDepartments,
            Self::ManagePositions,
            Self::ViewAuditLogs,
            Self::BroadcastAllHospital,
            Self::CreateDepartmentRoom,
            Self::CreateGroupChat,
            Self::SendUrgentAlert,
            Self::ViewAllUsers,
        ]
    }

    pub fn as_str(&self) -> &'static str {
        match self {
            Self::ManageUsers => "manage_users",
            Self::ManageDepartments => "manage_departments",
            Self::ManagePositions => "manage_positions",
            Self::ViewAuditLogs => "view_audit_logs",
            Self::BroadcastAllHospital => "broadcast_all_hospital",
            Self::CreateDepartmentRoom => "create_department_room",
            Self::CreateGroupChat => "create_group_chat",
            Self::SendUrgentAlert => "send_urgent_alert",
            Self::ViewAllUsers => "view_all_users",
        }
    }

    pub fn from_str_opt(raw: &str) -> Option<Self> {
        match raw {
            "manage_users" => Some(Self::ManageUsers),
            "manage_departments" => Some(Self::ManageDepartments),
            "manage_positions" => Some(Self::ManagePositions),
            "view_audit_logs" => Some(Self::ViewAuditLogs),
            "broadcast_all_hospital" => Some(Self::BroadcastAllHospital),
            "create_department_room" => Some(Self::CreateDepartmentRoom),
            "create_group_chat" => Some(Self::CreateGroupChat),
            "send_urgent_alert" => Some(Self::SendUrgentAlert),
            "view_all_users" => Some(Self::ViewAllUsers),
            _ => None,
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Default, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum VisibilityScope {
    AllHospital,
    DepartmentTree,
    #[default]
    SameDepartment,
    SelectedDepartments,
}

impl VisibilityScope {
    pub fn as_str(&self) -> &'static str {
        match self {
            Self::AllHospital => "all_hospital",
            Self::DepartmentTree => "department_tree",
            Self::SameDepartment => "same_department",
            Self::SelectedDepartments => "selected_departments",
        }
    }

    pub fn from_db_str(raw: &str) -> Self {
        match raw {
            "all_hospital" => Self::AllHospital,
            "department_tree" => Self::DepartmentTree,
            "selected_departments" => Self::SelectedDepartments,
            _ => Self::SameDepartment,
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct PositionDto {
    pub id: Uuid,
    pub code: String,
    pub name: String,
    #[serde(default)]
    pub description: String,
    pub level: i32,
    #[serde(default)]
    pub is_system: bool,
    #[serde(default)]
    pub permissions: Vec<Permission>,
    #[serde(default)]
    pub default_visibility_scope: VisibilityScope,
    #[serde(default)]
    pub default_visible_department_ids: Vec<Uuid>,
    #[serde(default)]
    pub user_count: u32,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct CreatePositionRequest {
    pub code: String,
    pub name: String,
    #[serde(default)]
    pub description: String,
    pub level: Option<i32>,
    #[serde(default)]
    pub permissions: Vec<Permission>,
    #[serde(default)]
    pub default_visibility_scope: VisibilityScope,
    #[serde(default)]
    pub default_visible_department_ids: Vec<Uuid>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct UpdatePositionRequest {
    pub code: String,
    pub name: String,
    #[serde(default)]
    pub description: String,
    pub level: Option<i32>,
    #[serde(default)]
    pub permissions: Vec<Permission>,
    #[serde(default)]
    pub default_visibility_scope: VisibilityScope,
    #[serde(default)]
    pub default_visible_department_ids: Vec<Uuid>,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum UserRole {
    Admin,
    DepartmentHead,
    Doctor,
    Nurse,
    Staff,
}

impl UserRole {
    pub fn as_str(&self) -> &'static str {
        match self {
            Self::Admin => "admin",
            Self::DepartmentHead => "department_head",
            Self::Doctor => "doctor",
            Self::Nurse => "nurse",
            Self::Staff => "staff",
        }
    }

    pub fn is_admin(&self) -> bool {
        matches!(self, Self::Admin)
    }

    pub fn default_position_id(&self) -> Uuid {
        match self {
            Self::Admin => POS_ADMIN_IT,
            Self::DepartmentHead => POS_DEPT_HEAD,
            Self::Doctor => POS_DOCTOR,
            Self::Nurse => POS_NURSE,
            Self::Staff => POS_STAFF,
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum AccountStatus {
    PendingActivation,
    Active,
    Suspended,
    Deactivated,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct DeviceRegistration {
    pub device_id: Uuid,
    pub machine_name: String,
    pub os_platform: String,
    pub app_version: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct LoginRequest {
    pub employee_code: String,
    pub password: String,
    pub totp_code: Option<String>,
    pub device: DeviceRegistration,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ActivateAccountRequest {
    pub employee_code: String,
    pub activation_code: String,
    pub new_password: String,
    pub device: DeviceRegistration,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct RefreshTokenRequest {
    pub refresh_token: String,
    pub device_id: Uuid,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct AuthResponse {
    pub access_token: String,
    pub refresh_token: String,
    pub expires_in_seconds: i64,
    pub user_id: Uuid,
    pub employee_code: String,
    pub full_name: String,
    pub role: UserRole,
    pub must_change_password: bool,
    pub issued_at: DateTime<Utc>,
    #[serde(default)]
    pub title: String,
    #[serde(default)]
    pub department_id: Uuid,
    #[serde(default)]
    pub position_id: Option<Uuid>,
    #[serde(default)]
    pub position_name: String,
    #[serde(default)]
    pub permissions: Vec<Permission>,
    #[serde(default)]
    pub effective_visibility_scope: VisibilityScope,
    #[serde(default)]
    pub visible_department_ids: Vec<Uuid>,
    #[serde(default)]
    pub avatar_version: i64,
    #[serde(default)]
    pub presence: PresenceStatus,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct MeProfileDto {
    pub id: Uuid,
    pub employee_code: String,
    pub full_name: String,
    pub title: String,
    pub department_id: Uuid,
    pub role: UserRole,
    pub position_id: Option<Uuid>,
    pub position_name: String,
    pub permissions: Vec<Permission>,
    pub effective_visibility_scope: VisibilityScope,
    pub visible_department_ids: Vec<Uuid>,
    pub avatar_version: i64,
    pub presence: PresenceStatus,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ProvisionUserRequest {
    pub employee_code: String,
    pub full_name: String,
    pub title: String,
    pub department_id: Uuid,
    pub role: UserRole,
    pub activation_ttl_hours: Option<u32>,
    #[serde(default)]
    pub position_id: Option<Uuid>,
    #[serde(default)]
    pub visibility_scope_override: Option<VisibilityScope>,
    #[serde(default)]
    pub visible_department_ids_override: Option<Vec<Uuid>>,
    #[serde(default)]
    pub storage_quota_bytes: Option<u64>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct UpdateAdminUserRequest {
    pub full_name: String,
    pub title: String,
    pub department_id: Uuid,
    pub role: UserRole,
    #[serde(default)]
    pub position_id: Option<Uuid>,
    #[serde(default)]
    pub visibility_scope_override: Option<VisibilityScope>,
    #[serde(default)]
    pub visible_department_ids_override: Option<Vec<Uuid>>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ProvisionUserResponse {
    pub user_id: Uuid,
    pub employee_code: String,
    pub activation_code: String,
    pub expires_at: DateTime<Utc>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct BulkProvisionRequest {
    pub users: Vec<ProvisionUserRequest>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct BulkProvisionError {
    pub employee_code: String,
    pub reason: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct BulkProvisionResponse {
    pub provisioned: Vec<ProvisionUserResponse>,
    pub errors: Vec<BulkProvisionError>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct AdminUserSummary {
    pub id: Uuid,
    pub employee_code: String,
    pub full_name: String,
    pub title: String,
    pub department_id: Uuid,
    pub department_name: String,
    pub role: UserRole,
    pub status: AccountStatus,
    pub active_devices: u32,
    pub updated_at: DateTime<Utc>,
    #[serde(default)]
    pub position_id: Option<Uuid>,
    #[serde(default)]
    pub position_name: String,
    #[serde(default)]
    pub visibility_scope_override: Option<VisibilityScope>,
    #[serde(default)]
    pub visible_department_ids_override: Option<Vec<Uuid>>,
    #[serde(default)]
    pub effective_visibility_scope: VisibilityScope,
    #[serde(default)]
    pub avatar_version: i64,
    #[serde(default)]
    pub presence: PresenceStatus,
    #[serde(default = "crate::documents::default_storage_quota_bytes")]
    pub storage_quota_bytes: u64,
    #[serde(default)]
    pub storage_used_bytes: u64,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct UpdateUserStatusRequest {
    pub status: AccountStatus,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Default, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum AuditSeverity {
    #[default]
    Info,
    Warning,
    Critical,
}

impl AuditSeverity {
    pub fn as_str(&self) -> &'static str {
        match self {
            Self::Info => "info",
            Self::Warning => "warning",
            Self::Critical => "critical",
        }
    }

    pub fn from_db_str(raw: &str) -> Self {
        match raw.trim().to_ascii_lowercase().as_str() {
            "warning" => Self::Warning,
            "critical" => Self::Critical,
            _ => Self::Info,
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Default, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum AuditOutcome {
    #[default]
    Success,
    Failure,
    Denied,
}

impl AuditOutcome {
    pub fn as_str(&self) -> &'static str {
        match self {
            Self::Success => "success",
            Self::Failure => "failure",
            Self::Denied => "denied",
        }
    }

    pub fn from_db_str(raw: &str) -> Self {
        match raw.trim().to_ascii_lowercase().as_str() {
            "failure" => Self::Failure,
            "denied" => Self::Denied,
            _ => Self::Success,
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Default, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum AuditCategory {
    Auth,
    Admin,
    User,
    Chat,
    Media,
    Call,
    Security,
    #[default]
    System,
}

impl AuditCategory {
    pub fn as_str(&self) -> &'static str {
        match self {
            Self::Auth => "auth",
            Self::Admin => "admin",
            Self::User => "user",
            Self::Chat => "chat",
            Self::Media => "media",
            Self::Call => "call",
            Self::Security => "security",
            Self::System => "system",
        }
    }

    pub fn from_db_str(raw: &str) -> Self {
        match raw.trim().to_ascii_lowercase().as_str() {
            "auth" => Self::Auth,
            "admin" => Self::Admin,
            "user" => Self::User,
            "chat" => Self::Chat,
            "media" => Self::Media,
            "call" => Self::Call,
            "security" => Self::Security,
            _ => Self::System,
        }
    }

    pub fn infer_from_action(action: &str) -> Self {
        match action.split('.').next().unwrap_or_default() {
            "auth" => Self::Auth,
            "admin" => Self::Admin,
            "user" => Self::User,
            "chat" => Self::Chat,
            "media" => Self::Media,
            "call" => Self::Call,
            "security" => Self::Security,
            _ => Self::System,
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct AuditLogDto {
    pub id: Uuid,
    #[serde(default)]
    pub seq_no: i64,
    pub actor_user_id: Option<Uuid>,
    #[serde(default)]
    pub actor_employee_code: Option<String>,
    #[serde(default)]
    pub actor_full_name: Option<String>,
    pub actor_device_id: Option<Uuid>,
    #[serde(default)]
    pub actor_ip: Option<String>,
    #[serde(default)]
    pub user_agent: Option<String>,
    #[serde(default)]
    pub request_id: Option<String>,
    #[serde(default)]
    pub category: AuditCategory,
    #[serde(default)]
    pub severity: AuditSeverity,
    #[serde(default)]
    pub outcome: AuditOutcome,
    pub action: String,
    pub target_type: String,
    pub target_id: Option<Uuid>,
    pub metadata_json: String,
    #[serde(default)]
    pub prev_hash: String,
    #[serde(default)]
    pub entry_hash: String,
    pub created_at: DateTime<Utc>,
}

#[derive(Debug, Clone, Default, Serialize, Deserialize)]
pub struct AuditLogSummaryDto {
    pub total_24h: i64,
    pub critical_24h: i64,
    pub warning_24h: i64,
    pub failure_24h: i64,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct AuditLogPageResponse {
    pub items: Vec<AuditLogDto>,
    pub total: i64,
    pub limit: usize,
    pub offset: usize,
    pub has_more: bool,
    pub summary: AuditLogSummaryDto,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct AuditChainVerifyResponse {
    pub valid: bool,
    pub checked_count: i64,
    pub legacy_count: i64,
    pub first_broken_seq: Option<i64>,
    pub first_broken_id: Option<Uuid>,
    pub latest_seq: i64,
    pub latest_hash: Option<String>,
    pub message: String,
}

impl AccountStatus {
    pub fn as_str(&self) -> &'static str {
        match self {
            Self::PendingActivation => "pending_activation",
            Self::Active => "active",
            Self::Suspended => "suspended",
            Self::Deactivated => "deactivated",
        }
    }

    pub fn from_db_str(raw: &str) -> Self {
        match raw {
            "active" => Self::Active,
            "suspended" => Self::Suspended,
            "deactivated" => Self::Deactivated,
            _ => Self::PendingActivation,
        }
    }
}

impl UserRole {
    pub fn from_db_str(raw: &str) -> Self {
        match raw {
            "admin" => Self::Admin,
            "department_head" => Self::DepartmentHead,
            "doctor" => Self::Doctor,
            "nurse" => Self::Nurse,
            _ => Self::Staff,
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn permission_and_visibility_round_trip() {
        for perm in Permission::all() {
            assert_eq!(Permission::from_str_opt(perm.as_str()), Some(perm));
        }
        assert_eq!(
            VisibilityScope::from_db_str(VisibilityScope::SelectedDepartments.as_str()),
            VisibilityScope::SelectedDepartments
        );
        assert_eq!(UserRole::Doctor.default_position_id(), POS_DOCTOR);
    }

    #[test]
    fn audit_enums_round_trip_and_infer_category() {
        for sev in [
            AuditSeverity::Info,
            AuditSeverity::Warning,
            AuditSeverity::Critical,
        ] {
            assert_eq!(AuditSeverity::from_db_str(sev.as_str()), sev);
        }
        for out in [
            AuditOutcome::Success,
            AuditOutcome::Failure,
            AuditOutcome::Denied,
        ] {
            assert_eq!(AuditOutcome::from_db_str(out.as_str()), out);
        }
        for cat in [
            AuditCategory::Auth,
            AuditCategory::Admin,
            AuditCategory::User,
            AuditCategory::Chat,
            AuditCategory::Media,
            AuditCategory::Call,
            AuditCategory::Security,
            AuditCategory::System,
        ] {
            assert_eq!(AuditCategory::from_db_str(cat.as_str()), cat);
        }
        assert_eq!(
            AuditCategory::infer_from_action("auth.login_failed"),
            AuditCategory::Auth
        );
        assert_eq!(
            AuditCategory::infer_from_action("media.malware_blocked"),
            AuditCategory::Media
        );
        assert_eq!(
            AuditCategory::infer_from_action("security.permission_denied"),
            AuditCategory::Security
        );
        assert_eq!(
            AuditCategory::infer_from_action("unknown_action"),
            AuditCategory::System
        );
    }
}
