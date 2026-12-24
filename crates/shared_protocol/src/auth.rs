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
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct UpdateUserStatusRequest {
    pub status: AccountStatus,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct AuditLogDto {
    pub id: Uuid,
    pub actor_user_id: Option<Uuid>,
    pub actor_device_id: Option<Uuid>,
    pub action: String,
    pub target_type: String,
    pub target_id: Option<Uuid>,
    pub metadata_json: String,
    pub created_at: DateTime<Utc>,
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
}
