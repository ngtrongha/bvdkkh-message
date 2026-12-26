use crate::error::AppError;
use std::time::Duration;
use tokio::io::{AsyncReadExt, AsyncWriteExt};
use tokio::net::TcpStream;

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum ClamScanOutcome {
    Clean,
    Infected(String),
    Skipped,
}

impl ClamScanOutcome {
    pub fn as_db_str(&self) -> &'static str {
        match self {
            Self::Clean => "clean",
            Self::Infected(_) => "infected",
            Self::Skipped => "skipped",
        }
    }
}

/// Async TCP client for offline ClamAV daemon (`clamd`) using `zPING` / `zINSTREAM`.
#[derive(Clone)]
pub struct ClamAvClient {
    addr: String,
    required: bool,
}

impl ClamAvClient {
    pub fn new(addr: impl Into<String>, required: bool) -> Self {
        Self {
            addr: addr.into().trim().to_string(),
            required,
        }
    }

    pub async fn ping(&self) -> Result<(), String> {
        let mut stream =
            tokio::time::timeout(Duration::from_secs(2), TcpStream::connect(&self.addr))
                .await
                .map_err(|_| "ClamAV connect timed out".to_string())?
                .map_err(|e| e.to_string())?;

        stream
            .write_all(b"zPING\0")
            .await
            .map_err(|e| e.to_string())?;
        let mut buf = [0u8; 64];
        let n = tokio::time::timeout(Duration::from_secs(2), stream.read(&mut buf))
            .await
            .map_err(|_| "ClamAV ping read timed out".to_string())?
            .map_err(|e| e.to_string())?;
        let reply = String::from_utf8_lossy(&buf[..n]);
        if reply.contains("PONG") {
            Ok(())
        } else {
            Err(format!("unexpected clamd reply: {}", reply.trim()))
        }
    }

    pub async fn scan_file(&self, path: &std::path::Path) -> Result<ClamScanOutcome, AppError> {
        let mut file = match tokio::fs::File::open(path).await {
            Ok(f) => f,
            Err(e) => {
                return Err(AppError::Internal(format!(
                    "Failed to open temp file for ClamAV scan: {e}"
                )));
            }
        };

        let connect_res =
            tokio::time::timeout(Duration::from_secs(3), TcpStream::connect(&self.addr)).await;
        let mut stream = match connect_res {
            Ok(Ok(s)) => s,
            Ok(Err(e)) => return self.handle_unavailable(format!("connect failed: {e}")),
            Err(_) => return self.handle_unavailable("connect timed out".to_string()),
        };

        if let Err(e) = stream.write_all(b"zINSTREAM\0").await {
            return self.handle_unavailable(format!("write command failed: {e}"));
        }

        let mut chunk_buf = vec![0u8; 64 * 1024];
        loop {
            let n = match file.read(&mut chunk_buf).await {
                Ok(n) => n,
                Err(e) => {
                    return Err(AppError::Internal(format!(
                        "Failed to read temp file for ClamAV scan: {e}"
                    )));
                }
            };
            if n == 0 {
                break;
            }
            let len = (n as u32).to_be_bytes();
            if let Err(e) = stream.write_all(&len).await {
                return self.handle_unavailable(format!("write chunk len failed: {e}"));
            }
            if let Err(e) = stream.write_all(&chunk_buf[..n]).await {
                return self.handle_unavailable(format!("write chunk failed: {e}"));
            }
        }
        if let Err(e) = stream.write_all(&[0u8; 4]).await {
            return self.handle_unavailable(format!("write EOF chunk failed: {e}"));
        }

        self.read_instream_reply(&mut stream, Duration::from_secs(60))
            .await
    }

    async fn read_instream_reply(
        &self,
        stream: &mut TcpStream,
        timeout: Duration,
    ) -> Result<ClamScanOutcome, AppError> {
        let mut buf = Vec::with_capacity(256);
        let mut tmp = [0u8; 256];
        let read_res = tokio::time::timeout(timeout, async {
            loop {
                match stream.read(&mut tmp).await {
                    Ok(0) => break,
                    Ok(n) => {
                        buf.extend_from_slice(&tmp[..n]);
                        if tmp[..n].contains(&0) || tmp[..n].contains(&b'\n') {
                            break;
                        }
                    }
                    Err(e) => return Err(e),
                }
            }
            Ok(())
        })
        .await;

        match read_res {
            Ok(Ok(())) => {}
            Ok(Err(e)) => return self.handle_unavailable(format!("read response failed: {e}")),
            Err(_) => return self.handle_unavailable("scan read timed out".to_string()),
        }

        let reply = String::from_utf8_lossy(&buf)
            .trim_end_matches(['\0', '\r', '\n'])
            .trim()
            .to_string();

        if reply.contains("FOUND") {
            let sig = reply
                .strip_prefix("stream:")
                .unwrap_or(&reply)
                .trim()
                .trim_end_matches("FOUND")
                .trim()
                .to_string();
            return Ok(ClamScanOutcome::Infected(sig));
        }
        if reply.ends_with("OK") {
            return Ok(ClamScanOutcome::Clean);
        }
        self.handle_unavailable(format!("unexpected clamd scan reply: {reply}"))
    }

    pub async fn scan_bytes(&self, bytes: &[u8]) -> Result<ClamScanOutcome, AppError> {
        let connect_res =
            tokio::time::timeout(Duration::from_secs(3), TcpStream::connect(&self.addr)).await;
        let mut stream = match connect_res {
            Ok(Ok(s)) => s,
            Ok(Err(e)) => return self.handle_unavailable(format!("connect failed: {e}")),
            Err(_) => return self.handle_unavailable("connect timed out".to_string()),
        };

        if let Err(e) = stream.write_all(b"zINSTREAM\0").await {
            return self.handle_unavailable(format!("write command failed: {e}"));
        }

        for chunk in bytes.chunks(64 * 1024) {
            let len = (chunk.len() as u32).to_be_bytes();
            if let Err(e) = stream.write_all(&len).await {
                return self.handle_unavailable(format!("write chunk len failed: {e}"));
            }
            if let Err(e) = stream.write_all(chunk).await {
                return self.handle_unavailable(format!("write chunk failed: {e}"));
            }
        }
        if let Err(e) = stream.write_all(&[0u8; 4]).await {
            return self.handle_unavailable(format!("write EOF chunk failed: {e}"));
        }

        self.read_instream_reply(&mut stream, Duration::from_secs(15))
            .await
    }

    fn handle_unavailable(&self, reason: String) -> Result<ClamScanOutcome, AppError> {
        if self.required {
            Err(AppError::ServiceUnavailable(format!(
                "ClamAV antivirus scanner unavailable: {reason}"
            )))
        } else {
            tracing::warn!(addr = %self.addr, %reason, "ClamAV offline; skipping scan (CLAMAV_REQUIRED=false)");
            Ok(ClamScanOutcome::Skipped)
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use tokio::net::TcpListener;

    async fn spawn_mock_clamd() -> String {
        let listener = TcpListener::bind("127.0.0.1:0").await.unwrap();
        let addr = listener.local_addr().unwrap().to_string();
        tokio::spawn(async move {
            loop {
                let Ok((mut sock, _)) = listener.accept().await else {
                    break;
                };
                tokio::spawn(async move {
                    let mut cmd = Vec::new();
                    let mut b = [0u8; 1];
                    while sock.read(&mut b).await.unwrap_or(0) == 1 {
                        if b[0] == 0 {
                            break;
                        }
                        cmd.push(b[0]);
                    }
                    if cmd == b"zPING" {
                        let _ = sock.write_all(b"PONG\0").await;
                    } else if cmd == b"zINSTREAM" {
                        let mut data = Vec::new();
                        loop {
                            let mut len_buf = [0u8; 4];
                            if sock.read_exact(&mut len_buf).await.is_err() {
                                break;
                            }
                            let len = u32::from_be_bytes(len_buf) as usize;
                            if len == 0 {
                                break;
                            }
                            let mut chunk = vec![0u8; len];
                            if sock.read_exact(&mut chunk).await.is_err() {
                                break;
                            }
                            data.extend_from_slice(&chunk);
                        }
                        if data.windows(5).any(|w| w == b"EICAR") {
                            let _ = sock
                                .write_all(b"stream: Eicar-Test-Signature FOUND\0")
                                .await;
                        } else {
                            let _ = sock.write_all(b"stream: OK\0").await;
                        }
                    }
                });
            }
        });
        addr
    }

    #[tokio::test]
    async fn clamav_ping_clean_and_infected() {
        let addr = spawn_mock_clamd().await;
        let client = ClamAvClient::new(&addr, true);

        assert!(client.ping().await.is_ok());
        assert_eq!(
            client.scan_bytes(b"safe medical image").await.unwrap(),
            ClamScanOutcome::Clean
        );
        assert!(matches!(
            client.scan_bytes(b"xx EICAR xx").await.unwrap(),
            ClamScanOutcome::Infected(sig) if sig.contains("Eicar")
        ));

        let clean_path = std::env::temp_dir().join(format!("clam_clean_{}.bin", uuid::Uuid::now_v7()));
        let bad_path = std::env::temp_dir().join(format!("clam_bad_{}.bin", uuid::Uuid::now_v7()));
        tokio::fs::write(&clean_path, b"safe dicom slice").await.unwrap();
        tokio::fs::write(&bad_path, b"prefix EICAR suffix").await.unwrap();

        assert_eq!(client.scan_file(&clean_path).await.unwrap(), ClamScanOutcome::Clean);
        assert!(matches!(
            client.scan_file(&bad_path).await.unwrap(),
            ClamScanOutcome::Infected(sig) if sig.contains("Eicar")
        ));

        let _ = std::fs::remove_file(&clean_path);
        let _ = std::fs::remove_file(&bad_path);
    }
}
