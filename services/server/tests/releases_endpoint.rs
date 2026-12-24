use axum::{
    body::Body,
    http::{Request, StatusCode},
};
use hospital_chat_server::{
    build_router,
    config::AppConfig,
    state::{AppState, SecurityContext},
    store::MemoryStore,
};
use http_body_util::BodyExt;
use std::path::PathBuf;
use tower::ServiceExt;
use uuid::Uuid;

struct TempDirGuard(PathBuf);

impl TempDirGuard {
    fn new(prefix: &str) -> Self {
        let dir = std::env::temp_dir().join(format!("{prefix}_{}", Uuid::new_v4()));
        std::fs::create_dir_all(&dir).expect("create temp dir");
        Self(dir)
    }

    fn path(&self) -> &PathBuf {
        &self.0
    }
}

impl Drop for TempDirGuard {
    fn drop(&mut self) {
        let _ = std::fs::remove_dir_all(&self.0);
    }
}

fn app_with_releases_dir(dir: PathBuf) -> axum::Router {
    let config = AppConfig {
        releases_dir: dir,
        ..AppConfig::default()
    };
    let security = SecurityContext::from_config(&config).expect("security context");
    build_router(AppState::new_memory(config, MemoryStore::new(), security))
}

#[tokio::test]
async fn latest_release_returns_404_when_manifest_missing() {
    let temp = TempDirGuard::new("bvdkkh_rel_empty");
    let app = app_with_releases_dir(temp.path().clone());

    let res = app
        .oneshot(
            Request::builder()
                .uri("/api/v1/releases/latest")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();

    assert_eq!(res.status(), StatusCode::NOT_FOUND);
}

#[tokio::test]
async fn latest_release_rewrites_local_artifact_urls_and_streams_download() {
    let temp = TempDirGuard::new("bvdkkh_rel_ok");
    let zip_name = "BVDKKH-Message-v0.2.0-windows-x64-portable.zip";
    let zip_bytes = b"PK\x03\x04fake-zip-payload-for-lan-update".to_vec();
    std::fs::write(temp.path().join(zip_name), &zip_bytes).expect("write zip");

    let manifest = serde_json::json!({
        "version": "0.2.0",
        "build_number": 5,
        "tag": "v0.2.0",
        "artifacts": {
            "windows_zip": {
                "filename": zip_name,
                "url": format!("https://github.com/org/repo/releases/download/v0.2.0/{zip_name}"),
                "sha256": "deadbeef",
                "size_bytes": zip_bytes.len()
            }
        }
    });
    std::fs::write(
        temp.path().join("latest.json"),
        serde_json::to_string_pretty(&manifest).unwrap(),
    )
    .expect("write latest.json");

    let app = app_with_releases_dir(temp.path().clone());

    let latest_res = app
        .clone()
        .oneshot(
            Request::builder()
                .uri("/api/v1/releases/latest")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();

    assert_eq!(latest_res.status(), StatusCode::OK);
    let latest_body = latest_res.into_body().collect().await.unwrap().to_bytes();
    let json: serde_json::Value = serde_json::from_slice(&latest_body).unwrap();
    assert_eq!(json["version"], "0.2.0");
    assert_eq!(
        json["artifacts"]["windows_zip"]["url"],
        format!("/api/v1/releases/download/{zip_name}")
    );

    let dl_res = app
        .oneshot(
            Request::builder()
                .uri(format!("/api/v1/releases/download/{zip_name}"))
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();

    assert_eq!(dl_res.status(), StatusCode::OK);
    assert_eq!(
        dl_res
            .headers()
            .get("content-type")
            .and_then(|v| v.to_str().ok()),
        Some("application/octet-stream")
    );
    let dl_bytes = dl_res.into_body().collect().await.unwrap().to_bytes();
    assert_eq!(dl_bytes.as_ref(), zip_bytes.as_slice());
}

#[tokio::test]
async fn download_release_rejects_traversal_and_disallowed_extensions() {
    let temp = TempDirGuard::new("bvdkkh_rel_sec");
    let app = app_with_releases_dir(temp.path().clone());

    for bad_name in ["..%2Fsecret.txt", "script.ps1", "bad..file.exe"] {
        let res = app
            .clone()
            .oneshot(
                Request::builder()
                    .uri(format!("/api/v1/releases/download/{bad_name}"))
                    .body(Body::empty())
                    .unwrap(),
            )
            .await
            .unwrap();
        assert!(
            res.status() == StatusCode::BAD_REQUEST || res.status() == StatusCode::NOT_FOUND,
            "expected 400 or 404 for {bad_name}, got {}",
            res.status()
        );
    }
}
