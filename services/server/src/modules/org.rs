use crate::error::AppError;
use crate::modules::access::{
    can_see_user, compute_visible_department_ids, load_all_departments, resolve_user_access,
};
use crate::security::RequireAuth;
use crate::state::AppState;
use crate::store::DataStore;
use axum::{
    Json,
    extract::{Query, State},
};
use serde::Deserialize;
use shared_protocol::auth::UserRole;
use shared_protocol::crypto::normalize_vietnamese;
use shared_protocol::org::{DepartmentDto, PresenceStatus, StaffProfileDto};
use sqlx::Row;

#[derive(Deserialize, Default)]
pub struct StaffQuery {
    pub q: Option<String>,
}

pub async fn list_departments(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
) -> Result<Json<Vec<DepartmentDto>>, AppError> {
    let viewer = resolve_user_access(&state, claims.sub).await?;
    let all_depts = load_all_departments(&state).await?;
    let active_depts: Vec<DepartmentDto> =
        all_depts.into_iter().filter(|d| d.is_active).collect();
    let visible = compute_visible_department_ids(&viewer, &active_depts);

    let items = match visible {
        None => active_depts,
        Some(allowed) => active_depts
            .into_iter()
            .filter(|d| allowed.contains(&d.id))
            .collect(),
    };

    Ok(Json(items))
}

pub async fn list_staff(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Query(query): Query<StaffQuery>,
) -> Result<Json<Vec<StaffProfileDto>>, AppError> {
    let viewer = resolve_user_access(&state, claims.sub).await?;
    let all_depts = load_all_departments(&state).await?;
    let visible = compute_visible_department_ids(&viewer, &all_depts);

    let mut items = match &state.store {
        DataStore::Memory(mem) => mem.list_staff().await,
        DataStore::Postgres(pool) => {
            let rows = sqlx::query(
                r#"
                SELECT u.id, u.employee_code, u.full_name, u.title, u.department_id,
                       u.role, u.position_id, COALESCE(p.name, '') AS position_name,
                       u.avatar_version
                FROM users u
                LEFT JOIN positions p ON p.id = u.position_id
                WHERE u.status = 'active'
                ORDER BY u.full_name ASC
                "#,
            )
            .fetch_all(pool)
            .await
            .map_err(|e| AppError::Internal(format!("list staff failed: {e}")))?;

            rows.into_iter()
                .map(|r| StaffProfileDto {
                    id: r.get("id"),
                    employee_code: r.get("employee_code"),
                    full_name: r.get("full_name"),
                    title: r.get("title"),
                    department_id: r.get("department_id"),
                    presence: PresenceStatus::Offline,
                    role: UserRole::from_db_str(&r.get::<String, _>("role")),
                    position_id: r.get("position_id"),
                    position_name: r.get("position_name"),
                    avatar_version: r.get("avatar_version"),
                })
                .collect()
        }
    };

    items.retain(|s| can_see_user(&viewer, s.id, s.department_id, &visible));

    if let Some(q) = query.q.as_deref() {
        let needle = normalize_vietnamese(q);
        if !needle.is_empty() {
            items.retain(|s| {
                let hay = normalize_vietnamese(&format!(
                    "{} {} {} {}",
                    s.full_name, s.employee_code, s.title, s.position_name
                ));
                hay.contains(&needle)
            });
        }
    }

    for staff in &mut items {
        staff.presence = state.hub.presence_of(staff.id).await;
    }

    Ok(Json(items))
}
