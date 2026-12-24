use futures_util::{SinkExt, StreamExt};
use std::sync::{Arc, OnceLock};
use std::time::Duration;
use tokio::sync::{Mutex, mpsc};
use tokio_tungstenite::connect_async;
use tokio_tungstenite::tungstenite::Message;

#[derive(Default)]
struct WsRuntimeState {
    outbound: Option<mpsc::UnboundedSender<String>>,
    stop_tx: Option<mpsc::UnboundedSender<()>>,
}

static WS_STATE: OnceLock<Arc<Mutex<WsRuntimeState>>> = OnceLock::new();

fn state() -> Arc<Mutex<WsRuntimeState>> {
    WS_STATE
        .get_or_init(|| Arc::new(Mutex::new(WsRuntimeState::default())))
        .clone()
}

pub async fn start_ws_loop<F>(
    ws_url: String,
    bearer_token: String,
    on_event: F,
) -> Result<(), String>
where
    F: Fn(String) -> bool + Send + Sync + 'static,
{
    stop_ws().await;

    let (out_tx, mut out_rx) = mpsc::unbounded_channel::<String>();
    let (stop_tx, mut stop_rx) = mpsc::unbounded_channel::<()>();

    {
        let arc = state();
        let mut guard = arc.lock().await;
        guard.outbound = Some(out_tx);
        guard.stop_tx = Some(stop_tx);
    }

    let separator = if ws_url.contains('?') { '&' } else { '?' };
    let full_url = format!("{ws_url}{separator}token={bearer_token}");

    let mut backoff_ms = 1_000u64;
    let max_backoff_ms = 30_000u64;

    loop {
        match connect_async(&full_url).await {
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
                let err_event = format!(
                    r#"{{"event":"error","payload":{{"code":"ws_connect_failed","message":"{}"}}}}"#,
                    err.to_string().replace('"', "'")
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
}
