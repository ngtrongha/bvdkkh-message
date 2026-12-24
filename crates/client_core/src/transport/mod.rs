pub mod http_client;
pub mod ws_client;

use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ReconnectPolicy {
    pub initial_backoff_ms: u64,
    pub max_backoff_ms: u64,
    pub heartbeat_interval_ms: u64,
}

impl Default for ReconnectPolicy {
    fn default() -> Self {
        Self {
            initial_backoff_ms: 1_000,
            max_backoff_ms: 30_000,
            heartbeat_interval_ms: 20_000,
        }
    }
}

/// Air-gapped LAN transport configuration with mandatory Internal Root CA pinning.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct LanConnectionConfig {
    pub server_base_url: String,
    pub ws_url: String,
    pub pinned_root_ca_pem: Vec<u8>,
    pub allow_insecure_dev_loopback: bool,
    pub reconnect: ReconnectPolicy,
}

impl LanConnectionConfig {
    pub fn validate(&self) -> Result<(), &'static str> {
        let is_tls =
            self.server_base_url.starts_with("https://") && self.ws_url.starts_with("wss://");
        if !is_tls && !self.allow_insecure_dev_loopback {
            return Err("TLS 1.3 (https/wss) is required on hospital LAN");
        }
        if is_tls && self.pinned_root_ca_pem.is_empty() {
            return Err("pinned_root_ca_pem must be configured for Internal CA pinning");
        }
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn enforces_tls_and_pinning_on_lan() {
        let insecure = LanConnectionConfig {
            server_base_url: "http://chat.bvdkkh.local".to_string(),
            ws_url: "ws://chat.bvdkkh.local/api/v1/ws".to_string(),
            pinned_root_ca_pem: Vec::new(),
            allow_insecure_dev_loopback: false,
            reconnect: ReconnectPolicy::default(),
        };
        assert!(insecure.validate().is_err());

        let pinned = LanConnectionConfig {
            server_base_url: "https://chat.bvdkkh.local".to_string(),
            ws_url: "wss://chat.bvdkkh.local/api/v1/ws".to_string(),
            pinned_root_ca_pem: b"-----BEGIN CERTIFICATE-----\nDEMO\n-----END CERTIFICATE-----"
                .to_vec(),
            allow_insecure_dev_loopback: false,
            reconnect: ReconnectPolicy::default(),
        };
        assert!(pinned.validate().is_ok());
    }
}
