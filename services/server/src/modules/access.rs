use crate::error::AppError;
use crate::state::AppState;
use crate::store::DataStore;
use shared_protocol::auth::{Permission, PositionDto, UserRole, VisibilityScope};
use shared_protocol::messaging::ServerWsEvent;
use shared_protocol::org::{DepartmentDto, DepartmentUnitType, PresenceStatus, UserPresenceItem};
use sqlx::Row;
use std::collections::{HashSet, VecDeque};
use uuid::Uuid;

#[derive(Debug, Clone)]
pub struct EffectiveUserAccess {
    pub user_id: Uuid,
    pub employee_code: String,
    pub full_name: String,
    pub title: String,
    pub role: UserRole,
    pub department_id: Uuid,
    pub position_id: Option<Uuid>,
    pub position_name: String,
    pub permissions: HashSet<Permission>,
    pub effective_scope: VisibilityScope,
    pub effective_visible_department_ids: HashSet<Uuid>,
    pub avatar_version: i64,
    pub presence_preference: PresenceStatus,
}

impl EffectiveUserAccess {
    pub fn has_permission(&self, perm: Permission) -> bool {
        self.role.is_admin() || self.permissions.contains(&perm)
    }

    pub fn permissions_vec(&self) -> Vec<Permission> {
        if self.role.is_admin() {
            return Permission::all();
        }
        let mut out: Vec<Permission> = self.permissions.iter().copied().collect();
        out.sort_by_key(|p| p.as_str());
        out
    }

    pub fn visible_department_ids_vec(&self, all_departments: &[DepartmentDto]) -> Vec<Uuid> {
        match compute_visible_department_ids(self, all_departments) {
            None => all_departments.iter().map(|d| d.id).collect(),
            Some(set) => {
                let mut list: Vec<Uuid> = set.into_iter().collect();
                list.sort();
                list
            }
        }
    }
}

pub fn parse_permissions_json(value: &serde_json::Value) -> Vec<Permission> {
    value
        .as_array()
        .map(|arr| {
            arr.iter()
                .filter_map(|v| v.as_str().and_then(Permission::from_str_opt))
                .collect()
        })
        .unwrap_or_default()
}

pub fn parse_uuid_list_json(value: &serde_json::Value) -> Vec<Uuid> {
    value
        .as_array()
        .map(|arr| {
            arr.iter()
                .filter_map(|v| v.as_str().and_then(|s| Uuid::parse_str(s).ok()))
                .collect()
        })
        .unwrap_or_default()
}

pub fn parse_opt_uuid_list_json(value: Option<&serde_json::Value>) -> Option<Vec<Uuid>> {
    match value {
        Some(serde_json::Value::Null) | None => None,
        Some(v) => Some(parse_uuid_list_json(v)),
    }
}

pub fn permissions_to_json(perms: &[Permission]) -> serde_json::Value {
    let items: Vec<serde_json::Value> = perms
        .iter()
        .map(|p| serde_json::Value::String(p.as_str().to_string()))
        .collect();
    serde_json::Value::Array(items)
}

pub fn uuid_list_to_json(ids: &[Uuid]) -> serde_json::Value {
    let items: Vec<serde_json::Value> = ids
        .iter()
        .map(|id| serde_json::Value::String(id.to_string()))
        .collect();
    serde_json::Value::Array(items)
}

pub fn seed_default_positions() -> Vec<PositionDto> {
    use shared_protocol::auth::*;
    vec![
        PositionDto {
            id: POS_ADMIN_IT,
            code: "ADMIN_IT".to_string(),
            name: "Quản trị viên CNTT".to_string(),
            description: "Toàn quyền quản trị hệ thống, tài khoản, đơn vị, chức vụ và nhật ký kiểm toán.".to_string(),
            level: 1,
            is_system: true,
            permissions: Permission::all(),
            default_visibility_scope: VisibilityScope::AllHospital,
            default_visible_department_ids: Vec::new(),
            user_count: 0,
        },
        PositionDto {
            id: POS_BOARD_DIRECTOR,
            code: "BOARD_DIRECTOR".to_string(),
            name: "Ban Giám đốc".to_string(),
            description: "Lãnh đạo bệnh viện, xem toàn viện và phát thông báo khẩn toàn viện.".to_string(),
            level: 10,
            is_system: true,
            permissions: vec![
                Permission::ViewAuditLogs,
                Permission::BroadcastAllHospital,
                Permission::CreateDepartmentRoom,
                Permission::CreateGroupChat,
                Permission::SendUrgentAlert,
                Permission::ViewAllUsers,
            ],
            default_visibility_scope: VisibilityScope::AllHospital,
            default_visible_department_ids: Vec::new(),
            user_count: 0,
        },
        PositionDto {
            id: POS_DEPT_HEAD,
            code: "DEPT_HEAD".to_string(),
            name: "Trưởng khoa / phòng / trung tâm".to_string(),
            description: "Quản lý điều phối chuyên môn trong đơn vị và các đơn vị trực thuộc.".to_string(),
            level: 20,
            is_system: true,
            permissions: vec![
                Permission::CreateDepartmentRoom,
                Permission::CreateGroupChat,
                Permission::SendUrgentAlert,
            ],
            default_visibility_scope: VisibilityScope::DepartmentTree,
            default_visible_department_ids: Vec::new(),
            user_count: 0,
        },
        PositionDto {
            id: POS_DEPUTY_HEAD,
            code: "DEPUTY_HEAD".to_string(),
            name: "Phó khoa / phòng / trung tâm".to_string(),
            description: "Hỗ trợ trưởng đơn vị điều phối trong cây đơn vị trực thuộc.".to_string(),
            level: 30,
            is_system: true,
            permissions: vec![
                Permission::CreateDepartmentRoom,
                Permission::CreateGroupChat,
                Permission::SendUrgentAlert,
            ],
            default_visibility_scope: VisibilityScope::DepartmentTree,
            default_visible_department_ids: Vec::new(),
            user_count: 0,
        },
        PositionDto {
            id: POS_HEAD_NURSE,
            code: "HEAD_NURSE".to_string(),
            name: "Điều dưỡng trưởng".to_string(),
            description: "Điều phối kíp điều dưỡng trong cùng khoa/phòng/trung tâm.".to_string(),
            level: 40,
            is_system: true,
            permissions: vec![Permission::CreateGroupChat, Permission::SendUrgentAlert],
            default_visibility_scope: VisibilityScope::SameDepartment,
            default_visible_department_ids: Vec::new(),
            user_count: 0,
        },
        PositionDto {
            id: POS_DOCTOR,
            code: "DOCTOR".to_string(),
            name: "Bác sĩ".to_string(),
            description: "Bác sĩ điều trị, trao đổi và gửi hội chẩn khẩn cấp.".to_string(),
            level: 50,
            is_system: true,
            permissions: vec![Permission::CreateGroupChat, Permission::SendUrgentAlert],
            default_visibility_scope: VisibilityScope::SameDepartment,
            default_visible_department_ids: Vec::new(),
            user_count: 0,
        },
        PositionDto {
            id: POS_NURSE,
            code: "NURSE".to_string(),
            name: "Điều dưỡng".to_string(),
            description: "Điều dưỡng viên trực ca và trao đổi nội bộ trong đơn vị.".to_string(),
            level: 60,
            is_system: true,
            permissions: vec![Permission::CreateGroupChat, Permission::SendUrgentAlert],
            default_visibility_scope: VisibilityScope::SameDepartment,
            default_visible_department_ids: Vec::new(),
            user_count: 0,
        },
        PositionDto {
            id: POS_STAFF,
            code: "STAFF".to_string(),
            name: "Nhân viên".to_string(),
            description: "Nhân viên hành chính / hỗ trợ nội bộ.".to_string(),
            level: 70,
            is_system: true,
            permissions: vec![Permission::CreateGroupChat],
            default_visibility_scope: VisibilityScope::SameDepartment,
            default_visible_department_ids: Vec::new(),
            user_count: 0,
        },
    ]
}

pub fn compute_visible_department_ids(
    access: &EffectiveUserAccess,
    departments: &[DepartmentDto],
) -> Option<HashSet<Uuid>> {
    if access.role.is_admin()
        || access.permissions.contains(&Permission::ViewAllUsers)
        || access.effective_scope == VisibilityScope::AllHospital
    {
        return None;
    }

    match access.effective_scope {
        VisibilityScope::AllHospital => None,
        VisibilityScope::SameDepartment => {
            let mut set = HashSet::new();
            set.insert(access.department_id);
            Some(set)
        }
        VisibilityScope::SelectedDepartments => {
            Some(access.effective_visible_department_ids.clone())
        }
        VisibilityScope::DepartmentTree => {
            let mut visited = HashSet::new();
            let mut queue = VecDeque::new();
            visited.insert(access.department_id);
            queue.push_back(access.department_id);
            while let Some(current) = queue.pop_front() {
                for dept in departments {
                    if dept.parent_id == Some(current) && visited.insert(dept.id) {
                        queue.push_back(dept.id);
                    }
                }
            }
            Some(visited)
        }
    }
}

pub fn can_see_user(
    viewer: &EffectiveUserAccess,
    target_user_id: Uuid,
    target_dept_id: Uuid,
    visible_depts: &Option<HashSet<Uuid>>,
) -> bool {
    if target_user_id == viewer.user_id {
        return true;
    }
    match visible_depts {
        None => true,
        Some(set) => set.contains(&target_dept_id),
    }
}

pub fn would_create_department_cycle(
    departments: &[DepartmentDto],
    dept_id: Uuid,
    new_parent_id: Option<Uuid>,
) -> bool {
    let Some(mut cursor) = new_parent_id else {
        return false;
    };
    let mut visited = HashSet::new();
    visited.insert(dept_id);
    if !visited.insert(cursor) {
        return true;
    }
    loop {
        if cursor == dept_id {
            return true;
        }
        let next = departments
            .iter()
            .find(|d| d.id == cursor)
            .and_then(|d| d.parent_id);
        match next {
            Some(parent) => {
                if !visited.insert(parent) {
                    return true;
                }
                cursor = parent;
            }
            None => return false,
        }
    }
}

pub async fn load_all_departments(state: &AppState) -> Result<Vec<DepartmentDto>, AppError> {
    match &state.store {
        DataStore::Memory(mem) => Ok(mem.list_departments(true).await),
        DataStore::Postgres(pool) => {
            let rows = sqlx::query(
                r#"
                SELECT d.id, d.parent_id, d.code, d.name, d.sort_order, d.unit_type,
                       d.description, d.is_active,
                       (SELECT COUNT(*)::int FROM users u WHERE u.department_id = d.id AND u.status <> 'deactivated') AS staff_count
                FROM departments d
                ORDER BY d.sort_order ASC, d.name ASC
                "#,
            )
            .fetch_all(pool)
            .await
            .map_err(|e| AppError::Internal(format!("load departments failed: {e}")))?;

            Ok(rows
                .into_iter()
                .map(|r| DepartmentDto {
                    id: r.get("id"),
                    parent_id: r.get("parent_id"),
                    code: r.get("code"),
                    name: r.get("name"),
                    sort_order: r.get("sort_order"),
                    unit_type: DepartmentUnitType::from_db_str(&r.get::<String, _>("unit_type")),
                    description: r.get("description"),
                    is_active: r.get("is_active"),
                    staff_count: r.get::<i32, _>("staff_count").max(0) as u32,
                })
                .collect())
        }
    }
}

pub async fn resolve_user_access(
    state: &AppState,
    user_id: Uuid,
) -> Result<EffectiveUserAccess, AppError> {
    match &state.store {
        DataStore::Memory(mem) => mem.resolve_user_access(user_id).await,
        DataStore::Postgres(pool) => {
            let row = sqlx::query(
                r#"
                SELECT u.id, u.employee_code, u.full_name, u.title, u.role, u.department_id,
                       u.position_id, u.visibility_scope_override, u.visible_department_ids_override,
                       u.avatar_version, u.presence_preference,
                       p.name AS position_name, p.permissions AS pos_permissions,
                       p.default_visibility_scope AS pos_scope,
                       p.default_visible_department_ids AS pos_visible_depts
                FROM users u
                LEFT JOIN positions p ON p.id = u.position_id
                WHERE u.id = $1
                "#,
            )
            .bind(user_id)
            .fetch_optional(pool)
            .await
            .map_err(|e| AppError::Internal(format!("resolve user access failed: {e}")))?
            .ok_or_else(|| AppError::Unauthorized("User not found".to_string()))?;

            let role = UserRole::from_db_str(&r_str(&row, "role"));
            let pos_perms_val: Option<serde_json::Value> = row.get("pos_permissions");
            let mut permissions: HashSet<Permission> = pos_perms_val
                .as_ref()
                .map(parse_permissions_json)
                .unwrap_or_default()
                .into_iter()
                .collect();
            if role.is_admin() {
                permissions.extend(Permission::all());
            }

            let scope_override: Option<String> = row.get("visibility_scope_override");
            let pos_scope: Option<String> = row.get("pos_scope");
            let effective_scope = if role.is_admin() || permissions.contains(&Permission::ViewAllUsers)
            {
                VisibilityScope::AllHospital
            } else if let Some(s) = scope_override {
                VisibilityScope::from_db_str(&s)
            } else if let Some(s) = pos_scope {
                VisibilityScope::from_db_str(&s)
            } else {
                VisibilityScope::SameDepartment
            };

            let override_depts: Option<serde_json::Value> =
                row.get("visible_department_ids_override");
            let pos_depts: Option<serde_json::Value> = row.get("pos_visible_depts");
            let effective_visible_department_ids: HashSet<Uuid> =
                if let Some(ids) = parse_opt_uuid_list_json(override_depts.as_ref()) {
                    ids.into_iter().collect()
                } else {
                    pos_depts
                        .as_ref()
                        .map(parse_uuid_list_json)
                        .unwrap_or_default()
                        .into_iter()
                        .collect()
                };

            let presence_pref: String = row.get("presence_preference");
            Ok(EffectiveUserAccess {
                user_id: row.get("id"),
                employee_code: row.get("employee_code"),
                full_name: row.get("full_name"),
                title: row.get("title"),
                role,
                department_id: row.get("department_id"),
                position_id: row.get("position_id"),
                position_name: row
                    .get::<Option<String>, _>("position_name")
                    .unwrap_or_default(),
                permissions,
                effective_scope,
                effective_visible_department_ids,
                avatar_version: row.get("avatar_version"),
                presence_preference: PresenceStatus::from_db_str(&presence_pref),
            })
        }
    }
}

fn r_str(row: &sqlx::postgres::PgRow, col: &str) -> String {
    row.get(col)
}

pub async fn require_permission(
    state: &AppState,
    user_id: Uuid,
    perm: Permission,
) -> Result<EffectiveUserAccess, AppError> {
    let access = resolve_user_access(state, user_id).await?;
    if !access.has_permission(perm) {
        let _ = crate::modules::audit::record_security_event(
            &state.store,
            Some(user_id),
            None,
            "security.permission_denied",
            shared_protocol::auth::AuditSeverity::Warning,
            shared_protocol::auth::AuditOutcome::Denied,
            "permission",
            None,
            serde_json::json!({ "required": perm.as_str() }),
        )
        .await;
        return Err(AppError::Forbidden(format!(
            "Missing required permission: {}",
            perm.as_str()
        )));
    }
    Ok(access)
}

pub async fn require_any_permission(
    state: &AppState,
    user_id: Uuid,
    perms: &[Permission],
) -> Result<EffectiveUserAccess, AppError> {
    let access = resolve_user_access(state, user_id).await?;
    if !perms.iter().any(|p| access.has_permission(*p)) {
        let required: Vec<&str> = perms.iter().map(|p| p.as_str()).collect();
        let _ = crate::modules::audit::record_security_event(
            &state.store,
            Some(user_id),
            None,
            "security.permission_denied",
            shared_protocol::auth::AuditSeverity::Warning,
            shared_protocol::auth::AuditOutcome::Denied,
            "permission",
            None,
            serde_json::json!({ "required_any": required }),
        )
        .await;
        return Err(AppError::Forbidden(
            "Insufficient permissions for this action".to_string(),
        ));
    }
    Ok(access)
}

pub async fn get_user_department_id(state: &AppState, user_id: Uuid) -> Option<Uuid> {
    match &state.store {
        DataStore::Memory(mem) => mem.get_user_by_id(user_id).await.map(|u| u.department_id),
        DataStore::Postgres(pool) => {
            sqlx::query_scalar("SELECT department_id FROM users WHERE id = $1")
                .bind(user_id)
                .fetch_optional(pool)
                .await
                .ok()
                .flatten()
        }
    }
}

pub async fn assert_conversation_member(
    store: &DataStore,
    conversation_id: Uuid,
    user_id: Uuid,
) -> Result<(), AppError> {
    let is_member = match store {
        DataStore::Memory(mem) => mem
            .conversation_members(conversation_id)
            .await
            .is_some_and(|members| members.contains(&user_id)),
        DataStore::Postgres(pool) => {
            let found: Option<i32> = sqlx::query_scalar(
                "SELECT 1 FROM conversation_members WHERE conversation_id = $1 AND user_id = $2",
            )
            .bind(conversation_id)
            .bind(user_id)
            .fetch_optional(pool)
            .await
            .map_err(|e| AppError::Internal(format!("membership check failed: {e}")))?;
            found.is_some()
        }
    };
    if !is_member {
        return Err(AppError::Forbidden(
            "Not a member of this conversation".to_string(),
        ));
    }
    Ok(())
}

pub async fn shares_conversation(state: &AppState, user_a: Uuid, user_b: Uuid) -> bool {
    match &state.store {
        DataStore::Memory(mem) => mem.shares_conversation(user_a, user_b).await,
        DataStore::Postgres(pool) => {
            let found: Option<i32> = sqlx::query_scalar(
                r#"
                SELECT 1
                FROM conversation_members m1
                INNER JOIN conversation_members m2 ON m2.conversation_id = m1.conversation_id
                INNER JOIN conversations c ON c.id = m1.conversation_id
                WHERE m1.user_id = $1 AND m2.user_id = $2
                  AND NOT (c.type = 'department' AND COALESCE(c.title, '') = 'Thông báo toàn viện')
                LIMIT 1
                "#,
            )
            .bind(user_a)
            .bind(user_b)
            .fetch_optional(pool)
            .await
            .ok()
            .flatten();
            found.is_some()
        }
    }
}

pub fn build_connected_user_meta(
    access: &EffectiveUserAccess,
    all_departments: &[DepartmentDto],
) -> crate::realtime::ConnectedUserMeta {
    let visible = compute_visible_department_ids(access, all_departments);
    let is_all_hospital = visible.is_none();
    crate::realtime::ConnectedUserMeta {
        department_id: access.department_id,
        is_all_hospital,
        effective_scope: access.effective_scope,
        visible_departments: visible.unwrap_or_default(),
    }
}

pub async fn load_all_departments_cached(state: &AppState) -> Vec<DepartmentDto> {
    if let Some(cached) = state.hub.get_cached_departments().await {
        return cached;
    }
    let loaded = load_all_departments(state).await.unwrap_or_default();
    if !loaded.is_empty() {
        state.hub.set_cached_departments(loaded.clone()).await;
    }
    loaded
}

pub async fn refresh_connected_users_meta(state: &AppState) {
    let all_departments = load_all_departments(state).await.unwrap_or_default();
    state.hub.set_cached_departments(all_departments.clone()).await;
    let connected = state.hub.connected_user_ids().await;
    for uid in connected {
        if let Ok(access) = resolve_user_access(state, uid).await {
            let meta = build_connected_user_meta(&access, &all_departments);
            state.hub.update_user_meta(uid, meta).await;
        }
    }
}

pub async fn notify_visible_users_about_presence(
    state: &AppState,
    subject_user_id: Uuid,
    presence: PresenceStatus,
) {
    let snapshot = state.hub.connected_users_snapshot().await;
    let subject_dept_id = snapshot
        .iter()
        .find(|(uid, _, _)| *uid == subject_user_id)
        .and_then(|(_, _, meta)| meta.as_ref().map(|m| m.department_id));
    let subject_dept_id = match subject_dept_id {
        Some(id) => id,
        None => match get_user_department_id(state, subject_user_id).await {
            Some(id) => id,
            None => return,
        },
    };

    let mut targets = Vec::with_capacity(snapshot.len());
    for (viewer_id, _, viewer_meta) in snapshot {
        if viewer_id == subject_user_id {
            targets.push(viewer_id);
            continue;
        }
        if let Some(meta) = viewer_meta
            && meta.can_see(viewer_id, subject_user_id, subject_dept_id)
        {
            targets.push(viewer_id);
        }
    }

    if !targets.is_empty() {
        state
            .hub
            .send_to_users(
                &targets,
                &ServerWsEvent::PresenceUpdate {
                    user_id: subject_user_id,
                    presence,
                },
            )
            .await;
    }
}

pub async fn build_presence_snapshot_for_viewer(
    state: &AppState,
    viewer_id: Uuid,
) -> Vec<UserPresenceItem> {
    let Ok(viewer_access) = resolve_user_access(state, viewer_id).await else {
        return Vec::new();
    };
    let all_departments = load_all_departments_cached(state).await;
    let visible_depts = compute_visible_department_ids(&viewer_access, &all_departments);
    let snapshot = state.hub.connected_users_snapshot().await;
    let mut statuses = Vec::new();

    for (uid, presence, target_meta) in snapshot {
        if presence == PresenceStatus::Offline {
            continue;
        }
        if uid == viewer_id {
            statuses.push(UserPresenceItem {
                user_id: uid,
                presence,
            });
            continue;
        }
        let target_dept_id = match target_meta {
            Some(m) => Some(m.department_id),
            None => get_user_department_id(state, uid).await,
        };
        if let Some(dept_id) = target_dept_id
            && can_see_user(&viewer_access, uid, dept_id, &visible_depts)
        {
            statuses.push(UserPresenceItem {
                user_id: uid,
                presence,
            });
        }
    }
    statuses
}

async fn users_sharing_conversation_batch(
    state: &AppState,
    subject_user_id: Uuid,
    candidates: &[Uuid],
) -> HashSet<Uuid> {
    if candidates.is_empty() {
        return HashSet::new();
    }
    match &state.store {
        DataStore::Memory(mem) => {
            let mut out = HashSet::new();
            for &cid in candidates {
                if mem.shares_conversation(subject_user_id, cid).await {
                    out.insert(cid);
                }
            }
            out
        }
        DataStore::Postgres(pool) => {
            let rows: Vec<Uuid> = sqlx::query_scalar(
                r#"
                SELECT DISTINCT m2.user_id
                FROM conversation_members m1
                INNER JOIN conversation_members m2 ON m2.conversation_id = m1.conversation_id
                INNER JOIN conversations c ON c.id = m1.conversation_id
                WHERE m1.user_id = $1
                  AND m2.user_id = ANY($2)
                  AND NOT (c.type = 'department' AND COALESCE(c.title, '') = 'Thông báo toàn viện')
                "#,
            )
            .bind(subject_user_id)
            .bind(candidates)
            .fetch_all(pool)
            .await
            .unwrap_or_default();
            rows.into_iter().collect()
        }
    }
}

pub async fn notify_users_about_avatar(
    state: &AppState,
    subject_user_id: Uuid,
    avatar_version: i64,
) {
    let Some(subject_dept_id) = get_user_department_id(state, subject_user_id).await else {
        return;
    };
    let snapshot = state.hub.connected_users_snapshot().await;
    let mut targets = Vec::new();
    let mut need_shared_check = Vec::new();

    for (viewer_id, _, viewer_meta) in snapshot {
        if viewer_id == subject_user_id {
            targets.push(viewer_id);
            continue;
        }
        let allowed_by_scope = viewer_meta
            .as_ref()
            .is_some_and(|m| m.can_see(viewer_id, subject_user_id, subject_dept_id));
        if allowed_by_scope {
            targets.push(viewer_id);
        } else {
            need_shared_check.push(viewer_id);
        }
    }

    if !need_shared_check.is_empty() {
        let shared = users_sharing_conversation_batch(state, subject_user_id, &need_shared_check).await;
        targets.extend(shared);
    }

    if !targets.is_empty() {
        state
            .hub
            .send_to_users(
                &targets,
                &ServerWsEvent::AvatarUpdated {
                    user_id: subject_user_id,
                    avatar_version,
                },
            )
            .await;
    }
}
