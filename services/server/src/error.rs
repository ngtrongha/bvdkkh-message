use axum::{
    Json,
    http::StatusCode,
    response::{IntoResponse, Response},
};
use serde::Serialize;
use thiserror::Error;

#[derive(Debug, Error)]
pub enum AppError {
    #[error("{0}")]
    BadRequest(String),
    #[error("{0}")]
    Unauthorized(String),
    #[error("{0}")]
    Forbidden(String),
    #[error("{0}")]
    NotFound(String),
    #[error("{0}")]
    Conflict(String),
    #[error("{0}")]
    PayloadTooLarge(String),
    #[error("{0}")]
    StorageQuotaExceeded(String),
    #[error("{0}")]
    TooManyRequests(String),
    #[error("{0}")]
    ServiceUnavailable(String),
    #[error("internal server error")]
    Internal(String),
}

#[derive(Serialize)]
struct ErrorEnvelope<'a> {
    error: ErrorBody<'a>,
}

#[derive(Serialize)]
struct ErrorBody<'a> {
    code: &'a str,
    message: &'a str,
    #[serde(skip_serializing_if = "Option::is_none")]
    request_id: Option<String>,
}

impl IntoResponse for AppError {
    fn into_response(self) -> Response {
        let request_id = crate::logging::current_request_context().map(|c| c.request_id);
        let (status, code, message) = match &self {
            Self::BadRequest(msg) => (StatusCode::BAD_REQUEST, "bad_request", msg.as_str()),
            Self::Unauthorized(msg) => {
                tracing::warn!(request_id = ?request_id, code = "unauthorized", error = %msg, "request unauthorized");
                (StatusCode::UNAUTHORIZED, "unauthorized", msg.as_str())
            }
            Self::Forbidden(msg) => {
                tracing::warn!(request_id = ?request_id, code = "forbidden", error = %msg, "request forbidden");
                (StatusCode::FORBIDDEN, "forbidden", msg.as_str())
            }
            Self::NotFound(msg) => (StatusCode::NOT_FOUND, "not_found", msg.as_str()),
            Self::Conflict(msg) => (StatusCode::CONFLICT, "conflict", msg.as_str()),
            Self::PayloadTooLarge(msg) => {
                (StatusCode::PAYLOAD_TOO_LARGE, "payload_too_large", msg.as_str())
            }
            Self::StorageQuotaExceeded(msg) => (
                StatusCode::INSUFFICIENT_STORAGE,
                "storage_quota_exceeded",
                msg.as_str(),
            ),
            Self::TooManyRequests(msg) => {
                tracing::warn!(request_id = ?request_id, code = "too_many_requests", error = %msg, "request rate limited");
                (StatusCode::TOO_MANY_REQUESTS, "too_many_requests", msg.as_str())
            }
            Self::ServiceUnavailable(msg) => (
                StatusCode::SERVICE_UNAVAILABLE,
                "service_unavailable",
                msg.as_str(),
            ),
            Self::Internal(detail) => {
                tracing::error!(request_id = ?request_id, error = %detail, "internal server error");
                (
                    StatusCode::INTERNAL_SERVER_ERROR,
                    "internal_error",
                    "Internal server error",
                )
            }
        };

        (
            status,
            Json(ErrorEnvelope {
                error: ErrorBody {
                    code,
                    message,
                    request_id,
                },
            }),
        )
            .into_response()
    }
}
