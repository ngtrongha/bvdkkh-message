use axum::{
    body::Body,
    http::{Request, StatusCode},
};
use hospital_chat_server::{
    build_router,
    config::AppConfig,
    security::{
        EnvelopeEncryptor, TokenService, hash_password, validate_uploaded_file, verify_password,
    },
    state::{AppState, SecurityContext},
    store::MemoryStore,
};
use http_body_util::BodyExt;
use shared_protocol::auth::UserRole;
use tower::ServiceExt;
use uuid::Uuid;

fn test_app() -> axum::Router {
    let config = AppConfig {
        max_body_bytes: 1024 * 1024,
        ..AppConfig::default()
    };
    let security = SecurityContext::from_config(&config).expect("security context");
    build_router(AppState::new_memory(config, MemoryStore::new(), security))
}

#[tokio::test]
async fn health_endpoint_reports_air_gapped_level_1() {
    let app = test_app();
    let response = app
        .oneshot(
            Request::builder()
                .uri("/api/v1/health")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();

    assert_eq!(response.status(), StatusCode::OK);
    let body = response.into_body().collect().await.unwrap().to_bytes();
    let json: serde_json::Value = serde_json::from_slice(&body).unwrap();
    assert_eq!(json["status"], "ok");
    assert_eq!(json["air_gapped"], true);
    assert_eq!(json["security_level"], "level_1_envelope_plus_e2ee_opt_in");
}

#[tokio::test]
async fn admin_endpoint_rejects_missing_bearer_token() {
    let app = test_app();
    let response = app
        .oneshot(
            Request::builder()
                .method("POST")
                .uri("/api/v1/admin/users")
                .header("content-type", "application/json")
                .body(Body::from("{}"))
                .unwrap(),
        )
        .await
        .unwrap();

    assert_eq!(response.status(), StatusCode::UNAUTHORIZED);
}

#[test]
fn argon2id_password_hash_and_verify() {
    let hash = hash_password("Hospital#2026").expect("hash password");
    assert!(verify_password("Hospital#2026", &hash).expect("verify correct"));
    assert!(!verify_password("WrongPassword", &hash).expect("verify wrong"));
    assert!(hash_password("short").is_err());
}

#[test]
fn envelope_encryptor_round_trip_and_tamper_detection() {
    let enc = EnvelopeEncryptor::generate_ephemeral(1);
    let secret = b"Benh an noi tru phong 501";
    let mut payload = enc.encrypt(secret).expect("encrypt");
    assert_eq!(enc.decrypt(&payload).expect("decrypt"), secret);

    payload.ciphertext[0] ^= 0xFF;
    assert!(enc.decrypt(&payload).is_err());
}

#[test]
fn envelope_encryptor_supports_key_rotation() {
    let key_v1 = "11".repeat(32);
    let key_v2 = "22".repeat(32);
    let enc_v1 = EnvelopeEncryptor::from_hex(&key_v1, 1).expect("init v1");
    let old_payload = enc_v1.encrypt(b"old message v1").expect("encrypt v1");
    assert_eq!(old_payload.key_version, 1);

    let enc_v2 =
        EnvelopeEncryptor::from_hex_with_previous(&key_v2, 2, Some(&format!("1:{key_v1}")))
            .expect("init v2 with previous v1");
    let new_payload = enc_v2.encrypt(b"new message v2").expect("encrypt v2");
    assert_eq!(new_payload.key_version, 2);

    assert_eq!(enc_v2.decrypt(&old_payload).expect("decrypt v1"), b"old message v1");
    assert_eq!(enc_v2.decrypt(&new_payload).expect("decrypt v2"), b"new message v2");
    assert!(enc_v1.decrypt(&new_payload).is_err());
}

#[test]
fn ed25519_token_sign_verify_and_tamper_rejection() {
    let tokens = TokenService::generate_ephemeral(900);
    let user_id = Uuid::now_v7();
    let device_id = Uuid::now_v7();
    let token = tokens
        .issue_access_token(user_id, "NV0001", UserRole::Doctor, device_id)
        .expect("issue");

    let claims = tokens.verify_access_token(&token).expect("verify");
    assert_eq!(claims.sub, user_id);
    assert_eq!(claims.emp, "NV0001");
    assert_eq!(claims.role, UserRole::Doctor);
    assert_eq!(claims.dev, device_id);

    let tampered = format!("{token}x");
    assert!(tokens.verify_access_token(&tampered).is_err());

    let expired_service = TokenService::generate_ephemeral(-10);
    let expired_token = expired_service
        .issue_access_token(user_id, "NV0001", UserRole::Doctor, device_id)
        .expect("issue expired");
    assert!(expired_service.verify_access_token(&expired_token).is_err());
}

#[test]
fn file_validator_checks_extension_and_magic_bytes() {
    let png_header = [0x89, b'P', b'N', b'G', 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 0];
    assert_eq!(
        validate_uploaded_file("xquang.png", &png_header).expect("png valid"),
        "image/png"
    );

    assert_eq!(
        validate_uploaded_file("phieu_kham.pdf", b"%PDF-1.7\n").expect("pdf valid"),
        "application/pdf"
    );

    assert!(validate_uploaded_file("virus.exe", b"MZ\x90\x00").is_err());
    assert!(validate_uploaded_file("fake_report.pdf", b"MZ\x90\x00\x03\x00").is_err());
    assert!(validate_uploaded_file("script.ps1", b"Write-Host hi").is_err());
}
