use reqwest::{Certificate, Client, Method};
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};
use std::collections::HashMap;
use std::sync::{Mutex, OnceLock};
use std::time::Duration;

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct LanHttpResponse {
    pub status_code: u16,
    pub body: String,
}

static CLIENT_POOL: OnceLock<Mutex<HashMap<String, Client>>> = OnceLock::new();

pub(crate) fn pooled_http_client(pinned_ca_pem: Option<&[u8]>) -> Result<Client, String> {
    #[allow(deprecated)]
    let _ = rustls::crypto::ring::default_provider().install_default();
    let cache_key = match pinned_ca_pem {
        Some(pem) if !pem.is_empty() => hex::encode(Sha256::digest(pem)),
        _ => "default".to_string(),
    };
    let map = CLIENT_POOL.get_or_init(|| Mutex::new(HashMap::new()));
    if let Some(existing) = map
        .lock()
        .unwrap_or_else(|p| p.into_inner())
        .get(&cache_key)
        .cloned()
    {
        return Ok(existing);
    }

    let mut builder = Client::builder()
        .timeout(Duration::from_secs(20))
        .pool_max_idle_per_host(8);

    if let Some(pem) = pinned_ca_pem {
        if !pem.is_empty() {
            let cert = Certificate::from_pem(pem)
                .map_err(|e| format!("Invalid pinned Root CA PEM: {e}"))?;
            builder = builder
                .tls_built_in_root_certs(false)
                .add_root_certificate(cert);
        }
    }

    let client = builder
        .build()
        .map_err(|e| format!("Failed to build HTTP client: {e}"))?;
    map.lock()
        .unwrap_or_else(|p| p.into_inner())
        .insert(cache_key, client.clone());
    Ok(client)
}

pub async fn execute_lan_http_request(
    method: &str,
    url: &str,
    bearer_token: Option<&str>,
    body_json: Option<&str>,
    pinned_ca_pem: Option<&[u8]>,
) -> Result<LanHttpResponse, String> {
    let client = pooled_http_client(pinned_ca_pem)?;

    let http_method = Method::from_bytes(method.trim().to_ascii_uppercase().as_bytes())
        .map_err(|e| format!("Invalid HTTP method '{method}': {e}"))?;

    let mut req = client.request(http_method, url);
    if let Some(token) = bearer_token {
        if !token.is_empty() {
            req = req.bearer_auth(token);
        }
    }
    if let Some(json) = body_json {
        if !json.is_empty() {
            req = req
                .header("content-type", "application/json")
                .body(json.to_string());
        }
    }

    let resp = req
        .send()
        .await
        .map_err(|e| format!("LAN HTTP request failed: {e}"))?;
    let status_code = resp.status().as_u16();
    let body = resp
        .text()
        .await
        .map_err(|e| format!("Failed reading HTTP response body: {e}"))?;

    Ok(LanHttpResponse { status_code, body })
}

/// Uploads a local file directly as a raw binary body (no Base64 bloat in RAM).
pub async fn execute_lan_http_upload_file(
    method: &str,
    url: &str,
    file_path: &str,
    content_type: &str,
    bearer_token: Option<&str>,
    pinned_ca_pem: Option<&[u8]>,
) -> Result<LanHttpResponse, String> {
    let client = pooled_http_client(pinned_ca_pem)?;
    let http_method = Method::from_bytes(method.trim().to_ascii_uppercase().as_bytes())
        .map_err(|e| format!("Invalid HTTP method '{method}': {e}"))?;
    let bytes = tokio::fs::read(file_path)
        .await
        .map_err(|e| format!("Failed reading file '{file_path}': {e}"))?;

    let mut req = client
        .request(http_method, url)
        .header("content-type", content_type)
        .body(bytes);
    if let Some(token) = bearer_token {
        if !token.is_empty() {
            req = req.bearer_auth(token);
        }
    }

    let resp = req
        .send()
        .await
        .map_err(|e| format!("LAN HTTP upload failed: {e}"))?;
    let status_code = resp.status().as_u16();
    let body = resp
        .text()
        .await
        .map_err(|e| format!("Failed reading upload response body: {e}"))?;
    Ok(LanHttpResponse { status_code, body })
}

/// Downloads an HTTP response directly to disk in chunks (safe for large medical files).
pub async fn execute_lan_http_download_file(
    url: &str,
    dest_path: &str,
    bearer_token: Option<&str>,
    pinned_ca_pem: Option<&[u8]>,
) -> Result<u16, String> {
    use tokio::io::AsyncWriteExt;

    let client = pooled_http_client(pinned_ca_pem)?;
    let mut req = client.request(Method::GET, url);
    if let Some(token) = bearer_token {
        if !token.is_empty() {
            req = req.bearer_auth(token);
        }
    }

    let mut resp = req
        .send()
        .await
        .map_err(|e| format!("LAN HTTP download failed: {e}"))?;
    let status = resp.status().as_u16();
    if status >= 400 {
        return Ok(status);
    }

    let mut file = tokio::fs::File::create(dest_path)
        .await
        .map_err(|e| format!("Failed creating output file '{dest_path}': {e}"))?;
    while let Some(chunk) = resp
        .chunk()
        .await
        .map_err(|e| format!("Failed reading download stream chunk: {e}"))?
    {
        file.write_all(&chunk)
            .await
            .map_err(|e| format!("Failed writing download chunk: {e}"))?;
    }
    file.flush()
        .await
        .map_err(|e| format!("Failed flushing download file: {e}"))?;
    Ok(status)
}
