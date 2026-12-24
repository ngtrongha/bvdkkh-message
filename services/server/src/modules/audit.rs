use crate::error::AppError;
use crate::store::DataStore;
use chrono::Utc;
use shared_protocol::auth::AuditLogDto;
use uuid::Uuid;

pub async fn record_audit_event(
    store: &DataStore,
    actor_user_id: Option<Uuid>,
    actor_device_id: Option<Uuid>,
    action: &str,
    target_type: &str,
    target_id: Option<Uuid>,
    metadata: serde_json::Value,
) -> Result<(), AppError> {
    let id = Uuid::now_v7();
    let now = Utc::now();
    tracing::info!(
        actor_user_id = ?actor_user_id,
        actor_device_id = ?actor_device_id,
        action,
        target_type,
        target_id = ?target_id,
        metadata = %metadata,
        "audit_event"
    );

    match store {
        DataStore::Postgres(pool) => {
            sqlx::query(
                r#"
                INSERT INTO audit_logs (id, actor_user_id, actor_device_id, action, target_type, target_id, metadata)
                VALUES ($1, $2, $3, $4, $5, $6, $7)
                "#,
            )
            .bind(id)
            .bind(actor_user_id)
            .bind(actor_device_id)
            .bind(action)
            .bind(target_type)
            .bind(target_id)
            .bind(metadata)
            .execute(pool)
            .await
            .map_err(|e| AppError::Internal(format!("failed to persist audit log: {e}")))?;
        }
        DataStore::Memory(mem) => {
            mem.record_audit(AuditLogDto {
                id,
                actor_user_id,
                actor_device_id,
                action: action.to_string(),
                target_type: target_type.to_string(),
                target_id,
                metadata_json: metadata.to_string(),
                created_at: now,
            })
            .await;
        }
    }

    Ok(())
}
