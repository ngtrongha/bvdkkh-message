use crate::infra::ValkeyClient;
use shared_protocol::auth::VisibilityScope;
use shared_protocol::messaging::ServerWsEvent;
use shared_protocol::org::{DepartmentDto, PresenceStatus};
use std::collections::{HashMap, HashSet};
use std::sync::Arc;
use tokio::sync::{RwLock, mpsc};
use uuid::Uuid;

const PRESENCE_TTL_SECONDS: u64 = 120;
const WS_OUTBOUND_QUEUE_CAP: usize = 256;

/// Cached access/visibility metadata for an online user so presence/avatar
/// fan-out executes entirely in memory without N+1 SQL queries.
#[derive(Debug, Clone)]
pub struct ConnectedUserMeta {
    pub department_id: Uuid,
    pub is_all_hospital: bool,
    pub effective_scope: VisibilityScope,
    pub visible_departments: HashSet<Uuid>,
}

impl ConnectedUserMeta {
    pub fn can_see(&self, viewer_id: Uuid, target_id: Uuid, target_dept_id: Uuid) -> bool {
        if viewer_id == target_id || self.is_all_hospital {
            return true;
        }
        self.visible_departments.contains(&target_dept_id)
    }
}

struct ConnectionEntry {
    conn_id: Uuid,
    device_id: Uuid,
    tx: mpsc::Sender<String>,
}

/// Manages active multi-device WebSocket connections, bounded outbound queues,
/// live presence updates with in-memory visibility caching, and optional Valkey pub/sub fan-out.
#[derive(Clone, Default)]
pub struct RealtimeHub {
    connections: Arc<RwLock<HashMap<Uuid, Vec<ConnectionEntry>>>>,
    preferred_presence: Arc<RwLock<HashMap<Uuid, PresenceStatus>>>,
    user_meta: Arc<RwLock<HashMap<Uuid, ConnectedUserMeta>>>,
    departments_cache: Arc<RwLock<Option<Vec<DepartmentDto>>>>,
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

    pub async fn get_cached_departments(&self) -> Option<Vec<DepartmentDto>> {
        self.departments_cache.read().await.clone()
    }

    pub async fn set_cached_departments(&self, depts: Vec<DepartmentDto>) {
        *self.departments_cache.write().await = Some(depts);
    }

    pub async fn invalidate_departments_cache(&self) {
        *self.departments_cache.write().await = None;
    }

    pub async fn update_user_meta(&self, user_id: Uuid, meta: ConnectedUserMeta) {
        self.user_meta.write().await.insert(user_id, meta);
    }

    pub async fn clear_user_meta(&self, user_id: Uuid) {
        self.user_meta.write().await.remove(&user_id);
    }

    pub async fn register_with_meta(
        &self,
        user_id: Uuid,
        device_id: Uuid,
        preferred: PresenceStatus,
        meta: Option<ConnectedUserMeta>,
    ) -> (Uuid, mpsc::Receiver<String>, bool, PresenceStatus) {
        let conn_id = Uuid::now_v7();
        let (tx, rx) = mpsc::channel(WS_OUTBOUND_QUEUE_CAP);
        let became_online = {
            let mut guard = self.connections.write().await;
            let list = guard.entry(user_id).or_default();
            let was_empty = list.is_empty();
            // Replace any stale connection from the exact same device to prevent double delivery.
            list.retain(|e| e.device_id != device_id);
            list.push(ConnectionEntry {
                conn_id,
                device_id,
                tx,
            });
            was_empty
        };
        self.preferred_presence.write().await.insert(user_id, preferred);
        if let Some(m) = meta {
            self.user_meta.write().await.insert(user_id, m);
        }

        if let Some(vk) = self.valkey().await {
            if preferred == PresenceStatus::Offline {
                vk.clear_presence(user_id).await;
            } else {
                vk.set_presence(user_id, preferred, PRESENCE_TTL_SECONDS)
                    .await;
            }
        }

        (conn_id, rx, became_online, preferred)
    }

    pub async fn register(
        &self,
        user_id: Uuid,
        device_id: Uuid,
        preferred: PresenceStatus,
    ) -> (Uuid, mpsc::Receiver<String>, bool, PresenceStatus) {
        self.register_with_meta(user_id, device_id, preferred, None)
            .await
    }

    pub async fn unregister(&self, user_id: Uuid, conn_id: Uuid) -> bool {
        let went_offline = {
            let mut guard = self.connections.write().await;
            let Some(list) = guard.get_mut(&user_id) else {
                return false;
            };
            list.retain(|e| e.conn_id != conn_id);
            if list.is_empty() {
                guard.remove(&user_id);
                true
            } else {
                false
            }
        };

        if went_offline {
            self.user_meta.write().await.remove(&user_id);
            if let Some(vk) = self.valkey().await {
                vk.clear_presence(user_id).await;
            }
        }
        went_offline
    }

    pub async fn connected_users_snapshot(
        &self,
    ) -> Vec<(Uuid, PresenceStatus, Option<ConnectedUserMeta>)> {
        let connected: Vec<Uuid> = self.connections.read().await.keys().copied().collect();
        let prefs = self.preferred_presence.read().await;
        let metas = self.user_meta.read().await;
        connected
            .into_iter()
            .map(|uid| {
                let status = prefs.get(&uid).copied().unwrap_or(PresenceStatus::Online);
                let meta = metas.get(&uid).cloned();
                (uid, status, meta)
            })
            .collect()
    }

    pub async fn connection_stats(&self) -> (usize, usize) {
        let guard = self.connections.read().await;
        let online_users = guard.len();
        let total_sockets = guard.values().map(Vec::len).sum();
        (online_users, total_sockets)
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

    fn try_send_entry(entry: &ConnectionEntry, payload: String) -> bool {
        match entry.tx.try_send(payload) {
            Ok(()) => true,
            Err(mpsc::error::TrySendError::Full(_)) => {
                tracing::warn!(conn_id = %entry.conn_id, device_id = %entry.device_id, "dropping slow WebSocket client (outbound queue full)");
                false
            }
            Err(mpsc::error::TrySendError::Closed(_)) => false,
        }
    }

    pub async fn deliver_local_users(&self, user_ids: &[Uuid], json: &str) {
        let mut stale: Vec<(Uuid, Uuid)> = Vec::new();
        {
            let guard = self.connections.read().await;
            for uid in user_ids {
                if let Some(entries) = guard.get(uid) {
                    for entry in entries {
                        if !Self::try_send_entry(entry, json.to_string()) {
                            stale.push((*uid, entry.conn_id));
                        }
                    }
                }
            }
        }
        if !stale.is_empty() {
            let mut guard = self.connections.write().await;
            for (uid, cid) in stale {
                if let Some(entries) = guard.get_mut(&uid) {
                    entries.retain(|e| e.conn_id != cid);
                    if entries.is_empty() {
                        guard.remove(&uid);
                    }
                }
            }
        }
    }

    pub async fn send_to_user(&self, user_id: Uuid, event: &ServerWsEvent) {
        let Ok(json) = serde_json::to_string(event) else {
            return;
        };
        self.deliver_local_users(&[user_id], &json).await;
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
        let mut stale: Vec<(Uuid, Uuid)> = Vec::new();
        {
            let guard = self.connections.read().await;
            for (uid, entries) in guard.iter() {
                for entry in entries {
                    if !Self::try_send_entry(entry, json.clone()) {
                        stale.push((*uid, entry.conn_id));
                    }
                }
            }
        }
        if !stale.is_empty() {
            let mut guard = self.connections.write().await;
            for (uid, cid) in stale {
                if let Some(entries) = guard.get_mut(&uid) {
                    entries.retain(|e| e.conn_id != cid);
                    if entries.is_empty() {
                        guard.remove(&uid);
                    }
                }
            }
        }
    }

    pub async fn force_logout_local_user(&self, user_id: Uuid, reason: &str) -> usize {
        let payload = serde_json::to_string(&ServerWsEvent::ForceLogout {
            reason: reason.to_string(),
        })
        .unwrap_or_default();
        self.user_meta.write().await.remove(&user_id);
        let mut guard = self.connections.write().await;
        if let Some(entries) = guard.remove(&user_id) {
            let count = entries.len();
            for entry in entries {
                if !payload.is_empty() {
                    let _ = entry.tx.try_send(payload.clone());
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

    /// Gracefully disconnects all local WebSocket clients and clears their Valkey presence.
    pub async fn shutdown_all(&self) {
        let user_ids: Vec<Uuid> = {
            let mut guard = self.connections.write().await;
            let ids: Vec<Uuid> = guard.keys().copied().collect();
            guard.clear();
            ids
        };
        self.user_meta.write().await.clear();
        self.preferred_presence.write().await.clear();
        if let Some(vk) = self.valkey().await {
            for uid in user_ids {
                vk.clear_presence(uid).await;
            }
        }
    }
}
