use crate::error::AppError;
use crate::state::AppState;
use axum::{
    Json,
    body::Body,
    extract::{Path, State},
    http::{HeaderValue, StatusCode, header},
    response::Response,
};
use futures_util::stream;
use serde_json::Value;
use std::io;
use tokio::io::AsyncReadExt;

const CHUNK_SIZE: usize = 64 * 1024;
const ALLOWED_EXTENSIONS: &[&str] = &[".exe", ".msi", ".zip", ".json", ".txt"];

fn is_valid_release_filename(name: &str) -> bool {
    if name.is_empty() || name.len() > 200 || name.contains("..") {
        return false;
    }
    if !name
        .bytes()
        .all(|b| b.is_ascii_alphanumeric() || matches!(b, b'.' | b'-' | b'_'))
    {
        return false;
    }
    let lower = name.to_ascii_lowercase();
    ALLOWED_EXTENSIONS.iter().any(|ext| lower.ends_with(ext))
}

fn content_type_for_filename(name: &str) -> &'static str {
    let lower = name.to_ascii_lowercase();
    if lower.ends_with(".json") {
        "application/json; charset=utf-8"
    } else if lower.ends_with(".txt") {
        "text/plain; charset=utf-8"
    } else {
        "application/octet-stream"
    }
}

/// Returns `latest.json` from `config.releases_dir`, rewriting artifact URLs
/// to `/api/v1/releases/download/<filename>` whenever the matching file exists
/// locally so IT admins can drop raw GitHub Release assets into `deploy/releases/`.
pub async fn get_latest_release(
    State(state): State<AppState>,
) -> Result<Json<Value>, AppError> {
    let manifest_path = state.config.releases_dir.join("latest.json");
    let raw = tokio::fs::read_to_string(&manifest_path)
        .await
        .map_err(|err| {
            if err.kind() == io::ErrorKind::NotFound {
                AppError::NotFound("Chưa có bản phát hành nào trên máy chủ LAN".to_string())
            } else {
                AppError::Internal(format!("failed to read release manifest: {err}"))
            }
        })?;

    let mut manifest: Value = serde_json::from_str(&raw)
        .map_err(|err| AppError::Internal(format!("invalid latest.json manifest: {err}")))?;

    if let Some(artifacts) = manifest.get_mut("artifacts").and_then(Value::as_object_mut) {
        for key in ["windows_exe", "windows_msi", "windows_zip"] {
            if let Some(entry) = artifacts.get_mut(key).and_then(Value::as_object_mut) {
                let filename = entry
                    .get("filename")
                    .and_then(Value::as_str)
                    .map(str::to_owned);
                if let Some(name) = filename
                    && is_valid_release_filename(&name)
                    && state.config.releases_dir.join(&name).is_file()
                {
                    entry.insert(
                        "url".to_string(),
                        Value::String(format!("/api/v1/releases/download/{name}")),
                    );
                }
            }
        }
    }

    Ok(Json(manifest))
}

/// Streams a validated release artifact from `config.releases_dir` in 64 KiB chunks.
pub async fn download_release_file(
    State(state): State<AppState>,
    Path(filename): Path<String>,
) -> Result<Response, AppError> {
    if !is_valid_release_filename(&filename) {
        return Err(AppError::BadRequest(
            "Tên tệp phát hành không hợp lệ".to_string(),
        ));
    }

    let file_path = state.config.releases_dir.join(&filename);
    let file = tokio::fs::File::open(&file_path).await.map_err(|err| {
        if err.kind() == io::ErrorKind::NotFound {
            AppError::NotFound("Không tìm thấy tệp phát hành trên máy chủ LAN".to_string())
        } else {
            AppError::Internal(format!("failed to open release file: {err}"))
        }
    })?;

    let metadata = file
        .metadata()
        .await
        .map_err(|err| AppError::Internal(format!("failed to stat release file: {err}")))?;
    if !metadata.is_file() {
        return Err(AppError::NotFound(
            "Không tìm thấy tệp phát hành trên máy chủ LAN".to_string(),
        ));
    }

    let file_len = metadata.len();
    let chunk_stream = stream::try_unfold(file, |mut f| async move {
        let mut buf = vec![0u8; CHUNK_SIZE];
        let n = f.read(&mut buf).await?;
        if n == 0 {
            return Ok::<_, io::Error>(None);
        }
        buf.truncate(n);
        Ok(Some((buf, f)))
    });

    let body = Body::from_stream(chunk_stream);
    let content_type = content_type_for_filename(&filename);
    let disposition = format!("attachment; filename=\"{filename}\"");

    Response::builder()
        .status(StatusCode::OK)
        .header(header::CONTENT_TYPE, HeaderValue::from_static(content_type))
        .header(header::CONTENT_LENGTH, file_len.to_string())
        .header(
            header::CONTENT_DISPOSITION,
            HeaderValue::from_str(&disposition)
                .map_err(|err| AppError::Internal(format!("invalid header value: {err}")))?,
        )
        .body(body)
        .map_err(|err| AppError::Internal(format!("failed to build response: {err}")))
}
