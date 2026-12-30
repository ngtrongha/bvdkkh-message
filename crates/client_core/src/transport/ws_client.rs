use futures_util::{SinkExt, StreamExt};
use rustls::pki_types::CertificateDer;
use rustls::pki_types::pem::PemObject;
use std::sync::{Arc, OnceLock};
use std::time::Duration;
use tokio::sync::{Mutex, RwLock, mpsc};
use tokio_tungstenite::{Connector, connect_async_tls_with_config};
use tokio_tungstenite::tungstenite::Message;
use tokio_tungstenite::tungstenite::client::IntoClientRequest;
use tokio_tungstenite::tungstenite::http::HeaderValue;

#[derive(Default)]
struct WsRuntimeState {
    outbound: Option<mpsc::UnboundedSender<String>>,
    stop_tx: Option<mpsc::UnboundedSender<()>>,
    bearer_token: Option<Arc<RwLock<String>>>,
}

static WS_STATE: OnceLock<Arc<Mutex<WsRuntimeState>>> = OnceLock::new();

fn state() -> Arc<Mutex<WsRuntimeState>> {
    WS_STATE
        .get_or_init(|| Arc::new(Mutex::new(WsRuntimeState::default())))
        .clone()
}

fn build_pinned_ws_connector(pinned_ca_pem: Option<&[u8]>) -> Result<Option<Connector>, String> {
    let Some(pem) = pinned_ca_pem else {
        return Ok(None);
    };
    if pem.is_empty() {
        return Ok(None);
    }
    let mut root_store = rustls::RootCertStore::empty();
    let mut parsed_count = 0usize;
    for cert_res in CertificateDer::pem_slice_iter(pem) {
        let cert = cert_res.map_err(|e| format!("Invalid pinned Root CA PEM: {e}"))?;
        root_store
            .add(cert)
            .map_err(|e| format!("Failed adding pinned Root CA certificate: {e}"))?;
        parsed_count += 1;
    }
    if parsed_count == 0 {
        return Err("Pinned Root CA PEM contains no valid certificates".to_string());
    }
    #[allow(deprecated)]
    let provider = rustls::crypto::ring::default_provider();
    let tls_cfg = rustls::ClientConfig::builder_with_provider(Arc::new(provider))
        .with_safe_default_protocol_versions()
        .map_err(|e| format!("Failed configuring TLS protocol versions: {e}"))?
        .with_root_certificates(root_store)
        .with_no_client_auth();
    Ok(Some(Connector::Rustls(Arc::new(tls_cfg))))
}

pub async fn start_ws_loop<F>(
    ws_url: String,
    bearer_token: String,
    pinned_ca_pem: Option<Vec<u8>>,
    on_event: F,
) -> Result<(), String>
where
    F: Fn(String) -> bool + Send + Sync + 'static,
{
    stop_ws().await;
    #[allow(deprecated)]
    let _ = rustls::crypto::ring::default_provider().install_default();
    let connector = build_pinned_ws_connector(pinned_ca_pem.as_deref())?;

    let (out_tx, mut out_rx) = mpsc::unbounded_channel::<String>();
    let (stop_tx, mut stop_rx) = mpsc::unbounded_channel::<()>();
    let token_slot = Arc::new(RwLock::new(bearer_token));

    {
        let arc = state();
        let mut guard = arc.lock().await;
        guard.outbound = Some(out_tx);
        guard.stop_tx = Some(stop_tx);
        guard.bearer_token = Some(token_slot.clone());
    }

    let mut backoff_ms = 1_000u64;
    let max_backoff_ms = 30_000u64;

    loop {
        let current_token = token_slot.read().await.clone();
        let mut request = ws_url
            .clone()
            .into_client_request()
            .map_err(|e| format!("Invalid WebSocket URL '{ws_url}': {e}"))?;
        if !current_token.is_empty() {
            let header_val = HeaderValue::from_str(&format!("Bearer {current_token}"))
                .map_err(|e| format!("Invalid Bearer token header: {e}"))?;
            request.headers_mut().insert("authorization", header_val);
        }

        match connect_async_tls_with_config(request, None, false, connector.clone()).await {
            Ok((ws_stream, _)) => {
                backoff_ms = 1_000;
                let (mut ws_tx, mut ws_rx) = ws_stream.split();
                let mut heartbeat = tokio::time::interval(Duration::from_secs(20));

                loop {
                    tokio::select! {
                        _ = stop_rx.recv() => {
                            let _ = ws_tx.close().await;
                            return Ok(());
                        }
                        _ = heartbeat.tick() => {
                            let hb = r#"{"event":"heartbeat"}"#.to_string();
                            if ws_tx.send(Message::Text(hb.into())).await.is_err() {
                                break;
                            }
                        }
                        outbound = out_rx.recv() => {
                            match outbound {
                                Some(payload) => {
                                    if ws_tx.send(Message::Text(payload.into())).await.is_err() {
                                        break;
                                    }
                                }
                                None => {
                                    let _ = ws_tx.close().await;
                                    return Ok(());
                                }
                            }
                        }
                        incoming = ws_rx.next() => {
                            match incoming {
                                Some(Ok(Message::Text(text))) => {
                                    if !on_event(text.to_string()) {
                                        let _ = ws_tx.close().await;
                                        return Ok(());
                                    }
                                }
                                Some(Ok(Message::Close(_))) | None | Some(Err(_)) => break,
                                _ => {}
                            }
                        }
                    }
                }
            }
            Err(err) => {
                let err_str = err.to_string();
                let code = if err_str.contains("401") || err_str.contains("Unauthorized") {
                    "ws_unauthorized"
                } else {
                    "ws_connect_failed"
                };
                let err_event = format!(
                    r#"{{"event":"error","payload":{{"code":"{code}","message":"{}"}}}}"#,
                    err_str.replace('"', "'")
                );
                if !on_event(err_event) {
                    return Ok(());
                }
            }
        }

        tokio::select! {
            _ = stop_rx.recv() => return Ok(()),
            _ = tokio::time::sleep(Duration::from_millis(backoff_ms)) => {
                backoff_ms = (backoff_ms * 2).min(max_backoff_ms);
            }
        }
    }
}

pub async fn update_ws_token(bearer_token: String) {
    let slot = {
        let arc = state();
        let guard = arc.lock().await;
        guard.bearer_token.clone()
    };
    if let Some(slot) = slot {
        *slot.write().await = bearer_token;
    }
}

pub async fn send_ws_text(payload: String) -> Result<(), String> {
    let arc = state();
    let guard = arc.lock().await;
    let tx = guard
        .outbound
        .as_ref()
        .ok_or_else(|| "WebSocket is not connected".to_string())?;
    tx.send(payload)
        .map_err(|_| "WebSocket outbound channel closed".to_string())
}

pub async fn stop_ws() {
    let arc = state();
    let mut guard = arc.lock().await;
    if let Some(stop) = guard.stop_tx.take() {
        let _ = stop.send(());
    }
    guard.outbound.take();
    guard.bearer_token.take();
}
