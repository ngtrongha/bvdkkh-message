use crate::state::AppState;
use crate::store::DataStore;
use sqlx::Row;
use std::time::Duration;
use tokio::sync::watch;

#[derive(Debug, Default, Clone, Copy)]
pub struct GcStats {
    pub deleted_pending_attachments: u64,
    pub deleted_revoked_devices: u64,
    pub deleted_expired_activations: u64,
}

/// Cleans up abandoned pending attachments (>24h), old revoked device rows (>30d),
/// and used/expired activation codes (>7d). No-op for the in-memory dev store.
pub async fn run_gc_once(state: &AppState) -> GcStats {
    let DataStore::Postgres(pool) = &state.store else {
        return GcStats::default();
    };

    let mut stats = GcStats::default();

    match sqlx::query(
        r#"
        DELETE FROM attachments
        WHERE scan_status = 'pending'
          AND message_id IS NULL
          AND created_at < NOW() - INTERVAL '24 hours'
        RETURNING object_key
        "#,
    )
    .fetch_all(pool)
    .await
    {
        Ok(rows) => {
            stats.deleted_pending_attachments = rows.len() as u64;
            if let Some(minio) = &state.infra.minio {
                for row in rows {
                    let key: String = row.get("object_key");
                    let still_referenced: bool = sqlx::query_scalar(
                        "SELECT EXISTS (SELECT 1 FROM attachments WHERE object_key = $1)",
                    )
                    .bind(&key)
                    .fetch_one(pool)
                    .await
                    .unwrap_or(true);
                    if !still_referenced
                        && let Err(e) = minio.delete_object(&key).await
                    {
                        tracing::warn!(object_key = %key, error = %e, "GC failed to delete MinIO object");
                    }
                }
            }
        }
        Err(e) => {
            tracing::warn!(error = %e, "GC failed deleting stale pending attachments");
        }
    }

    match sqlx::query(
        "DELETE FROM user_devices WHERE revoked_at IS NOT NULL AND revoked_at < NOW() - INTERVAL '30 days'",
    )
    .execute(pool)
    .await
    {
        Ok(res) => stats.deleted_revoked_devices = res.rows_affected(),
        Err(e) => tracing::warn!(error = %e, "GC failed deleting old revoked devices"),
    }

    match sqlx::query(
        r#"
        DELETE FROM activation_codes
        WHERE (used_at IS NOT NULL AND used_at < NOW() - INTERVAL '7 days')
           OR expires_at < NOW() - INTERVAL '7 days'
        "#,
    )
    .execute(pool)
    .await
    {
        Ok(res) => stats.deleted_expired_activations = res.rows_affected(),
        Err(e) => tracing::warn!(error = %e, "GC failed deleting expired activation codes"),
    }

    if stats.deleted_pending_attachments > 0
        || stats.deleted_revoked_devices > 0
        || stats.deleted_expired_activations > 0
    {
        tracing::info!(
            deleted_pending_attachments = stats.deleted_pending_attachments,
            deleted_revoked_devices = stats.deleted_revoked_devices,
            deleted_expired_activations = stats.deleted_expired_activations,
            "background GC cycle completed"
        );
    }

    stats
}

/// Spawns a periodic background GC task that stops cleanly when `stop_rx` receives `true`.
pub fn spawn_gc_task(state: AppState, mut stop_rx: watch::Receiver<bool>) {
    let interval_secs = state.config.gc_interval_seconds.max(60);
    tokio::spawn(async move {
        // Delay first cycle briefly so startup remains responsive.
        tokio::select! {
            _ = tokio::time::sleep(Duration::from_secs(60.min(interval_secs))) => {}
            _ = stop_rx.changed() => {
                if *stop_rx.borrow() {
                    return;
                }
            }
        }
        let mut ticker = tokio::time::interval(Duration::from_secs(interval_secs));
        loop {
            tokio::select! {
                _ = ticker.tick() => {
                    let _ = run_gc_once(&state).await;
                }
                _ = stop_rx.changed() => {
                    if *stop_rx.borrow() {
                        break;
                    }
                }
            }
        }
        tracing::info!("background GC task stopped");
    });
}
