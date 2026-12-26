use crate::config::AppConfig;
use axum::{
    body::Body,
    extract::ConnectInfo,
    http::{HeaderMap, HeaderValue, Request, header::HeaderName},
    middleware::Next,
    response::Response,
};
use chrono::{Duration, NaiveDate, Utc};
use std::{
    fs::{self, File, OpenOptions},
    io::{self, Write},
    net::{IpAddr, SocketAddr},
    path::{Path, PathBuf},
    sync::{Arc, Mutex},
    time::Instant,
};
use tracing::Instrument;
use tracing_subscriber::{EnvFilter, fmt::MakeWriter, layer::SubscriberExt, util::SubscriberInitExt};
use uuid::Uuid;

pub const REQUEST_ID_HEADER: &str = "x-request-id";
const MAX_USER_AGENT_CHARS: usize = 256;
const LOG_FILE_PREFIX: &str = "server-";
const LOG_FILE_SUFFIX: &str = ".jsonl";

#[derive(Debug, Clone)]
pub struct RequestContext {
    pub request_id: String,
    pub client_ip: Option<String>,
    pub user_agent: Option<String>,
}

tokio::task_local! {
    static CURRENT_REQUEST_CTX: RequestContext;
}

pub fn current_request_context() -> Option<RequestContext> {
    CURRENT_REQUEST_CTX.try_with(Clone::clone).ok()
}

pub fn is_valid_request_id(raw: &str) -> bool {
    !raw.is_empty()
        && raw.len() <= 64
        && raw
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || matches!(b, b'-' | b'_' | b'.'))
}

pub fn extract_request_id(headers: &HeaderMap) -> String {
    if let Some(val) = headers.get(REQUEST_ID_HEADER).and_then(|v| v.to_str().ok()) {
        let trimmed = val.trim();
        if is_valid_request_id(trimmed) {
            return trimmed.to_string();
        }
    }
    Uuid::now_v7().to_string()
}

pub fn is_trusted_proxy(ip: IpAddr) -> bool {
    match ip {
        IpAddr::V4(v4) => v4.is_loopback() || v4.is_private() || v4.is_link_local(),
        IpAddr::V6(v6) => v6.is_loopback() || (v6.segments()[0] & 0xfe00) == 0xfc00,
    }
}

pub fn extract_client_ip(headers: &HeaderMap, peer_ip: Option<IpAddr>) -> Option<String> {
    let trust_proxy_headers = peer_ip.is_none_or(is_trusted_proxy);
    if trust_proxy_headers {
        // Prefer X-Real-IP written directly by Caddy from {remote_host}.
        if let Some(real_ip) = headers.get("x-real-ip").and_then(|v| v.to_str().ok()) {
            let candidate = real_ip.trim();
            if let Ok(ip) = candidate.parse::<IpAddr>() {
                return Some(ip.to_string());
            }
        }
        // Fallback to the rightmost valid X-Forwarded-For entry (proxy-appended).
        if let Some(xff) = headers.get("x-forwarded-for").and_then(|v| v.to_str().ok()) {
            for part in xff.split(',').rev() {
                let candidate = part.trim();
                if let Ok(ip) = candidate.parse::<IpAddr>() {
                    return Some(ip.to_string());
                }
            }
        }
    }
    peer_ip.map(|ip| ip.to_string())
}

pub fn extract_user_agent(headers: &HeaderMap) -> Option<String> {
    let raw = headers.get("user-agent")?.to_str().ok()?.trim();
    if raw.is_empty() {
        return None;
    }
    let cleaned: String = raw
        .chars()
        .filter(|c| !c.is_control())
        .take(MAX_USER_AGENT_CHARS)
        .collect();
    if cleaned.is_empty() {
        None
    } else {
        Some(cleaned)
    }
}

pub async fn request_context_middleware(mut req: Request<Body>, next: Next) -> Response {
    let started = Instant::now();
    let method = req.method().to_string();
    let path = req.uri().path().to_string();
    let headers = req.headers();

    let peer_ip = req
        .extensions()
        .get::<ConnectInfo<SocketAddr>>()
        .map(|c| c.0.ip());
    let request_id = extract_request_id(headers);
    let client_ip = extract_client_ip(headers, peer_ip);
    let user_agent = extract_user_agent(headers);

    let ctx = RequestContext {
        request_id: request_id.clone(),
        client_ip: client_ip.clone(),
        user_agent: user_agent.clone(),
    };
    req.extensions_mut().insert(ctx.clone());

    let span = tracing::info_span!(
        "http_request",
        request_id = %ctx.request_id,
        method = %method,
        path = %path,
        client_ip = ?ctx.client_ip,
    );

    let mut response = CURRENT_REQUEST_CTX
        .scope(ctx.clone(), next.run(req))
        .instrument(span)
        .await;

    if let Ok(val) = HeaderValue::from_str(&request_id) {
        response
            .headers_mut()
            .insert(HeaderName::from_static(REQUEST_ID_HEADER), val);
    }

    let status = response.status().as_u16();
    let latency_ms = started.elapsed().as_millis() as u64;

    if status >= 500 {
        tracing::error!(
            request_id = %request_id,
            method = %method,
            path = %path,
            status,
            latency_ms,
            client_ip = ?client_ip,
            user_agent = ?user_agent,
            "http_response"
        );
    } else if matches!(status, 401 | 403 | 429) {
        tracing::warn!(
            request_id = %request_id,
            method = %method,
            path = %path,
            status,
            latency_ms,
            client_ip = ?client_ip,
            user_agent = ?user_agent,
            "http_response"
        );
    } else if status >= 400 {
        tracing::info!(
            request_id = %request_id,
            method = %method,
            path = %path,
            status,
            latency_ms,
            client_ip = ?client_ip,
            user_agent = ?user_agent,
            "http_response"
        );
    } else if path == "/api/v1/health" {
        tracing::debug!(
            request_id = %request_id,
            method = %method,
            path = %path,
            status,
            latency_ms,
            "http_response"
        );
    } else {
        tracing::info!(
            request_id = %request_id,
            method = %method,
            path = %path,
            status,
            latency_ms,
            client_ip = ?client_ip,
            "http_response"
        );
    }

    response
}

struct RotatingFileState {
    dir: PathBuf,
    current_date: NaiveDate,
    part_index: u32,
    current_size: u64,
    max_file_bytes: u64,
    retention_days: u32,
    file: File,
}

impl RotatingFileState {
    fn log_path(dir: &Path, date: NaiveDate, part_index: u32) -> PathBuf {
        let date_str = date.format("%Y-%m-%d");
        if part_index == 0 {
            dir.join(format!("{LOG_FILE_PREFIX}{date_str}{LOG_FILE_SUFFIX}"))
        } else {
            dir.join(format!(
                "{LOG_FILE_PREFIX}{date_str}.{part_index}{LOG_FILE_SUFFIX}"
            ))
        }
    }

    fn open(dir: &Path, max_file_bytes: u64, retention_days: u32) -> io::Result<Self> {
        fs::create_dir_all(dir)?;
        let today = Utc::now().date_naive();
        let mut part_index = 0u32;
        let (path, size) = loop {
            let candidate = Self::log_path(dir, today, part_index);
            match fs::metadata(&candidate) {
                Ok(meta) if meta.len() >= max_file_bytes && max_file_bytes > 0 => {
                    part_index = part_index.saturating_add(1);
                }
                Ok(meta) => break (candidate, meta.len()),
                Err(_) => break (candidate, 0),
            }
        };
        let file = OpenOptions::new().create(true).append(true).open(&path)?;
        let state = Self {
            dir: dir.to_path_buf(),
            current_date: today,
            part_index,
            current_size: size,
            max_file_bytes,
            retention_days,
            file,
        };
        state.prune_old_files(today);
        Ok(state)
    }

    fn prune_old_files(&self, today: NaiveDate) {
        let cutoff = today - Duration::days(i64::from(self.retention_days));
        let Ok(entries) = fs::read_dir(&self.dir) else {
            return;
        };
        for entry in entries.flatten() {
            let name_os = entry.file_name();
            let Some(name) = name_os.to_str() else {
                continue;
            };
            if let Some(date) = parse_log_file_date(name)
                && date < cutoff
            {
                let _ = fs::remove_file(entry.path());
            }
        }
    }

    fn rotate_if_needed(&mut self, incoming_len: u64) -> io::Result<()> {
        let today = Utc::now().date_naive();
        if today != self.current_date {
            self.current_date = today;
            self.part_index = 0;
            let path = Self::log_path(&self.dir, today, self.part_index);
            self.file = OpenOptions::new().create(true).append(true).open(&path)?;
            self.current_size = fs::metadata(&path).map(|m| m.len()).unwrap_or(0);
            self.prune_old_files(today);
            return Ok(());
        }

        if self.max_file_bytes > 0
            && self.current_size > 0
            && self.current_size.saturating_add(incoming_len) > self.max_file_bytes
        {
            self.part_index = self.part_index.saturating_add(1);
            let path = Self::log_path(&self.dir, today, self.part_index);
            self.file = OpenOptions::new().create(true).append(true).open(&path)?;
            self.current_size = fs::metadata(&path).map(|m| m.len()).unwrap_or(0);
        }
        Ok(())
    }

    fn write_bytes(&mut self, buf: &[u8]) -> io::Result<usize> {
        self.rotate_if_needed(buf.len() as u64)?;
        let written = self.file.write(buf)?;
        self.current_size = self.current_size.saturating_add(written as u64);
        Ok(written)
    }
}

fn parse_log_file_date(filename: &str) -> Option<NaiveDate> {
    let rest = filename.strip_prefix(LOG_FILE_PREFIX)?;
    let core = rest.strip_suffix(LOG_FILE_SUFFIX)?;
    let date_part = core.split('.').next()?;
    NaiveDate::parse_from_str(date_part, "%Y-%m-%d").ok()
}

#[derive(Clone)]
pub struct DailyRotatingFileWriter {
    inner: Arc<Mutex<RotatingFileState>>,
}

impl DailyRotatingFileWriter {
    pub fn new(dir: &Path, max_file_bytes: u64, retention_days: u32) -> io::Result<Self> {
        let state = RotatingFileState::open(dir, max_file_bytes, retention_days)?;
        Ok(Self {
            inner: Arc::new(Mutex::new(state)),
        })
    }
}

pub struct RotatingFileGuard {
    inner: Arc<Mutex<RotatingFileState>>,
}

impl Write for RotatingFileGuard {
    fn write(&mut self, buf: &[u8]) -> io::Result<usize> {
        let mut guard = self
            .inner
            .lock()
            .unwrap_or_else(|poisoned| poisoned.into_inner());
        guard.write_bytes(buf)
    }

    fn flush(&mut self) -> io::Result<()> {
        let mut guard = self
            .inner
            .lock()
            .unwrap_or_else(|poisoned| poisoned.into_inner());
        guard.file.flush()
    }
}

impl<'a> MakeWriter<'a> for DailyRotatingFileWriter {
    type Writer = RotatingFileGuard;

    fn make_writer(&'a self) -> Self::Writer {
        RotatingFileGuard {
            inner: self.inner.clone(),
        }
    }
}

pub fn init_logging(config: &AppConfig) {
    let env_filter = EnvFilter::try_from_default_env()
        .unwrap_or_else(|_| "info,tower_http=warn,sqlx=warn".into());
    let pretty = config.log_format.eq_ignore_ascii_case("pretty");
    let file_writer = config.log_dir.as_ref().and_then(|dir| {
        let max_bytes = config.log_max_file_mb.saturating_mul(1024 * 1024);
        match DailyRotatingFileWriter::new(dir, max_bytes, config.log_retention_days) {
            Ok(w) => Some(w),
            Err(err) => {
                eprintln!(
                    "WARN: failed to initialize rotating file log in '{}': {err}; continuing with stdout only",
                    dir.display()
                );
                None
            }
        }
    });

    if pretty {
        let stdout_layer = tracing_subscriber::fmt::layer().with_target(true);
        let file_layer = file_writer.map(|w| {
            tracing_subscriber::fmt::layer()
                .json()
                .with_ansi(false)
                .with_writer(w)
        });
        let _ = tracing_subscriber::registry()
            .with(env_filter)
            .with(stdout_layer)
            .with(file_layer)
            .try_init();
    } else {
        let stdout_layer = tracing_subscriber::fmt::layer().json();
        let file_layer = file_writer.map(|w| {
            tracing_subscriber::fmt::layer()
                .json()
                .with_ansi(false)
                .with_writer(w)
        });
        let _ = tracing_subscriber::registry()
            .with(env_filter)
            .with(stdout_layer)
            .with(file_layer)
            .try_init();
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn request_id_validation_and_extraction() {
        assert!(is_valid_request_id("req-123_abc.def"));
        assert!(!is_valid_request_id(""));
        assert!(!is_valid_request_id("bad id with spaces"));
        assert!(!is_valid_request_id(&"a".repeat(65)));

        let mut headers = HeaderMap::new();
        headers.insert(
            REQUEST_ID_HEADER,
            HeaderValue::from_static("client-req-001"),
        );
        assert_eq!(extract_request_id(&headers), "client-req-001");

        headers.insert(REQUEST_ID_HEADER, HeaderValue::from_static("bad id"));
        let generated = extract_request_id(&headers);
        assert!(Uuid::parse_str(&generated).is_ok());
    }

    #[test]
    fn client_ip_priority_and_user_agent_sanitization() {
        let mut headers = HeaderMap::new();
        headers.insert(
            "x-forwarded-for",
            HeaderValue::from_static("10.0.0.99, 10.0.2.55"),
        );
        headers.insert("x-real-ip", HeaderValue::from_static("10.0.2.99"));
        // Trusted proxy prefers X-Real-IP written by Caddy over spoofable XFF prefix.
        assert_eq!(
            extract_client_ip(&headers, Some("127.0.0.1".parse().unwrap())).as_deref(),
            Some("10.0.2.99")
        );

        let mut xff_only = HeaderMap::new();
        xff_only.insert(
            "x-forwarded-for",
            HeaderValue::from_static("10.0.0.99, 10.0.2.55"),
        );
        assert_eq!(
            extract_client_ip(&xff_only, Some("172.18.0.2".parse().unwrap())).as_deref(),
            Some("10.0.2.55")
        );

        // Untrusted peer ignores forwarded headers entirely.
        assert_eq!(
            extract_client_ip(&headers, Some("203.0.113.7".parse().unwrap())).as_deref(),
            Some("203.0.113.7")
        );

        let mut invalid_xff = HeaderMap::new();
        invalid_xff.insert("x-forwarded-for", HeaderValue::from_static("not-an-ip"));
        assert_eq!(
            extract_client_ip(&invalid_xff, Some("10.0.2.10".parse().unwrap())).as_deref(),
            Some("10.0.2.10")
        );

        let mut ua = HeaderMap::new();
        ua.insert(
            "user-agent",
            HeaderValue::from_str(&format!("BVDKKH/{}", "x".repeat(400))).unwrap(),
        );
        let cleaned = extract_user_agent(&ua).unwrap();
        assert_eq!(cleaned.chars().count(), MAX_USER_AGENT_CHARS);
    }

    #[test]
    fn daily_rotating_file_writer_rotates_and_prunes() {
        let dir = std::env::temp_dir().join(format!("bvdkkh_log_test_{}", Uuid::now_v7()));
        let _ = fs::remove_dir_all(&dir);
        fs::create_dir_all(&dir).unwrap();

        let old_file = dir.join("server-2020-01-01.jsonl");
        fs::write(&old_file, b"old\n").unwrap();

        let writer = DailyRotatingFileWriter::new(&dir, 64, 30).unwrap();
        assert!(!old_file.exists(), "expired log file should be pruned");

        let mut guard = writer.make_writer();
        guard.write_all(&[b'a'; 50]).unwrap();
        guard.write_all(&[b'b'; 50]).unwrap();
        guard.flush().unwrap();

        let files: Vec<String> = fs::read_dir(&dir)
            .unwrap()
            .flatten()
            .filter_map(|e| e.file_name().into_string().ok())
            .collect();
        assert!(files.len() >= 2, "expected size-rotated files, got {files:?}");

        let _ = fs::remove_dir_all(&dir);
    }
}
