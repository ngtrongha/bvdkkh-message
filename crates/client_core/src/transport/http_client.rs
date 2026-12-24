use reqwest::{Certificate, Client, Method};
use serde::{Deserialize, Serialize};
use std::time::Duration;

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct LanHttpResponse {
    pub status_code: u16,
    pub body: String,
}

pub async fn execute_lan_http_request(
    method: &str,
    url: &str,
    bearer_token: Option<&str>,
    body_json: Option<&str>,
    pinned_ca_pem: Option<&[u8]>,
) -> Result<LanHttpResponse, String> {
    let mut builder = Client::builder().timeout(Duration::from_secs(20));

    if let Some(pem) = pinned_ca_pem {
        if !pem.is_empty() {
            let cert = Certificate::from_pem(pem)
                .map_err(|e| format!("Invalid pinned Root CA PEM: {e}"))?;
            builder = builder.add_root_certificate(cert);
        }
    }

    let client = builder
        .build()
        .map_err(|e| format!("Failed to build HTTP client: {e}"))?;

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
