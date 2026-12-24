use crate::infra::ValkeyClient;
use shared_protocol::messaging::ServerWsEvent;
use shared_protocol::org::PresenceStatus;
use std::collections::HashMap;
use std::sync::Arc;
use tokio::sync::{RwLock, mpsc};
use uuid::Uuid;

const PRESENCE_TTL_SECONDS: u64 = 120;

struct ConnectionEntry {
    device_id: Uuid,
    tx: mpsc::UnboundedSender<String>,
}

/// Manages active multi-device WebSocket connections, live presence updates,
/// and optional Valkey (Redis) pub/sub cross-instance fan-out.
#[derive(Clone, Default)]
pub struct RealtimeHub {
    connections: Arc<RwLock<HashMap<Uuid, Vec<ConnectionEntry>>>>,
    preferred_presence: Arc<RwLock<HashMap<Uuid, PresenceStatus>>>,
    valkey: Arc<RwLock<Option<Arc<ValkeyClient>>>>,
}

impl RealtimeHub {
    pub fn new() -> Self {
        Self::default()
    }

    pub async fn attach_valkey(&self, valkey: Arc<ValkeyClient>) {
        *self.valkey.write().await = Some(valkey);
    }

    async fn valkey(&self) -> Option<Arc<ValkeyClient>> {
        self.valkey.read().await.clone()
    }

    pub async fn register(
        &self,
        user_id: Uuid,
        device_id: Uuid,
        preferred: PresenceStatus,
    ) -> (mpsc::UnboundedReceiver<String>, bool, PresenceStatus) {
        let (tx, rx) = mpsc::unbounded_channel();
        let became_online = {
            let mut guard = self.connections.write().await;
            let list = guard.entry(user_id).or_default();
            let was_empty = list.is_empty();
            list.push(ConnectionEntry { device_id, tx });
            was_empty
        };
        let mut pref_guard = self.preferred_presence.write().await;
        pref_guard.insert(user_id, preferred);
        drop(pref_guard);

        if let Some(vk) = self.valkey().await {
            if preferred == PresenceStatus::Offline {
                vk.clear_presence(user_id).await;
            } else {
                vk.set_presence(user_id, preferred, PRESENCE_TTL_SECONDS)
                    .await;
            }
        }

        (rx, became_online, preferred)
    }

    pub async fn unregister(&self, user_id: Uuid, device_id: Uuid) -> bool {
        let went_offline = {
            let mut guard = self.connections.write().await;
            let Some(list) = guard.get_mut(&user_id) else {
                return false;
            };
            if let Some(pos) = list.iter().position(|e| e.device_id == device_id) {
                list.remove(pos);
            }
            if list.is_empty() {
                guard.remove(&user_id);
                true
            } else {
                false
            }
        };

        if went_offline && let Some(vk) = self.valkey().await {
            vk.clear_presence(user_id).await;
        }
        went_offline
    }

    pub async fn set_preferred_presence(
        &self,
        user_id: Uuid,
        status: PresenceStatus,
    ) -> PresenceStatus {
        self.preferred_presence.write().await.insert(user_id, status);
        let effective = if self.is_online(user_id).await {
            status
        } else {
            PresenceStatus::Offline
        };
        if let Some(vk) = self.valkey().await {
            if effective == PresenceStatus::Offline {
                vk.clear_presence(user_id).await;
            } else {
                vk.set_presence(user_id, effective, PRESENCE_TTL_SECONDS)
                    .await;
            }
        }
        effective
    }

    pub async fn refresh_presence_ttl(&self, user_id: Uuid) {
        let effective = self.presence_of(user_id).await;
        if let Some(vk) = self.valkey().await {
            if effective == PresenceStatus::Offline {
                vk.clear_presence(user_id).await;
            } else {
                vk.set_presence(user_id, effective, PRESENCE_TTL_SECONDS)
                    .await;
            }
        }
    }

    pub async fn is_online(&self, user_id: Uuid) -> bool {
        self.connections.read().await.contains_key(&user_id)
    }

    pub async fn presence_of(&self, user_id: Uuid) -> PresenceStatus {
        if !self.is_online(user_id).await {
            return PresenceStatus::Offline;
        }
        self.preferred_presence
            .read()
            .await
            .get(&user_id)
            .copied()
            .unwrap_or(PresenceStatus::Online)
    }

    pub async fn connected_user_ids(&self) -> Vec<Uuid> {
        self.connections.read().await.keys().copied().collect()
    }

    pub async fn online_presences(&self) -> Vec<(Uuid, PresenceStatus)> {
        let connected: Vec<Uuid> = self.connections.read().await.keys().copied().collect();
        let prefs = self.preferred_presence.read().await;
        connected
            .into_iter()
            .filter_map(|uid| {
                let status = prefs.get(&uid).copied().unwrap_or(PresenceStatus::Online);
                if status == PresenceStatus::Offline {
                    None
                } else {
                    Some((uid, status))
                }
            })
            .collect()
    }

    pub async fn deliver_local_users(&self, user_ids: &[Uuid], json: &str) {
        let guard = self.connections.read().await;
        for uid in user_ids {
            if let Some(entries) = guard.get(uid) {
                for entry in entries {
                    let _ = entry.tx.send(json.to_string());
                }
            }
        }
    }

    pub async fn send_to_user(&self, user_id: Uuid, event: &ServerWsEvent) {
        let Ok(json) = serde_json::to_string(event) else {
            return;
        };
        let guard = self.connections.read().await;
        if let Some(entries) = guard.get(&user_id) {
            for entry in entries {
                let _ = entry.tx.send(json.clone());
            }
        }
    }

    pub async fn send_to_users(&self, user_ids: &[Uuid], event: &ServerWsEvent) {
        let Ok(json) = serde_json::to_string(event) else {
            return;
        };
        self.deliver_local_users(user_ids, &json).await;
        if let Some(vk) = self.valkey().await {
            vk.publish_deliver_users(user_ids, &json).await;
        }
    }

    pub async fn broadcast(&self, event: &ServerWsEvent) {
        let Ok(json) = serde_json::to_string(event) else {
            return;
        };
        let guard = self.connections.read().await;
        for entries in guard.values() {
            for entry in entries {
                let _ = entry.tx.send(json.clone());
            }
        }
    }

    pub async fn force_logout_local_user(&self, user_id: Uuid, reason: &str) -> usize {
        let payload = serde_json::to_string(&ServerWsEvent::ForceLogout {
            reason: reason.to_string(),
        })
        .unwrap_or_default();
        let mut guard = self.connections.write().await;
        if let Some(entries) = guard.remove(&user_id) {
            let count = entries.len();
            for entry in entries {
                if !payload.is_empty() {
                    let _ = entry.tx.send(payload.clone());
                }
            }
            count
        } else {
            0
        }
    }

    /// Sends a ForceLogout event to all devices of a user (locally and across
    /// clustered instances via Valkey Pub/Sub) and drops their local senders.
    pub async fn force_logout_user(&self, user_id: Uuid, reason: &str) -> usize {
        let count = self.force_logout_local_user(user_id, reason).await;
        if let Some(vk) = self.valkey().await {
            vk.clear_presence(user_id).await;
            vk.publish_force_logout(user_id, reason).await;
        }
        count
    }
}
