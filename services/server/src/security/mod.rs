use crate::error::AppError;
use aes_gcm::{
    Aes256Gcm, Nonce,
    aead::{Aead, KeyInit},
};
use argon2::{
    Argon2,
    password_hash::{PasswordHash, PasswordHasher, PasswordVerifier, SaltString, rand_core::OsRng},
};
use base64::{Engine as _, engine::general_purpose::URL_SAFE_NO_PAD};
use chrono::Utc;
use ed25519_dalek::{Signature, Signer, SigningKey, Verifier, VerifyingKey};
use rand::RngCore;
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};
use shared_protocol::auth::UserRole;
use shared_protocol::crypto::EnvelopePayload;
use std::collections::HashMap;
use std::path::Path;
use uuid::Uuid;

const BLOCKED_EXTENSIONS: &[&str] = &[
    "exe", "bat", "cmd", "ps1", "vbs", "vbe", "msi", "msp", "scr", "dll", "js", "jse", "hta",
    "com", "pif", "reg", "wsf", "sh",
];

pub fn hash_password(password: &str) -> Result<String, AppError> {
    if password.len() < 8 {
        return Err(AppError::BadRequest(
            "Password must be at least 8 characters".to_string(),
        ));
    }
    let salt = SaltString::generate(&mut OsRng);
    Argon2::default()
        .hash_password(password.as_bytes(), &salt)
        .map(|h| h.to_string())
        .map_err(|e| AppError::Internal(format!("argon2 hash failed: {e}")))
}

pub fn verify_password(password: &str, password_hash: &str) -> Result<bool, AppError> {
    let parsed = PasswordHash::new(password_hash)
        .map_err(|e| AppError::Internal(format!("invalid stored password hash: {e}")))?;
    Ok(Argon2::default()
        .verify_password(password.as_bytes(), &parsed)
        .is_ok())
}

pub async fn hash_password_async(password: String) -> Result<String, AppError> {
    tokio::task::spawn_blocking(move || hash_password(&password))
        .await
        .map_err(|e| AppError::Internal(format!("argon2 task join failed: {e}")))?
}

pub async fn verify_password_async(
    password: String,
    password_hash: String,
) -> Result<bool, AppError> {
    tokio::task::spawn_blocking(move || verify_password(&password, &password_hash))
        .await
        .map_err(|e| AppError::Internal(format!("argon2 task join failed: {e}")))?
}

pub fn sha256_hex(input: &[u8]) -> String {
    hex::encode(Sha256::digest(input))
}

pub struct EnvelopeEncryptor {
    ciphers: HashMap<u16, Aes256Gcm>,
    key_version: u16,
}

impl EnvelopeEncryptor {
    fn parse_cipher(hex_key: &str, label: &str) -> Result<Aes256Gcm, AppError> {
        let bytes = hex::decode(hex_key.trim())
            .map_err(|_| AppError::Internal(format!("invalid {label}")))?;
        if bytes.len() != 32 {
            return Err(AppError::Internal(format!(
                "{label} must decode to 32 bytes"
            )));
        }
        Aes256Gcm::new_from_slice(&bytes)
            .map_err(|_| AppError::Internal("failed to init AES-256-GCM".to_string()))
    }

    pub fn from_hex(hex_key: &str, key_version: u16) -> Result<Self, AppError> {
        Self::from_hex_with_previous(hex_key, key_version, None)
    }

    /// Initializes the envelope encryptor with an active key version plus optional
    /// previous keys formatted as `"1:<64-hex>,2:<64-hex>"` for seamless rotation.
    pub fn from_hex_with_previous(
        hex_key: &str,
        key_version: u16,
        previous_keys: Option<&str>,
    ) -> Result<Self, AppError> {
        let mut ciphers = HashMap::new();
        if let Some(prev) = previous_keys {
            for entry in prev.split(',').map(str::trim).filter(|s| !s.is_empty()) {
                let (ver_str, key_str) = entry.split_once(':').ok_or_else(|| {
                    AppError::Internal(
                        "ENVELOPE_PREVIOUS_KEYS entries must use 'version:hex' format".to_string(),
                    )
                })?;
                let ver: u16 = ver_str.trim().parse().map_err(|_| {
                    AppError::Internal("invalid key version in ENVELOPE_PREVIOUS_KEYS".to_string())
                })?;
                let cipher = Self::parse_cipher(key_str, "ENVELOPE_PREVIOUS_KEYS")?;
                ciphers.insert(ver, cipher);
            }
        }
        let active = Self::parse_cipher(hex_key, "ENVELOPE_MASTER_KEY_HEX")?;
        ciphers.insert(key_version, active);
        Ok(Self {
            ciphers,
            key_version,
        })
    }

    pub fn generate_ephemeral(key_version: u16) -> Self {
        let mut key = [0u8; 32];
        rand::thread_rng().fill_bytes(&mut key);
        let cipher = Aes256Gcm::new_from_slice(&key).expect("32-byte key is valid");
        let mut ciphers = HashMap::new();
        ciphers.insert(key_version, cipher);
        Self {
            ciphers,
            key_version,
        }
    }

    pub fn encrypt(&self, plaintext: &[u8]) -> Result<EnvelopePayload, AppError> {
        let cipher = self
            .ciphers
            .get(&self.key_version)
            .ok_or_else(|| AppError::Internal("active envelope key missing".to_string()))?;
        let mut nonce_bytes = [0u8; 12];
        rand::thread_rng().fill_bytes(&mut nonce_bytes);
        let nonce = Nonce::from_slice(&nonce_bytes);
        let ciphertext = cipher
            .encrypt(nonce, plaintext)
            .map_err(|_| AppError::Internal("envelope encryption failed".to_string()))?;
        Ok(EnvelopePayload {
            key_version: self.key_version,
            nonce: nonce_bytes.to_vec(),
            ciphertext,
        })
    }

    pub fn decrypt(&self, payload: &EnvelopePayload) -> Result<Vec<u8>, AppError> {
        if payload.nonce.len() != 12 {
            return Err(AppError::Internal("invalid envelope nonce length".to_string()));
        }
        let cipher = self.ciphers.get(&payload.key_version).ok_or_else(|| {
            AppError::Internal(format!(
                "missing envelope decryption key version {}",
                payload.key_version
            ))
        })?;
        let nonce = Nonce::from_slice(&payload.nonce);
        cipher
            .decrypt(nonce, payload.ciphertext.as_ref())
            .map_err(|_| AppError::Internal("envelope decryption failed".to_string()))
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct AccessTokenClaims {
    pub sub: Uuid,
    pub emp: String,
    pub role: UserRole,
    pub dev: Uuid,
    pub iat: i64,
    pub exp: i64,
}

#[derive(Serialize)]
struct JwtHeader<'a> {
    alg: &'a str,
    typ: &'a str,
}

pub struct TokenService {
    signing_key: SigningKey,
    verifying_key: VerifyingKey,
    ttl_seconds: i64,
}

impl TokenService {
    pub fn from_base64_seed(b64_seed: &str, ttl_seconds: i64) -> Result<Self, AppError> {
        let raw = URL_SAFE_NO_PAD
            .decode(b64_seed.trim())
            .map_err(|_| AppError::Internal("invalid JWT_ED25519_PRIVATE_KEY_B64".to_string()))?;
        let seed: [u8; 32] = raw.try_into().map_err(|_| {
            AppError::Internal("JWT_ED25519_PRIVATE_KEY_B64 must decode to 32 bytes".to_string())
        })?;
        let signing_key = SigningKey::from_bytes(&seed);
        let verifying_key = signing_key.verifying_key();
        Ok(Self {
            signing_key,
            verifying_key,
            ttl_seconds,
        })
    }

    pub fn generate_ephemeral(ttl_seconds: i64) -> Self {
        let mut seed = [0u8; 32];
        rand::thread_rng().fill_bytes(&mut seed);
        let signing_key = SigningKey::from_bytes(&seed);
        let verifying_key = signing_key.verifying_key();
        Self {
            signing_key,
            verifying_key,
            ttl_seconds,
        }
    }

    pub fn ttl_seconds(&self) -> i64 {
        self.ttl_seconds
    }

    pub fn issue_access_token(
        &self,
        user_id: Uuid,
        employee_code: &str,
        role: UserRole,
        device_id: Uuid,
    ) -> Result<String, AppError> {
        let now = Utc::now().timestamp();
        let claims = AccessTokenClaims {
            sub: user_id,
            emp: employee_code.to_string(),
            role,
            dev: device_id,
            iat: now,
            exp: now + self.ttl_seconds,
        };
        let header_json = serde_json::to_vec(&JwtHeader {
            alg: "EdDSA",
            typ: "JWT",
        })
        .map_err(|e| AppError::Internal(e.to_string()))?;
        let payload_json =
            serde_json::to_vec(&claims).map_err(|e| AppError::Internal(e.to_string()))?;

        let signing_input = format!(
            "{}.{}",
            URL_SAFE_NO_PAD.encode(header_json),
            URL_SAFE_NO_PAD.encode(payload_json)
        );
        let signature = self.signing_key.sign(signing_input.as_bytes());
        Ok(format!(
            "{}.{}",
            signing_input,
            URL_SAFE_NO_PAD.encode(signature.to_bytes())
        ))
    }

    pub fn verify_access_token(&self, token: &str) -> Result<AccessTokenClaims, AppError> {
        let parts: Vec<&str> = token.split('.').collect();
        if parts.len() != 3 {
            return Err(AppError::Unauthorized("Malformed access token".to_string()));
        }
        let signing_input = format!("{}.{}", parts[0], parts[1]);
        let sig_bytes = URL_SAFE_NO_PAD
            .decode(parts[2])
            .map_err(|_| AppError::Unauthorized("Invalid token signature encoding".to_string()))?;
        let sig_array: [u8; 64] = sig_bytes
            .try_into()
            .map_err(|_| AppError::Unauthorized("Invalid token signature length".to_string()))?;
        let signature = Signature::from_bytes(&sig_array);

        self.verifying_key
            .verify(signing_input.as_bytes(), &signature)
            .map_err(|_| AppError::Unauthorized("Invalid token signature".to_string()))?;

        let payload_bytes = URL_SAFE_NO_PAD
            .decode(parts[1])
            .map_err(|_| AppError::Unauthorized("Invalid token payload encoding".to_string()))?;
        let claims: AccessTokenClaims = serde_json::from_slice(&payload_bytes)
            .map_err(|_| AppError::Unauthorized("Invalid token claims".to_string()))?;

        if claims.exp <= Utc::now().timestamp() {
            return Err(AppError::Unauthorized("Access token expired".to_string()));
        }
        Ok(claims)
    }
}

/// Returns true when the filename carries an executable/script extension blocked by policy.
pub fn is_blocked_extension(filename: &str) -> bool {
    Path::new(filename)
        .extension()
        .and_then(|e| e.to_str())
        .map(|e| BLOCKED_EXTENSIONS.contains(&e.to_ascii_lowercase().as_str()))
        .unwrap_or(false)
}

/// Blocks executable extensions and verifies real magic bytes for supported hospital files.
pub fn validate_uploaded_file(
    filename: &str,
    header_bytes: &[u8],
) -> Result<&'static str, AppError> {
    let ext = Path::new(filename)
        .extension()
        .and_then(|e| e.to_str())
        .map(|e| e.to_ascii_lowercase())
        .ok_or_else(|| AppError::BadRequest("File must have a valid extension".to_string()))?;

    if BLOCKED_EXTENSIONS.contains(&ext.as_str()) {
        return Err(AppError::BadRequest(format!(
            "File type '.{ext}' is blocked by hospital security policy"
        )));
    }

    // Reject Windows PE / Linux ELF / Mach-O executables disguised with another extension
    if header_bytes.starts_with(b"MZ") || header_bytes.starts_with(b"\x7FELF") {
        return Err(AppError::BadRequest(
            "Executable binary content is not allowed".to_string(),
        ));
    }

    let mime = match ext.as_str() {
        "png" if header_bytes.starts_with(&[0x89, b'P', b'N', b'G', 0x0D, 0x0A, 0x1A, 0x0A]) => {
            "image/png"
        }
        "jpg" | "jpeg" if header_bytes.starts_with(&[0xFF, 0xD8, 0xFF]) => "image/jpeg",
        "webp" if header_bytes.len() >= 12 && &header_bytes[0..4] == b"RIFF" && &header_bytes[8..12] == b"WEBP" => {
            "image/webp"
        }
        "gif" if header_bytes.starts_with(b"GIF87a") || header_bytes.starts_with(b"GIF89a") => {
            "image/gif"
        }
        "pdf" if header_bytes.starts_with(b"%PDF-") => "application/pdf",
        "docx" | "xlsx" | "pptx" | "zip" if header_bytes.starts_with(&[0x50, 0x4B, 0x03, 0x04]) => {
            match ext.as_str() {
                "docx" => "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
                "xlsx" => "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
                "pptx" => "application/vnd.openxmlformats-officedocument.presentationml.presentation",
                _ => "application/zip",
            }
        }
        "doc" | "xls" | "ppt"
            if header_bytes.starts_with(&[0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1]) =>
        {
            match ext.as_str() {
                "doc" => "application/msword",
                "xls" => "application/vnd.ms-excel",
                _ => "application/vnd.ms-powerpoint",
            }
        }
        "rar"
            if header_bytes.len() >= 7
                && header_bytes.starts_with(b"Rar!\x1A\x07")
                && matches!(header_bytes[6], 0x00 | 0x01) =>
        {
            "application/vnd.rar"
        }
        "7z" if header_bytes.starts_with(&[0x37, 0x7A, 0xBC, 0xAF, 0x27, 0x1C]) => {
            "application/x-7z-compressed"
        }
        "mp4" if header_bytes.len() >= 8 && &header_bytes[4..8] == b"ftyp" => "video/mp4",
        "mp3"
            if header_bytes.starts_with(b"ID3")
                || (header_bytes.len() >= 2
                    && header_bytes[0] == 0xFF
                    && (header_bytes[1] & 0xE0) == 0xE0) =>
        {
            "audio/mpeg"
        }
        "m4a" | "aac"
            if (header_bytes.len() >= 8 && &header_bytes[4..8] == b"ftyp")
                || (header_bytes.len() >= 2
                    && header_bytes[0] == 0xFF
                    && (header_bytes[1] & 0xF0) == 0xF0) =>
        {
            "audio/mp4"
        }
        "ogg" if header_bytes.starts_with(b"OggS") => "audio/ogg",
        "wav" if header_bytes.len() >= 12 && &header_bytes[0..4] == b"RIFF" && &header_bytes[8..12] == b"WAVE" => {
            "audio/wav"
        }
        "txt" if !header_bytes.contains(&0) && std::str::from_utf8(header_bytes).is_ok() => {
            "text/plain"
        }
        "csv" if !header_bytes.contains(&0) && std::str::from_utf8(header_bytes).is_ok() => {
            "text/csv"
        }
        "dcm" if header_bytes.len() >= 132 && &header_bytes[128..132] == b"DICM" => {
            "application/dicom"
        }
        _ => {
            return Err(AppError::BadRequest(
                "Unsupported file type or content does not match extension".to_string(),
            ));
        }
    };

    Ok(mime)
}

pub fn extract_bearer_claims(
    headers: &axum::http::HeaderMap,
    tokens: &TokenService,
) -> Result<AccessTokenClaims, AppError> {
    let auth_header = headers
        .get(axum::http::header::AUTHORIZATION)
        .and_then(|v| v.to_str().ok())
        .ok_or_else(|| AppError::Unauthorized("Missing Authorization header".to_string()))?;

    let token = auth_header
        .strip_prefix("Bearer ")
        .ok_or_else(|| AppError::Unauthorized("Expected Bearer token".to_string()))?;

    tokens.verify_access_token(token)
}

/// Axum extractor that verifies the Bearer Ed25519 token in request parts
/// BEFORE any `Json<T>` body extractor parses or buffers untrusted input.
pub struct RequireAuth(pub AccessTokenClaims);

impl axum::extract::FromRequestParts<crate::state::AppState> for RequireAuth {
    type Rejection = AppError;

    async fn from_request_parts(
        parts: &mut axum::http::request::Parts,
        state: &crate::state::AppState,
    ) -> Result<Self, Self::Rejection> {
        let claims = extract_bearer_claims(&parts.headers, &state.security.tokens)?;
        if state
            .infra
            .is_token_revoked(claims.sub, claims.dev, claims.iat)
            .await
        {
            return Err(AppError::Unauthorized("Session revoked".to_string()));
        }
        Ok(Self(claims))
    }
}

/// Axum extractor enforcing `UserRole::Admin` before body extraction.
pub struct RequireAdmin(pub AccessTokenClaims);

impl axum::extract::FromRequestParts<crate::state::AppState> for RequireAdmin {
    type Rejection = AppError;

    async fn from_request_parts(
        parts: &mut axum::http::request::Parts,
        state: &crate::state::AppState,
    ) -> Result<Self, Self::Rejection> {
        let claims = extract_bearer_claims(&parts.headers, &state.security.tokens)?;
        if state
            .infra
            .is_token_revoked(claims.sub, claims.dev, claims.iat)
            .await
        {
            return Err(AppError::Unauthorized("Session revoked".to_string()));
        }
        if !claims.role.is_admin() {
            return Err(AppError::Forbidden("Admin role required".to_string()));
        }
        Ok(Self(claims))
    }
}
