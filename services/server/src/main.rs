use hospital_chat_server::{
    build_router,
    config::AppConfig,
    infra::{ClamAvClient, InfraContext, MinioClient, ValkeyClient},
    logging::init_logging,
    modules::gc,
    state::{AppState, SecurityContext},
    store::{DataStore, MemoryStore, bootstrap_postgres_if_empty},
};
use sqlx::postgres::PgPoolOptions;
use std::net::SocketAddr;
use std::sync::Arc;
use std::time::Duration;

#[tokio::main]
async fn main() -> Result<(), Box<dyn std::error::Error>> {
    let _ = dotenvy::dotenv();

    let config = AppConfig::from_env();
    init_logging(&config);
    let security = SecurityContext::from_config(&config)?;

    let mut state = match &config.database_url {
        Some(url) => {
            tracing::info!("connecting to PostgreSQL");
            let pool = PgPoolOptions::new()
                .max_connections(config.db_max_connections)
                .acquire_timeout(Duration::from_secs(10))
                .connect(url)
                .await?;
            sqlx::migrate!("./migrations").run(&pool).await?;
            tracing::info!("database migrations applied");
            if let Some(admin_pw) = config.bootstrap_admin_password.as_deref() {
                bootstrap_postgres_if_empty(&pool, admin_pw, &security.envelope).await?;
            }
            AppState::new_postgres(config.clone(), pool, security)
        }
        None if config.is_production => {
            return Err("DATABASE_URL is required in production mode".into());
        }
        None => {
            tracing::warn!(
                "DATABASE_URL not set; using in-memory dev store (bootstrap admin: ADMIN001 / Admin#2026!)"
            );
            let mem = MemoryStore::new();
            mem.seed_dev_defaults(&security.envelope).await?;
            AppState::new_memory(config.clone(), mem, security)
        }
    };

    let mut infra = InfraContext::empty();

    // Valkey / Redis 8 (presence TTLs, auth rate limiting, cross-instance WS pub/sub)
    if let Some(valkey_url) = config.valkey_url.as_deref() {
        match ValkeyClient::connect(valkey_url).await {
            Ok(client) => {
                let arc = Arc::new(client);
                state.hub.attach_valkey(arc.clone()).await;
                arc.spawn_pubsub_listener(state.hub.clone());
                infra.valkey = Some(arc);
                tracing::info!("Valkey/Redis connected and pub/sub listener started");
            }
            Err(err) => {
                if config.is_production {
                    tracing::error!(error = %err, "Valkey/Redis unavailable at startup; continuing with local fallback");
                } else {
                    tracing::warn!(error = %err, "Valkey/Redis unavailable; using local fallback");
                }
            }
        }
    }

    // MinIO (S3-compatible internal object storage for avatars & media attachments)
    if let (Some(endpoint), Some(access_key), Some(secret_key)) = (
        config.minio_endpoint.as_deref(),
        config.minio_access_key.as_deref(),
        config.minio_secret_key.as_deref(),
    ) {
        match MinioClient::new(
            endpoint,
            access_key,
            secret_key,
            &config.minio_bucket,
            &config.minio_region,
        ) {
            Ok(client) => {
                let arc = Arc::new(client);
                match arc.ensure_bucket().await {
                    Ok(()) => {
                        tracing::info!(bucket = %config.minio_bucket, %endpoint, "MinIO storage connected and bucket ready");
                    }
                    Err(err) => {
                        tracing::error!(error = %err, bucket = %config.minio_bucket, "MinIO ensure_bucket failed at startup");
                    }
                }
                infra.minio = Some(arc);
            }
            Err(err) => {
                tracing::error!(error = %err, "MinIO client initialization failed");
            }
        }
    }

    // ClamAV offline antivirus scanner (optional Docker profile)
    if let Some(clamav_addr) = config.clamav_addr.as_deref() {
        let client = Arc::new(ClamAvClient::new(clamav_addr, config.clamav_required));
        match client.ping().await {
            Ok(()) => tracing::info!(%clamav_addr, "ClamAV offline scanner connected"),
            Err(err) => {
                tracing::warn!(%clamav_addr, required = config.clamav_required, error = %err, "ClamAV scanner not reachable at startup");
            }
        }
        infra.clamav = Some(client);
    }

    state = state.with_infra(infra);

    let (gc_stop_tx, gc_stop_rx) = tokio::sync::watch::channel(false);
    gc::spawn_gc_task(state.clone(), gc_stop_rx);

    let shutdown_state = state.clone();
    let pool_to_close = match &state.store {
        DataStore::Postgres(pool) => Some(pool.clone()),
        DataStore::Memory(_) => None,
    };

    let addr: SocketAddr = config.bind_addr.parse()?;
    let app = build_router(state);

    tracing::info!(
        %addr,
        air_gapped = true,
        log_dir = ?config.log_dir,
        log_format = %config.log_format,
        log_retention_days = config.log_retention_days,
        db_max_connections = config.db_max_connections,
        gc_interval_seconds = config.gc_interval_seconds,
        "hospital-chat-server listening"
    );
    let listener = tokio::net::TcpListener::bind(addr).await?;
    axum::serve(
        listener,
        app.into_make_service_with_connect_info::<SocketAddr>(),
    )
    .with_graceful_shutdown(async move {
        shutdown_signal().await;
        tracing::info!("shutdown signal received; stopping GC and disconnecting WebSockets");
        let _ = gc_stop_tx.send(true);
        shutdown_state.hub.shutdown_all().await;
    })
    .await?;

    if let Some(pool) = pool_to_close {
        pool.close().await;
    }

    tracing::info!("hospital-chat-server shut down cleanly");
    Ok(())
}

async fn shutdown_signal() {
    let ctrl_c = async {
        let _ = tokio::signal::ctrl_c().await;
    };

    #[cfg(unix)]
    let terminate = async {
        if let Ok(mut sig) =
            tokio::signal::unix::signal(tokio::signal::unix::SignalKind::terminate())
        {
            sig.recv().await;
        }
    };

    #[cfg(not(unix))]
    let terminate = std::future::pending::<()>();

    tokio::select! {
        _ = ctrl_c => {}
        _ = terminate => {}
    }
}
