use crate::security::RequireAdmin;
use crate::state::AppState;
use crate::store::DataStore;
use axum::{Json, extract::State};
use serde::Serialize;

#[derive(Serialize)]
pub struct ServerMetricsResponse {
    pub online_users: usize,
    pub connected_ws: usize,
    pub db_pool_size: u32,
    pub db_pool_idle: usize,
    pub uptime_seconds: u64,
}

pub async fn admin_metrics(
    State(state): State<AppState>,
    RequireAdmin(_claims): RequireAdmin,
) -> Json<ServerMetricsResponse> {
    let (online_users, connected_ws) = state.hub.connection_stats().await;
    let (db_pool_size, db_pool_idle) = match &state.store {
        DataStore::Postgres(pool) => (pool.size(), pool.num_idle()),
        DataStore::Memory(_) => (0, 0),
    };
    Json(ServerMetricsResponse {
        online_users,
        connected_ws,
        db_pool_size,
        db_pool_idle,
        uptime_seconds: state.started_at.elapsed().as_secs(),
    })
}

#[derive(Serialize)]
pub struct HealthComponents {
    pub database: &'static str,
    pub valkey: &'static str,
    pub minio: &'static str,
    pub clamav: &'static str,
    pub livekit: &'static str,
    pub coturn: &'static str,
}

#[derive(Serialize)]
pub struct HealthResponse {
    pub status: &'static str,
    pub service: &'static str,
    pub version: &'static str,
    pub air_gapped: bool,
    pub security_level: &'static str,
    pub components: HealthComponents,
}

pub async fn health_check(State(state): State<AppState>) -> Json<HealthResponse> {
    let db_fut = async {
        match &state.store {
            DataStore::Memory(_) => "memory",
            DataStore::Postgres(pool) => {
                match sqlx::query_scalar::<_, i32>("SELECT 1")
                    .fetch_one(pool)
                    .await
                {
                    Ok(_) => "ok",
                    Err(_) => "error",
                }
            }
        }
    };

    let valkey_fut = async {
        match &state.infra.valkey {
            Some(vk) => match vk.ping().await {
                Ok(_) => "ok",
                Err(_) => "error",
            },
            None => "not_configured",
        }
    };

    let minio_fut = async {
        match &state.infra.minio {
            Some(minio) => match minio.health_check().await {
                Ok(()) => "ok",
                Err(_) => "error",
            },
            None => "not_configured",
        }
    };

    let clamav_fut = async {
        match &state.infra.clamav {
            Some(clam) => match clam.ping().await {
                Ok(()) => "ok",
                Err(_) => "offline",
            },
            None => "not_configured",
        }
    };

    let (database, valkey, minio, clamav) =
        tokio::join!(db_fut, valkey_fut, minio_fut, clamav_fut);

    let livekit = if state.config.livekit_api_key.is_some()
        && state.config.livekit_api_secret.is_some()
    {
        "configured"
    } else {
        "not_configured"
    };
    let coturn = if state.config.turn_shared_secret.is_some() {
        "configured"
    } else {
        "not_configured"
    };

    let overall_status = if database == "error" { "degraded" } else { "ok" };

    Json(HealthResponse {
        status: overall_status,
        service: "hospital-chat-server",
        version: env!("CARGO_PKG_VERSION"),
        air_gapped: true,
        security_level: "level_1_envelope_plus_e2ee_opt_in",
        components: HealthComponents {
            database,
            valkey,
            minio,
            clamav,
            livekit,
            coturn,
        },
    })
}
