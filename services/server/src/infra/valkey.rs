use crate::realtime::RealtimeHub;
use futures_util::StreamExt;
use redis::AsyncCommands;
use redis::aio::ConnectionManager;
use serde::{Deserialize, Serialize};
use shared_protocol::org::PresenceStatus;
use std::time::{Duration, Instant};
use uuid::Uuid;

pub const REALTIME_FANOUT_CHANNEL: &str = "bvdkkh:realtime:fanout";
const PRESENCE_KEY_PREFIX: &str = "bvdkkh:presence:";
const RATE_LIMIT_KEY_PREFIX: &str = "bvdkkh:rl:";
const REVOKED_USER_KEY_PREFIX: &str = "bvdkkh:revoked:u:";
const REVOKED_DEVICE_KEY_PREFIX: &str = "bvdkkh:revoked:d:";

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(tag = "kind", rename_all = "snake_case")]
pub enum RealtimeFanoutKind {
    DeliverUsers {
        user_ids: Vec<Uuid>,
        event_json: String,
    },
    ForceLogout {
        user_id: Uuid,
        reason: String,
    },
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct RealtimeFanoutEnvelope {
    pub origin_instance_id: Uuid,
    pub payload: RealtimeFanoutKind,
}

/// Redis / Valkey 8 client used for presence TTLs, auth rate limiting, and
/// cross-instance WebSocket fan-out pub/sub.
#[derive(Clone)]
pub struct ValkeyClient {
    client: redis::Client,
    manager: ConnectionManager,
    instance_id: Uuid,
}

impl ValkeyClient {
    pub async fn connect(url: &str) -> Result<Self, String> {
        let client = redis::Client::open(url).map_err(|e| format!("invalid VALKEY_URL: {e}"))?;
        let mut manager = ConnectionManager::new(client.clone())
            .await
            .map_err(|e| format!("Valkey connection failed: {e}"))?;
        let _: String = redis::cmd("PING")
            .query_async(&mut manager)
            .await
            .map_err(|e| format!("Valkey PING failed: {e}"))?;

        Ok(Self {
            client,
            manager,
            instance_id: Uuid::now_v7(),
        })
    }

    pub fn instance_id(&self) -> Uuid {
        self.instance_id
    }

    pub async fn ping(&self) -> Result<u128, String> {
        let mut conn = self.manager.clone();
        let started = Instant::now();
        let _: String = tokio::time::timeout(
            Duration::from_secs(2),
            redis::cmd("PING").query_async(&mut conn),
        )
        .await
        .map_err(|_| "Valkey ping timed out".to_string())?
        .map_err(|e| e.to_string())?;
        Ok(started.elapsed().as_millis())
    }

    pub async fn set_presence(&self, user_id: Uuid, status: PresenceStatus, ttl_seconds: u64) {
        let mut conn = self.manager.clone();
        let key = format!("{PRESENCE_KEY_PREFIX}{user_id}");
        if let Err(e) = conn
            .set_ex::<_, _, ()>(&key, status.as_str(), ttl_seconds)
            .await
        {
            tracing::debug!(error = %e, %user_id, "valkey set_presence failed");
        }
    }

    pub async fn clear_presence(&self, user_id: Uuid) {
        let mut conn = self.manager.clone();
        let key = format!("{PRESENCE_KEY_PREFIX}{user_id}");
        if let Err(e) = conn.del::<_, ()>(&key).await {
            tracing::debug!(error = %e, %user_id, "valkey clear_presence failed");
        }
    }

    pub async fn check_rate_limit(
        &self,
        key: &str,
        max_attempts: u64,
        window_seconds: u64,
    ) -> Result<bool, String> {
        let mut conn = self.manager.clone();
        let redis_key = format!("{RATE_LIMIT_KEY_PREFIX}{key}");
        let count: u64 = conn
            .incr(&redis_key, 1u64)
            .await
            .map_err(|e| format!("valkey incr failed: {e}"))?;
        if count == 1 {
            let _: Result<(), _> = conn.expire(&redis_key, window_seconds as i64).await;
        }
        Ok(count <= max_attempts)
    }

    pub async fn reset_rate_limit(&self, key: &str) {
        let mut conn = self.manager.clone();
        let redis_key = format!("{RATE_LIMIT_KEY_PREFIX}{key}");
        let _: Result<(), _> = conn.del(&redis_key).await;
    }

    pub async fn mark_user_revoked(&self, user_id: Uuid, revoked_at: i64, ttl_seconds: u64) {
        let mut conn = self.manager.clone();
        let key = format!("{REVOKED_USER_KEY_PREFIX}{user_id}");
        if let Err(e) = conn
            .set_ex::<_, _, ()>(&key, revoked_at, ttl_seconds.max(60))
            .await
        {
            tracing::debug!(error = %e, %user_id, "valkey mark_user_revoked failed");
        }
    }

    pub async fn mark_device_revoked(
        &self,
        user_id: Uuid,
        device_id: Uuid,
        revoked_at: i64,
        ttl_seconds: u64,
    ) {
        let mut conn = self.manager.clone();
        let key = format!("{REVOKED_DEVICE_KEY_PREFIX}{user_id}:{device_id}");
        if let Err(e) = conn
            .set_ex::<_, _, ()>(&key, revoked_at, ttl_seconds.max(60))
            .await
        {
            tracing::debug!(error = %e, %user_id, %device_id, "valkey mark_device_revoked failed");
        }
    }

    pub async fn clear_device_revoked(&self, user_id: Uuid, device_id: Uuid) {
        let mut conn = self.manager.clone();
        let key = format!("{REVOKED_DEVICE_KEY_PREFIX}{user_id}:{device_id}");
        let _: Result<(), _> = conn.del(&key).await;
    }

    pub async fn is_token_revoked(
        &self,
        user_id: Uuid,
        device_id: Uuid,
        token_iat: i64,
    ) -> Result<bool, String> {
        let mut conn = self.manager.clone();
        let u_key = format!("{REVOKED_USER_KEY_PREFIX}{user_id}");
        let d_key = format!("{REVOKED_DEVICE_KEY_PREFIX}{user_id}:{device_id}");
        let (u_rev, d_rev): (Option<i64>, Option<i64>) = redis::pipe()
            .get(&u_key)
            .get(&d_key)
            .query_async(&mut conn)
            .await
            .map_err(|e| format!("valkey revocation lookup failed: {e}"))?;
        if u_rev.is_some_and(|ts| token_iat <= ts) {
            return Ok(true);
        }
        if d_rev.is_some_and(|ts| token_iat <= ts) {
            return Ok(true);
        }
        Ok(false)
    }

    pub async fn publish_deliver_users(&self, user_ids: &[Uuid], event_json: &str) {
        if user_ids.is_empty() {
            return;
        }
        let envelope = RealtimeFanoutEnvelope {
            origin_instance_id: self.instance_id,
            payload: RealtimeFanoutKind::DeliverUsers {
                user_ids: user_ids.to_vec(),
                event_json: event_json.to_string(),
            },
        };
        self.publish_envelope(&envelope).await;
    }

    pub async fn publish_force_logout(&self, user_id: Uuid, reason: &str) {
        let envelope = RealtimeFanoutEnvelope {
            origin_instance_id: self.instance_id,
            payload: RealtimeFanoutKind::ForceLogout {
                user_id,
                reason: reason.to_string(),
            },
        };
        self.publish_envelope(&envelope).await;
    }

    async fn publish_envelope(&self, envelope: &RealtimeFanoutEnvelope) {
        let Ok(raw) = serde_json::to_string(envelope) else {
            return;
        };
        let mut conn = self.manager.clone();
        if let Err(e) = conn
            .publish::<_, _, ()>(REALTIME_FANOUT_CHANNEL, raw)
            .await
        {
            tracing::debug!(error = %e, "valkey publish fanout failed");
        }
    }

    pub fn spawn_pubsub_listener(&self, hub: RealtimeHub) {
        let client = self.client.clone();
        let origin_id = self.instance_id;

        tokio::spawn(async move {
            loop {
                match client.get_async_pubsub().await {
                    Ok(mut pubsub) => {
                        if let Err(e) = pubsub.subscribe(REALTIME_FANOUT_CHANNEL).await {
                            tracing::warn!(error = %e, "valkey pubsub subscribe failed; retrying");
                            tokio::time::sleep(Duration::from_secs(3)).await;
                            continue;
                        }
                        tracing::info!(channel = REALTIME_FANOUT_CHANNEL, "valkey pubsub listener active");
                        let mut stream = pubsub.on_message();
                        while let Some(msg) = stream.next().await {
                            let Ok(payload) = msg.get_payload::<String>() else {
                                continue;
                            };
                            let Ok(env) = serde_json::from_str::<RealtimeFanoutEnvelope>(&payload)
                            else {
                                continue;
                            };
                            if env.origin_instance_id == origin_id {
                                continue;
                            }
                            match env.payload {
                                RealtimeFanoutKind::DeliverUsers {
                                    user_ids,
                                    event_json,
                                } => {
                                    hub.deliver_local_users(&user_ids, &event_json).await;
                                }
                                RealtimeFanoutKind::ForceLogout { user_id, reason } => {
                                    hub.force_logout_local_user(user_id, &reason).await;
                                }
                            }
                        }
                    }
                    Err(e) => {
                        tracing::warn!(error = %e, "valkey pubsub connection dropped; retrying");
                    }
                }
                tokio::time::sleep(Duration::from_secs(3)).await;
            }
        });
    }
}
