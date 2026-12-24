use crate::auth::UserRole;
use serde::{Deserialize, Serialize};
use uuid::Uuid;

#[derive(Debug, Clone, Copy, PartialEq, Eq, Default, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum PresenceStatus {
    Online,
    OnDuty,
    Busy,
    #[default]
    Offline,
}

impl PresenceStatus {
    pub fn as_str(&self) -> &'static str {
        match self {
            Self::Online => "online",
            Self::OnDuty => "on_duty",
            Self::Busy => "busy",
            Self::Offline => "offline",
        }
    }

    pub fn from_db_str(raw: &str) -> Self {
        match raw {
            "online" => Self::Online,
            "on_duty" => Self::OnDuty,
            "busy" => Self::Busy,
            _ => Self::Offline,
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Default, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum DepartmentUnitType {
    Board,
    #[default]
    Khoa,
    Phong,
    TrungTam,
    ToTruc,
}

impl DepartmentUnitType {
    pub fn as_str(&self) -> &'static str {
        match self {
            Self::Board => "board",
            Self::Khoa => "khoa",
            Self::Phong => "phong",
            Self::TrungTam => "trung_tam",
            Self::ToTruc => "to_truc",
        }
    }

    pub fn from_db_str(raw: &str) -> Self {
        match raw {
            "board" => Self::Board,
            "phong" => Self::Phong,
            "trung_tam" => Self::TrungTam,
            "to_truc" => Self::ToTruc,
            _ => Self::Khoa,
        }
    }
}

fn default_true() -> bool {
    true
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct DepartmentDto {
    pub id: Uuid,
    pub parent_id: Option<Uuid>,
    pub code: String,
    pub name: String,
    pub sort_order: i32,
    #[serde(default)]
    pub unit_type: DepartmentUnitType,
    #[serde(default)]
    pub description: String,
    #[serde(default = "default_true")]
    pub is_active: bool,
    #[serde(default)]
    pub staff_count: u32,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct CreateDepartmentRequest {
    pub parent_id: Option<Uuid>,
    pub code: String,
    pub name: String,
    #[serde(default)]
    pub unit_type: DepartmentUnitType,
    #[serde(default)]
    pub description: String,
    pub sort_order: Option<i32>,
    pub is_active: Option<bool>,
    pub auto_create_room: Option<bool>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct UpdateDepartmentRequest {
    pub parent_id: Option<Uuid>,
    pub code: String,
    pub name: String,
    #[serde(default)]
    pub unit_type: DepartmentUnitType,
    #[serde(default)]
    pub description: String,
    pub sort_order: Option<i32>,
    pub is_active: Option<bool>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct StaffProfileDto {
    pub id: Uuid,
    pub employee_code: String,
    pub full_name: String,
    pub title: String,
    pub department_id: Uuid,
    pub presence: PresenceStatus,
    #[serde(default = "default_staff_role")]
    pub role: UserRole,
    #[serde(default)]
    pub position_id: Option<Uuid>,
    #[serde(default)]
    pub position_name: String,
    #[serde(default)]
    pub avatar_version: i64,
}

fn default_staff_role() -> UserRole {
    UserRole::Staff
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct UserPresenceItem {
    pub user_id: Uuid,
    pub presence: PresenceStatus,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct UpdatePresenceRequest {
    pub presence: PresenceStatus,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct UpdateMyProfileRequest {
    pub full_name: String,
    pub title: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ChangeMyPasswordRequest {
    pub current_password: String,
    pub new_password: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct UploadAvatarRequest {
    pub filename: String,
    pub content_base64: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct AvatarMetadataDto {
    pub user_id: Uuid,
    pub avatar_version: i64,
    pub mime_type: String,
    pub size_bytes: u32,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct AvatarPayloadDto {
    pub user_id: Uuid,
    pub avatar_version: i64,
    pub mime_type: String,
    pub content_base64: String,
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn org_enums_round_trip() {
        assert_eq!(
            DepartmentUnitType::from_db_str(DepartmentUnitType::TrungTam.as_str()),
            DepartmentUnitType::TrungTam
        );
        assert_eq!(
            PresenceStatus::from_db_str(PresenceStatus::OnDuty.as_str()),
            PresenceStatus::OnDuty
        );
    }
}
