use std::{env, path::PathBuf};

#[derive(Debug, Clone)]
pub struct AppConfig {
    pub bind_addr: String,
    pub database_url: Option<String>,
    pub valkey_url: Option<String>,
    pub minio_endpoint: Option<String>,
    pub minio_access_key: Option<String>,
    pub minio_secret_key: Option<String>,
    pub minio_bucket: String,
    pub minio_region: String,
    pub clamav_addr: Option<String>,
    pub clamav_required: bool,
    pub livekit_url: Option<String>,
    pub livekit_api_key: Option<String>,
    pub livekit_api_secret: Option<String>,
    pub turn_url: Option<String>,
    pub turn_shared_secret: Option<String>,
    pub envelope_master_key_hex: Option<String>,
    pub envelope_key_version: u16,
    pub envelope_previous_keys: Option<String>,
    pub jwt_ed25519_private_key_b64: Option<String>,
    pub bootstrap_admin_password: Option<String>,
    pub access_token_ttl_seconds: i64,
    pub max_body_bytes: usize,
    pub releases_dir: PathBuf,
    pub log_dir: Option<PathBuf>,
    pub log_format: String,
    pub log_retention_days: u32,
    pub log_max_file_mb: u64,
    pub db_max_connections: u32,
    pub gc_interval_seconds: u64,
    pub is_production: bool,
}

impl Default for AppConfig {
    fn default() -> Self {
        Self {
            bind_addr: "127.0.0.1:0".to_string(),
            database_url: None,
            valkey_url: None,
            minio_endpoint: None,
            minio_access_key: None,
            minio_secret_key: None,
            minio_bucket: "hospital-media".to_string(),
            minio_region: "us-east-1".to_string(),
            clamav_addr: None,
            clamav_required: false,
            livekit_url: None,
            livekit_api_key: None,
            livekit_api_secret: None,
            turn_url: None,
            turn_shared_secret: None,
            envelope_master_key_hex: None,
            envelope_key_version: 1,
            envelope_previous_keys: None,
            jwt_ed25519_private_key_b64: None,
            bootstrap_admin_password: None,
            access_token_ttl_seconds: 900,
            max_body_bytes: 35 * 1024 * 1024,
            releases_dir: PathBuf::from("./releases"),
            log_dir: None,
            log_format: "json".to_string(),
            log_retention_days: 30,
            log_max_file_mb: 50,
            db_max_connections: 50,
            gc_interval_seconds: 3600,
            is_production: false,
        }
    }
}

fn non_empty_env(name: &str) -> Option<String> {
    env::var(name).ok().filter(|v| !v.trim().is_empty())
}

impl AppConfig {
    pub fn from_env() -> Self {
        let env_mode = env::var("APP_ENV").unwrap_or_else(|_| "development".to_string());
        Self {
            bind_addr: env::var("BIND_ADDR").unwrap_or_else(|_| "0.0.0.0:8080".to_string()),
            database_url: non_empty_env("DATABASE_URL"),
            valkey_url: non_empty_env("VALKEY_URL").or_else(|| non_empty_env("REDIS_URL")),
            minio_endpoint: non_empty_env("MINIO_ENDPOINT"),
            minio_access_key: non_empty_env("MINIO_ACCESS_KEY")
                .or_else(|| non_empty_env("MINIO_ROOT_USER")),
            minio_secret_key: non_empty_env("MINIO_SECRET_KEY")
                .or_else(|| non_empty_env("MINIO_ROOT_PASSWORD")),
            minio_bucket: non_empty_env("MINIO_BUCKET")
                .unwrap_or_else(|| "hospital-media".to_string()),
            minio_region: non_empty_env("MINIO_REGION")
                .unwrap_or_else(|| "us-east-1".to_string()),
            clamav_addr: non_empty_env("CLAMAV_ADDR"),
            clamav_required: env::var("CLAMAV_REQUIRED")
                .ok()
                .map(|v| matches!(v.trim().to_ascii_lowercase().as_str(), "1" | "true" | "yes"))
                .unwrap_or(false),
            livekit_url: non_empty_env("LIVEKIT_URL"),
            livekit_api_key: non_empty_env("LIVEKIT_API_KEY"),
            livekit_api_secret: non_empty_env("LIVEKIT_API_SECRET"),
            turn_url: non_empty_env("TURN_URL"),
            turn_shared_secret: non_empty_env("TURN_SHARED_SECRET"),
            envelope_master_key_hex: non_empty_env("ENVELOPE_MASTER_KEY_HEX"),
            envelope_key_version: env::var("ENVELOPE_KEY_VERSION")
                .ok()
                .and_then(|v| v.trim().parse().ok())
                .filter(|v: &u16| *v > 0)
                .unwrap_or(1),
            envelope_previous_keys: non_empty_env("ENVELOPE_PREVIOUS_KEYS"),
            jwt_ed25519_private_key_b64: non_empty_env("JWT_ED25519_PRIVATE_KEY_B64"),
            bootstrap_admin_password: non_empty_env("BOOTSTRAP_ADMIN_PASSWORD"),
            access_token_ttl_seconds: env::var("ACCESS_TOKEN_TTL_SECONDS")
                .ok()
                .and_then(|v| v.parse().ok())
                .unwrap_or(900),
            max_body_bytes: env::var("MAX_BODY_BYTES")
                .ok()
                .and_then(|v| v.parse().ok())
                .unwrap_or(35 * 1024 * 1024),
            releases_dir: non_empty_env("RELEASES_DIR")
                .map(PathBuf::from)
                .unwrap_or_else(|| PathBuf::from("./releases")),
            log_dir: non_empty_env("LOG_DIR").map(PathBuf::from),
            log_format: non_empty_env("LOG_FORMAT")
                .unwrap_or_else(|| "json".to_string()),
            log_retention_days: env::var("LOG_RETENTION_DAYS")
                .ok()
                .and_then(|v| v.parse().ok())
                .filter(|v: &u32| *v > 0)
                .unwrap_or(30),
            log_max_file_mb: env::var("LOG_MAX_FILE_MB")
                .ok()
                .and_then(|v| v.parse().ok())
                .filter(|v: &u64| *v > 0)
                .unwrap_or(50),
            db_max_connections: env::var("DB_MAX_CONNECTIONS")
                .ok()
                .and_then(|v| v.trim().parse().ok())
                .map(|v: u32| v.clamp(5, 200))
                .unwrap_or(50),
            gc_interval_seconds: env::var("GC_INTERVAL_SECONDS")
                .ok()
                .and_then(|v| v.trim().parse().ok())
                .map(|v: u64| v.max(60))
                .unwrap_or(3600),
            is_production: env_mode.eq_ignore_ascii_case("production"),
        }
    }
}
