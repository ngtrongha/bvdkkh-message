use crate::config::AppConfig;
use crate::error::AppError;
use crate::infra::InfraContext;
use crate::realtime::RealtimeHub;
use crate::security::{EnvelopeEncryptor, TokenService};
use crate::store::{DataStore, MemoryStore};
use sqlx::PgPool;
use std::sync::Arc;
use std::time::Instant;

#[derive(Clone)]
pub struct SecurityContext {
    pub envelope: Arc<EnvelopeEncryptor>,
    pub tokens: Arc<TokenService>,
}

impl SecurityContext {
    pub fn from_config(config: &AppConfig) -> Result<Self, AppError> {
        let envelope = match &config.envelope_master_key_hex {
            Some(hex_key) => EnvelopeEncryptor::from_hex_with_previous(
                hex_key,
                config.envelope_key_version,
                config.envelope_previous_keys.as_deref(),
            )?,
            None if config.is_production => {
                return Err(AppError::Internal(
                    "ENVELOPE_MASTER_KEY_HEX is required in production".to_string(),
                ));
            }
            None => {
                tracing::warn!(
                    "ENVELOPE_MASTER_KEY_HEX not set; generating ephemeral key for development"
                );
                EnvelopeEncryptor::generate_ephemeral(config.envelope_key_version)
            }
        };

        let tokens = match &config.jwt_ed25519_private_key_b64 {
            Some(b64_key) => {
                TokenService::from_base64_seed(b64_key, config.access_token_ttl_seconds)?
            }
            None if config.is_production => {
                return Err(AppError::Internal(
                    "JWT_ED25519_PRIVATE_KEY_B64 is required in production".to_string(),
                ));
            }
            None => {
                tracing::warn!(
                    "JWT_ED25519_PRIVATE_KEY_B64 not set; generating ephemeral Ed25519 key for development"
                );
                TokenService::generate_ephemeral(config.access_token_ttl_seconds)
            }
        };

        Ok(Self {
            envelope: Arc::new(envelope),
            tokens: Arc::new(tokens),
        })
    }
}

#[derive(Clone)]
pub struct AppState {
    pub config: Arc<AppConfig>,
    pub store: DataStore,
    pub security: SecurityContext,
    pub hub: RealtimeHub,
    pub infra: InfraContext,
    pub started_at: Instant,
}

impl AppState {
    pub fn new_postgres(config: AppConfig, db: PgPool, security: SecurityContext) -> Self {
        Self {
            config: Arc::new(config),
            store: DataStore::Postgres(db),
            security,
            hub: RealtimeHub::new(),
            infra: InfraContext::empty(),
            started_at: Instant::now(),
        }
    }

    pub fn new_memory(config: AppConfig, memory: MemoryStore, security: SecurityContext) -> Self {
        Self {
            config: Arc::new(config),
            store: DataStore::Memory(Arc::new(memory)),
            security,
            hub: RealtimeHub::new(),
            infra: InfraContext::empty(),
            started_at: Instant::now(),
        }
    }

    pub fn with_infra(mut self, infra: InfraContext) -> Self {
        self.infra = infra;
        self
    }

    pub fn pg_pool(&self) -> Option<&PgPool> {
        self.store.pg_pool()
    }
}
