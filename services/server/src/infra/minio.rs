use crate::error::AppError;
use chrono::Utc;
use hmac::{Hmac, Mac};
use reqwest::{
    Client, Method, StatusCode,
    header::{CONTENT_TYPE, HeaderMap, HeaderValue},
};
use sha2::{Digest, Sha256};
use std::time::Duration;
use url::Url;

type HmacSha256 = Hmac<Sha256>;

fn hmac_sha256(key: &[u8], data: &[u8]) -> Vec<u8> {
    let mut mac = HmacSha256::new_from_slice(key).expect("HMAC key accepts any length");
    mac.update(data);
    mac.finalize().into_bytes().to_vec()
}

fn sha256_hex_bytes(data: &[u8]) -> String {
    hex::encode(Sha256::digest(data))
}

fn aws_uri_encode(input: &str) -> String {
    let mut out = String::with_capacity(input.len());
    for b in input.bytes() {
        match b {
            b'A'..=b'Z' | b'a'..=b'z' | b'0'..=b'9' | b'-' | b'_' | b'.' | b'~' => {
                out.push(b as char);
            }
            _ => {
                out.push('%');
                out.push_str(&format!("{b:02X}"));
            }
        }
    }
    out
}

fn canonical_path_for_object(bucket: &str, key: Option<&str>) -> String {
    match key {
        None | Some("") => format!("/{}", aws_uri_encode(bucket)),
        Some(k) => {
            let encoded_segments: Vec<String> = k
                .trim_start_matches('/')
                .split('/')
                .map(aws_uri_encode)
                .collect();
            format!("/{}/{}", aws_uri_encode(bucket), encoded_segments.join("/"))
        }
    }
}

/// Minimal path-style AWS Signature V4 client tailored for internal MinIO storage.
#[derive(Clone)]
pub struct MinioClient {
    endpoint: String,
    host_header: String,
    access_key: String,
    secret_key: String,
    bucket: String,
    region: String,
    http: Client,
    stream_http: Client,
    health_http: Client,
}

impl MinioClient {
    pub fn new(
        endpoint: &str,
        access_key: &str,
        secret_key: &str,
        bucket: &str,
        region: &str,
    ) -> Result<Self, AppError> {
        let trimmed = endpoint.trim().trim_end_matches('/').to_string();
        let parsed = Url::parse(&trimmed)
            .map_err(|e| AppError::Internal(format!("Invalid MINIO_ENDPOINT '{trimmed}': {e}")))?;
        let host = parsed
            .host_str()
            .ok_or_else(|| AppError::Internal("MINIO_ENDPOINT missing host".to_string()))?;
        let host_header = match parsed.port() {
            Some(port) => format!("{host}:{port}"),
            None => host.to_string(),
        };

        let http = Client::builder()
            .timeout(Duration::from_secs(30))
            .build()
            .map_err(|e| AppError::Internal(format!("Failed to build MinIO HTTP client: {e}")))?;
        let stream_http = Client::builder()
            .connect_timeout(Duration::from_secs(10))
            .timeout(Duration::from_secs(600))
            .build()
            .map_err(|e| {
                AppError::Internal(format!("Failed to build MinIO streaming HTTP client: {e}"))
            })?;
        let health_http = Client::builder()
            .timeout(Duration::from_secs(3))
            .build()
            .map_err(|e| {
                AppError::Internal(format!("Failed to build MinIO health HTTP client: {e}"))
            })?;

        Ok(Self {
            endpoint: trimmed,
            host_header,
            access_key: access_key.trim().to_string(),
            secret_key: secret_key.trim().to_string(),
            bucket: bucket.trim().to_string(),
            region: region.trim().to_string(),
            http,
            stream_http,
            health_http,
        })
    }

    pub fn bucket(&self) -> &str {
        &self.bucket
    }

    fn sign_v4_headers(
        &self,
        method: &str,
        canonical_uri: &str,
        payload_bytes: &[u8],
        content_type: Option<&str>,
    ) -> HeaderMap {
        let payload_hash = sha256_hex_bytes(payload_bytes);
        self.sign_v4_headers_with_hash(method, canonical_uri, &payload_hash, content_type)
    }

    fn sign_v4_headers_with_hash(
        &self,
        method: &str,
        canonical_uri: &str,
        payload_hash: &str,
        content_type: Option<&str>,
    ) -> HeaderMap {
        let now = Utc::now();
        let amz_date = now.format("%Y%m%dT%H%M%SZ").to_string();
        let date_stamp = now.format("%Y%m%d").to_string();
        let payload_hash = payload_hash.to_ascii_lowercase();

        let mut canonical_headers_list: Vec<(&str, String)> = vec![
            ("host", self.host_header.clone()),
            ("x-amz-content-sha256", payload_hash.clone()),
            ("x-amz-date", amz_date.clone()),
        ];
        if let Some(ct) = content_type {
            canonical_headers_list.push(("content-type", ct.trim().to_string()));
        }
        canonical_headers_list.sort_by_key(|(k, _)| *k);

        let canonical_headers: String = canonical_headers_list
            .iter()
            .map(|(k, v)| format!("{k}:{v}\n"))
            .collect();
        let signed_headers: String = canonical_headers_list
            .iter()
            .map(|(k, _)| *k)
            .collect::<Vec<_>>()
            .join(";");

        let canonical_request = format!(
            "{method}\n{canonical_uri}\n\n{canonical_headers}\n{signed_headers}\n{payload_hash}"
        );
        let scope = format!("{date_stamp}/{}/s3/aws4_request", self.region);
        let string_to_sign = format!(
            "AWS4-HMAC-SHA256\n{amz_date}\n{scope}\n{}",
            sha256_hex_bytes(canonical_request.as_bytes())
        );

        let k_date = hmac_sha256(
            format!("AWS4{}", self.secret_key).as_bytes(),
            date_stamp.as_bytes(),
        );
        let k_region = hmac_sha256(&k_date, self.region.as_bytes());
        let k_service = hmac_sha256(&k_region, b"s3");
        let k_signing = hmac_sha256(&k_service, b"aws4_request");
        let signature = hex::encode(hmac_sha256(&k_signing, string_to_sign.as_bytes()));

        let authorization = format!(
            "AWS4-HMAC-SHA256 Credential={}/{scope}, SignedHeaders={signed_headers}, Signature={signature}",
            self.access_key
        );

        let mut headers = HeaderMap::new();
        headers.insert(
            "x-amz-date",
            HeaderValue::from_str(&amz_date).expect("ASCII amz date"),
        );
        headers.insert(
            "x-amz-content-sha256",
            HeaderValue::from_str(&payload_hash).expect("ASCII hex hash"),
        );
        headers.insert(
            "authorization",
            HeaderValue::from_str(&authorization).expect("ASCII SigV4 header"),
        );
        if let Some(ct) = content_type
            && let Ok(val) = HeaderValue::from_str(ct)
        {
            headers.insert(CONTENT_TYPE, val);
        }
        headers
    }

    pub async fn ensure_bucket(&self) -> Result<(), AppError> {
        let canonical_uri = canonical_path_for_object(&self.bucket, None);
        let url = format!("{}{}", self.endpoint, canonical_uri);

        let head_headers = self.sign_v4_headers("HEAD", &canonical_uri, b"", None);
        let head_resp = self
            .http
            .request(Method::HEAD, &url)
            .headers(head_headers)
            .send()
            .await
            .map_err(|e| AppError::ServiceUnavailable(format!("MinIO unreachable: {e}")))?;

        if head_resp.status().is_success() {
            return Ok(());
        }
        if head_resp.status() != StatusCode::NOT_FOUND {
            let status = head_resp.status();
            let text = head_resp.text().await.unwrap_or_default();
            return Err(AppError::Internal(format!(
                "MinIO HEAD bucket failed ({status}): {text}"
            )));
        }

        let put_headers = self.sign_v4_headers("PUT", &canonical_uri, b"", None);
        let put_resp = self
            .http
            .request(Method::PUT, &url)
            .headers(put_headers)
            .send()
            .await
            .map_err(|e| AppError::ServiceUnavailable(format!("MinIO create bucket failed: {e}")))?;

        if put_resp.status().is_success() || put_resp.status() == StatusCode::CONFLICT {
            return Ok(());
        }
        let status = put_resp.status();
        let text = put_resp.text().await.unwrap_or_default();
        Err(AppError::Internal(format!(
            "MinIO PUT bucket failed ({status}): {text}"
        )))
    }

    pub async fn put_object(
        &self,
        key: &str,
        content_type: &str,
        data: &[u8],
    ) -> Result<(), AppError> {
        let canonical_uri = canonical_path_for_object(&self.bucket, Some(key));
        let url = format!("{}{}", self.endpoint, canonical_uri);
        let headers = self.sign_v4_headers("PUT", &canonical_uri, data, Some(content_type));

        let resp = self
            .http
            .request(Method::PUT, &url)
            .headers(headers)
            .body(data.to_vec())
            .send()
            .await
            .map_err(|e| AppError::ServiceUnavailable(format!("MinIO PUT failed: {e}")))?;

        if !resp.status().is_success() {
            let status = resp.status();
            let body = resp.text().await.unwrap_or_default();
            return Err(AppError::Internal(format!(
                "MinIO PUT object '{key}' failed ({status}): {body}"
            )));
        }
        Ok(())
    }

    pub async fn put_object_from_file(
        &self,
        key: &str,
        content_type: &str,
        file_path: &std::path::Path,
        size_bytes: u64,
        sha256_hex: &str,
    ) -> Result<(), AppError> {
        use tokio::io::AsyncReadExt;

        let canonical_uri = canonical_path_for_object(&self.bucket, Some(key));
        let url = format!("{}{}", self.endpoint, canonical_uri);
        let mut headers = self.sign_v4_headers_with_hash(
            "PUT",
            &canonical_uri,
            sha256_hex,
            Some(content_type),
        );
        if let Ok(len_val) = HeaderValue::from_str(&size_bytes.to_string()) {
            headers.insert(reqwest::header::CONTENT_LENGTH, len_val);
        }

        let file = tokio::fs::File::open(file_path)
            .await
            .map_err(|e| AppError::Internal(format!("Open spool file for MinIO PUT failed: {e}")))?;

        let stream = futures_util::stream::try_unfold(file, |mut f| async move {
            let mut buf = vec![0u8; 64 * 1024];
            let n = f.read(&mut buf).await?;
            if n == 0 {
                Ok::<_, std::io::Error>(None)
            } else {
                buf.truncate(n);
                Ok(Some((axum::body::Bytes::from(buf), f)))
            }
        });

        let resp = self
            .stream_http
            .request(Method::PUT, &url)
            .headers(headers)
            .body(reqwest::Body::wrap_stream(stream))
            .send()
            .await
            .map_err(|e| AppError::ServiceUnavailable(format!("MinIO streaming PUT failed: {e}")))?;

        if !resp.status().is_success() {
            let status = resp.status();
            let body = resp.text().await.unwrap_or_default();
            return Err(AppError::Internal(format!(
                "MinIO streaming PUT object '{key}' failed ({status}): {body}"
            )));
        }
        Ok(())
    }

    pub async fn get_object(&self, key: &str) -> Result<Option<(String, Vec<u8>)>, AppError> {
        let canonical_uri = canonical_path_for_object(&self.bucket, Some(key));
        let url = format!("{}{}", self.endpoint, canonical_uri);
        let headers = self.sign_v4_headers("GET", &canonical_uri, b"", None);

        let resp = self
            .http
            .request(Method::GET, &url)
            .headers(headers)
            .send()
            .await
            .map_err(|e| AppError::ServiceUnavailable(format!("MinIO GET failed: {e}")))?;

        if resp.status() == StatusCode::NOT_FOUND {
            return Ok(None);
        }
        if !resp.status().is_success() {
            let status = resp.status();
            let body = resp.text().await.unwrap_or_default();
            return Err(AppError::Internal(format!(
                "MinIO GET object '{key}' failed ({status}): {body}"
            )));
        }
        let mime = resp
            .headers()
            .get(CONTENT_TYPE)
            .and_then(|v| v.to_str().ok())
            .unwrap_or("application/octet-stream")
            .to_string();
        let bytes = resp
            .bytes()
            .await
            .map_err(|e| AppError::Internal(format!("MinIO read body failed: {e}")))?
            .to_vec();
        Ok(Some((mime, bytes)))
    }

    pub async fn get_object_stream(
        &self,
        key: &str,
    ) -> Result<Option<(String, Option<u64>, reqwest::Response)>, AppError> {
        let canonical_uri = canonical_path_for_object(&self.bucket, Some(key));
        let url = format!("{}{}", self.endpoint, canonical_uri);
        let headers = self.sign_v4_headers("GET", &canonical_uri, b"", None);

        let resp = self
            .stream_http
            .request(Method::GET, &url)
            .headers(headers)
            .send()
            .await
            .map_err(|e| AppError::ServiceUnavailable(format!("MinIO GET stream failed: {e}")))?;

        if resp.status() == StatusCode::NOT_FOUND {
            return Ok(None);
        }
        if !resp.status().is_success() {
            let status = resp.status();
            let body = resp.text().await.unwrap_or_default();
            return Err(AppError::Internal(format!(
                "MinIO GET stream '{key}' failed ({status}): {body}"
            )));
        }
        let mime = resp
            .headers()
            .get(CONTENT_TYPE)
            .and_then(|v| v.to_str().ok())
            .unwrap_or("application/octet-stream")
            .to_string();
        let content_len = resp.content_length();
        Ok(Some((mime, content_len, resp)))
    }
}

/// Converts a `reqwest::Response` into a streaming Axum body without buffering
/// the entire object in RAM or requiring `reqwest/stream`.
pub fn response_to_stream_body(resp: reqwest::Response) -> axum::body::Body {
    let stream = futures_util::stream::try_unfold(resp, |mut r| async move {
        match r.chunk().await {
            Ok(Some(chunk)) => Ok::<_, std::io::Error>(Some((chunk, r))),
            Ok(None) => Ok(None),
            Err(e) => Err(std::io::Error::other(e.to_string())),
        }
    });
    axum::body::Body::from_stream(stream)
}

impl MinioClient {

    pub async fn delete_object(&self, key: &str) -> Result<(), AppError> {
        let canonical_uri = canonical_path_for_object(&self.bucket, Some(key));
        let url = format!("{}{}", self.endpoint, canonical_uri);
        let headers = self.sign_v4_headers("DELETE", &canonical_uri, b"", None);

        let resp = self
            .http
            .request(Method::DELETE, &url)
            .headers(headers)
            .send()
            .await
            .map_err(|e| AppError::ServiceUnavailable(format!("MinIO DELETE failed: {e}")))?;

        if resp.status().is_success() || resp.status() == StatusCode::NOT_FOUND {
            return Ok(());
        }
        let status = resp.status();
        let body = resp.text().await.unwrap_or_default();
        Err(AppError::Internal(format!(
            "MinIO DELETE object '{key}' failed ({status}): {body}"
        )))
    }

    pub async fn health_check(&self) -> Result<(), String> {
        let canonical_uri = canonical_path_for_object(&self.bucket, None);
        let url = format!("{}{}", self.endpoint, canonical_uri);
        let headers = self.sign_v4_headers("HEAD", &canonical_uri, b"", None);

        let resp = self
            .health_http
            .request(Method::HEAD, &url)
            .headers(headers)
            .send()
            .await
            .map_err(|e| e.to_string())?;

        if resp.status().is_success() {
            Ok(())
        } else {
            Err(format!("status {}", resp.status()))
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use axum::{
        Router,
        body::Bytes,
        extract::Path,
        http::{HeaderMap, StatusCode, header::CONTENT_TYPE},
        response::IntoResponse,
        routing::{head, put},
    };
    use std::collections::HashMap;
    use std::sync::Arc;
    use tokio::net::TcpListener;
    use tokio::sync::RwLock;

    #[tokio::test]
    async fn minio_sigv4_ensure_put_get_delete_round_trip() {
        type MockStore = Arc<RwLock<HashMap<String, (String, Vec<u8>)>>>;
        let store: MockStore = Arc::default();
        let bucket_exists = Arc::new(RwLock::new(false));
        let last_auth = Arc::new(RwLock::new(String::new()));

        let s_put = store.clone();
        let a_put = last_auth.clone();
        let s_get = store.clone();
        let s_del = store.clone();
        let b_head = bucket_exists.clone();
        let b_put = bucket_exists.clone();

        let app = Router::new()
            .route(
                "/{bucket}",
                head(move || {
                    let b = b_head.clone();
                    async move {
                        if *b.read().await {
                            StatusCode::OK
                        } else {
                            StatusCode::NOT_FOUND
                        }
                    }
                })
                .put(move || {
                    let b = b_put.clone();
                    async move {
                        *b.write().await = true;
                        StatusCode::OK
                    }
                }),
            )
            .route(
                "/{bucket}/{*key}",
                put(move |Path((_b, key)): Path<(String, String)>, headers: HeaderMap, body: Bytes| {
                    let s = s_put.clone();
                    let a = a_put.clone();
                    async move {
                        let auth = headers
                            .get("authorization")
                            .and_then(|v| v.to_str().ok())
                            .unwrap_or_default()
                            .to_string();
                        *a.write().await = auth;
                        let ct = headers
                            .get(CONTENT_TYPE)
                            .and_then(|v| v.to_str().ok())
                            .unwrap_or("application/octet-stream")
                            .to_string();
                        s.write().await.insert(key, (ct, body.to_vec()));
                        StatusCode::OK
                    }
                })
                .get(move |Path((_b, key)): Path<(String, String)>| {
                    let s = s_get.clone();
                    async move {
                        match s.read().await.get(&key).cloned() {
                            Some((ct, data)) => {
                                (StatusCode::OK, [(CONTENT_TYPE, ct)], data).into_response()
                            }
                            None => StatusCode::NOT_FOUND.into_response(),
                        }
                    }
                })
                .delete(move |Path((_b, key)): Path<(String, String)>| {
                    let s = s_del.clone();
                    async move {
                        s.write().await.remove(&key);
                        StatusCode::NO_CONTENT
                    }
                }),
            );

        let listener = TcpListener::bind("127.0.0.1:0").await.unwrap();
        let addr = listener.local_addr().unwrap();
        let server = tokio::spawn(async move {
            let _ = axum::serve(listener, app).await;
        });

        let client = MinioClient::new(
            &format!("http://{addr}"),
            "test-access",
            "test-secret",
            "hospital-media",
            "us-east-1",
        )
        .unwrap();

        client.ensure_bucket().await.unwrap();
        assert!(client.health_check().await.is_ok());

        let payload = b"hello-minio-png-bytes".to_vec();
        client
            .put_object("avatars/u1/v1.png", "image/png", &payload)
            .await
            .unwrap();
        assert!(
            last_auth
                .read()
                .await
                .starts_with("AWS4-HMAC-SHA256 Credential=test-access/")
        );

        let got = client
            .get_object("avatars/u1/v1.png")
            .await
            .unwrap()
            .expect("object exists");
        assert_eq!(got.0, "image/png");
        assert_eq!(got.1, payload);

        client.delete_object("avatars/u1/v1.png").await.unwrap();
        assert!(client.get_object("avatars/u1/v1.png").await.unwrap().is_none());

        // Streaming upload from temp file
        let stream_payload: Vec<u8> = (0..150_000).map(|i| (i % 251) as u8).collect();
        let stream_sha = sha256_hex_bytes(&stream_payload);
        let temp_path = std::env::temp_dir().join(format!("minio_stream_test_{}.bin", uuid::Uuid::now_v7()));
        tokio::fs::write(&temp_path, &stream_payload).await.unwrap();
        client
            .put_object_from_file(
                "attachments/s1/big.bin",
                "application/octet-stream",
                &temp_path,
                stream_payload.len() as u64,
                &stream_sha,
            )
            .await
            .unwrap();
        let _ = std::fs::remove_file(&temp_path);

        let got_stream = client
            .get_object("attachments/s1/big.bin")
            .await
            .unwrap()
            .expect("streamed object exists");
        assert_eq!(got_stream.1, stream_payload);

        server.abort();
    }
}
