pub mod clamav;
pub mod minio;
pub mod valkey;

pub use clamav::{ClamAvClient, ClamScanOutcome};
pub use minio::MinioClient;
pub use valkey::ValkeyClient;

use crate::error::AppError;
use chrono::Utc;
use std::collections::HashMap;
use std::sync::Arc;
use std::time::{Duration, Instant};
use tokio::sync::RwLock;
use uuid::Uuid;

/// Optional external infrastructure clients (Valkey/Redis, MinIO, ClamAV) with
/// graceful local fallbacks for development and unit testing.
#[derive(Clone, Default)]
pub struct InfraContext {
    pub valkey: Option<Arc<ValkeyClient>>,
    pub minio: Option<Arc<MinioClient>>,
    pub clamav: Option<Arc<ClamAvClient>>,
    local_rate_limits: Arc<RwLock<HashMap<String, (u64, Instant)>>>,
    local_revocations: Arc<RwLock<HashMap<String, (i64, Instant)>>>,
}

impl InfraContext {
    pub fn empty() -> Self {
        Self::default()
    }

    pub async fn mark_user_revoked(&self, user_id: Uuid, ttl_seconds: u64) {
        let now_ts = Utc::now().timestamp();
        let ttl = ttl_seconds.max(60);
        if let Some(vk) = &self.valkey {
            vk.mark_user_revoked(user_id, now_ts, ttl).await;
        }
        let expires = Instant::now() + Duration::from_secs(ttl);
        let mut guard = self.local_revocations.write().await;
        guard.retain(|_, (_, exp)| *exp > Instant::now());
        guard.insert(format!("u:{user_id}"), (now_ts, expires));
    }

    pub async fn mark_device_revoked(&self, user_id: Uuid, device_id: Uuid, ttl_seconds: u64) {
        let now_ts = Utc::now().timestamp();
        let ttl = ttl_seconds.max(60);
        if let Some(vk) = &self.valkey {
            vk.mark_device_revoked(user_id, device_id, now_ts, ttl).await;
        }
        let expires = Instant::now() + Duration::from_secs(ttl);
        let mut guard = self.local_revocations.write().await;
        guard.retain(|_, (_, exp)| *exp > Instant::now());
        guard.insert(format!("d:{user_id}:{device_id}"), (now_ts, expires));
    }

    pub async fn clear_device_revoked(&self, user_id: Uuid, device_id: Uuid) {
        if let Some(vk) = &self.valkey {
            vk.clear_device_revoked(user_id, device_id).await;
        }
        self.local_revocations
            .write()
            .await
            .remove(&format!("d:{user_id}:{device_id}"));
    }

    pub async fn is_token_revoked(&self, user_id: Uuid, device_id: Uuid, token_iat: i64) -> bool {
        {
            let now = Instant::now();
            let guard = self.local_revocations.read().await;
            if let Some((ts, exp)) = guard.get(&format!("u:{user_id}"))
                && *exp > now
                && token_iat <= *ts
            {
                return true;
            }
            if let Some((ts, exp)) = guard.get(&format!("d:{user_id}:{device_id}"))
                && *exp > now
                && token_iat <= *ts
            {
                return true;
            }
        }
        if let Some(vk) = &self.valkey {
            match vk.is_token_revoked(user_id, device_id, token_iat).await {
                Ok(revoked) => return revoked,
                Err(e) => {
                    tracing::debug!(error = %e, "valkey revocation check failed; using local map");
                }
            }
        }
        false
    }

    pub async fn check_auth_rate_limit(
        &self,
        key: &str,
        max_attempts: u64,
        window_seconds: u64,
    ) -> Result<(), AppError> {
        let allowed = if let Some(vk) = &self.valkey {
            match vk.check_rate_limit(key, max_attempts, window_seconds).await {
                Ok(ok) => ok,
                Err(e) => {
                    tracing::warn!(error = %e, "valkey rate limit failed; falling back to local");
                    self.check_local_rate_limit(key, max_attempts, window_seconds)
                        .await
                }
            }
        } else {
            self.check_local_rate_limit(key, max_attempts, window_seconds)
                .await
        };

        if !allowed {
            return Err(AppError::TooManyRequests(
                "Too many attempts. Please wait a few minutes and try again.".to_string(),
            ));
        }
        Ok(())
    }

    pub async fn reset_auth_rate_limit(&self, key: &str) {
        if let Some(vk) = &self.valkey {
            vk.reset_rate_limit(key).await;
        }
        self.local_rate_limits.write().await.remove(key);
    }

    async fn check_local_rate_limit(
        &self,
        key: &str,
        max_attempts: u64,
        window_seconds: u64,
    ) -> bool {
        let now = Instant::now();
        let window = Duration::from_secs(window_seconds);
        let mut guard = self.local_rate_limits.write().await;
        let entry = guard
            .entry(key.to_string())
            .or_insert((0, now + window));
        if now >= entry.1 {
            *entry = (0, now + window);
        }
        entry.0 += 1;
        entry.0 <= max_attempts
    }

    pub async fn scan_upload(&self, bytes: &[u8]) -> Result<ClamScanOutcome, AppError> {
        match &self.clamav {
            Some(client) => client.scan_bytes(bytes).await,
            None => Ok(ClamScanOutcome::Skipped),
        }
    }

    pub async fn scan_upload_file(
        &self,
        path: &std::path::Path,
    ) -> Result<ClamScanOutcome, AppError> {
        match &self.clamav {
            Some(client) => client.scan_file(path).await,
            None => Ok(ClamScanOutcome::Skipped),
        }
    }
}
