use crate::frb_generated::StreamSink;
use crate::transport::{LanConnectionConfig, ReconnectPolicy, http_client, ws_client};
use crate::{crypto, media};
use flutter_rust_bridge::frb;
use serde::{Deserialize, Serialize};
use shared_protocol::crypto::normalize_vietnamese;

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct EncryptedBlob {
    pub nonce: Vec<u8>,
    pub ciphertext: Vec<u8>,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct FileChunkPlan {
    pub index: u32,
    pub offset: u64,
    pub length: u64,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct LanHttpResponseDto {
    pub status_code: u16,
    pub body: String,
}

#[frb(init)]
pub fn init_app() {
    flutter_rust_bridge::setup_default_user_utils();
}

/// Smoke-check function for verifying `flutter_rust_bridge` v2 connectivity.
#[frb(sync)]
pub fn ping_rust_core() -> String {
    format!("bvdkkh_client_core/{}", env!("CARGO_PKG_VERSION"))
}

/// Normalizes Vietnamese text (including `đ/Đ` -> `d`) for SQLite FTS5 indexing & search.
#[frb(sync)]
pub fn normalize_vietnamese_for_search(text: String) -> String {
    normalize_vietnamese(&text)
}

/// Encrypts payload bytes using AES-256-GCM with a random 96-bit nonce.
#[frb(sync)]
pub fn encrypt_envelope(key_32: Vec<u8>, plaintext: Vec<u8>) -> Result<EncryptedBlob, String> {
    let (nonce, ciphertext) =
        crypto::encrypt_aes_256_gcm(&key_32, &plaintext).map_err(|e| e.to_string())?;
    Ok(EncryptedBlob { nonce, ciphertext })
}

/// Decrypts payload bytes using AES-256-GCM.
#[frb(sync)]
pub fn decrypt_envelope(
    key_32: Vec<u8>,
    nonce_12: Vec<u8>,
    ciphertext: Vec<u8>,
) -> Result<Vec<u8>, String> {
    crypto::decrypt_aes_256_gcm(&key_32, &nonce_12, &ciphertext).map_err(|e| e.to_string())
}

/// Computes SHA-256 digest of a file in streaming 64 KiB chunks (safe for large medical files).
pub async fn hash_file_sha256(path: String) -> Result<String, String> {
    tokio::task::spawn_blocking(move || media::sha256_file_hex(&path).map_err(|e| e.to_string()))
        .await
        .map_err(|e| e.to_string())?
}

/// Splits a file into sequential resumable upload chunks.
#[frb(sync)]
pub fn plan_file_chunks(total_size: u64, chunk_size: u64) -> Vec<FileChunkPlan> {
    media::build_chunk_plan(total_size, chunk_size)
}

/// Validates air-gapped TLS and Internal Root CA pinning settings.
#[frb(sync)]
pub fn validate_lan_config(
    server_base_url: String,
    ws_url: String,
    pinned_root_ca_pem: Vec<u8>,
    allow_insecure_dev_loopback: bool,
) -> Result<(), String> {
    let cfg = LanConnectionConfig {
        server_base_url,
        ws_url,
        pinned_root_ca_pem,
        allow_insecure_dev_loopback,
        reconnect: ReconnectPolicy::default(),
    };
    cfg.validate().map_err(|e| e.to_string())
}

/// Executes an HTTP/HTTPS request against the hospital LAN backend with optional pinned CA.
pub async fn lan_http_request(
    method: String,
    url: String,
    bearer_token: Option<String>,
    body_json: Option<String>,
    pinned_ca_pem: Option<Vec<u8>>,
) -> Result<LanHttpResponseDto, String> {
    let resp = http_client::execute_lan_http_request(
        &method,
        &url,
        bearer_token.as_deref(),
        body_json.as_deref(),
        pinned_ca_pem.as_deref(),
    )
    .await?;
    Ok(LanHttpResponseDto {
        status_code: resp.status_code,
        body: resp.body,
    })
}

/// Connects to the hospital WebSocket gateway and streams JSON events to Dart.
pub async fn connect_ws_stream(
    ws_url: String,
    bearer_token: String,
    sink: StreamSink<String>,
) -> Result<(), String> {
    ws_client::start_ws_loop(ws_url, bearer_token, move |event_json| {
        sink.add(event_json).is_ok()
    })
    .await
}

/// Sends a JSON `ClientWsEvent` over the active WebSocket connection.
pub async fn ws_send_event(event_json: String) -> Result<(), String> {
    ws_client::send_ws_text(event_json).await
}

/// Closes the active WebSocket connection gracefully.
pub async fn ws_disconnect() {
    ws_client::stop_ws().await;
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn ping_returns_crate_version() {
        assert!(ping_rust_core().starts_with("bvdkkh_client_core/"));
    }

    #[test]
    fn normalize_delegates_to_shared_protocol() {
        assert_eq!(
            normalize_vietnamese_for_search("Đơn thuốc cấp cứu".to_string()),
            "don thuoc cap cuu"
        );
    }

    #[test]
    fn envelope_round_trip_and_wrong_key_rejected() {
        let key = vec![7u8; 32];
        let wrong_key = vec![8u8; 32];
        let plaintext = b"Ket qua X-quang phong 204".to_vec();

        let blob = encrypt_envelope(key.clone(), plaintext.clone()).expect("encrypt");
        assert_eq!(blob.nonce.len(), 12);

        let decrypted =
            decrypt_envelope(key, blob.nonce.clone(), blob.ciphertext.clone()).expect("decrypt");
        assert_eq!(decrypted, plaintext);

        assert!(decrypt_envelope(wrong_key, blob.nonce, blob.ciphertext).is_err());
    }
}
