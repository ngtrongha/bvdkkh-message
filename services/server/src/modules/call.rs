use crate::error::AppError;
use crate::modules::access::assert_conversation_member;
use crate::security::RequireAuth;
use crate::state::AppState;
use crate::store::DataStore;
use axum::{
    Json,
    body::Bytes,
    extract::State,
    http::HeaderMap,
};
use base64::{Engine as _, engine::general_purpose::{STANDARD, URL_SAFE_NO_PAD}};
use chrono::{DateTime, Utc};
use hmac::{Hmac, Mac};
use serde::{Deserialize, Serialize};
use sha1::Sha1;
use sha2::Sha256;
use sqlx::Row;
use uuid::Uuid;

type HmacSha256 = Hmac<Sha256>;
type HmacSha1 = Hmac<Sha1>;

#[derive(Deserialize)]
pub struct CallTokenRequest {
    pub conversation_id: Uuid,
    pub media_type: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct IceServerDto {
    pub urls: Vec<String>,
    pub username: String,
    pub credential: String,
}

#[derive(Serialize)]
pub struct CallTokenResponse {
    pub call_id: Uuid,
    pub livekit_url: String,
    pub room_name: String,
    pub token: String,
    pub expires_in_seconds: i64,
    pub ice_servers: Vec<IceServerDto>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct CallHistoryDto {
    pub id: Uuid,
    pub conversation_id: Uuid,
    pub conversation_title: String,
    pub room_name: String,
    pub initiator_id: Uuid,
    pub media_type: String,
    pub status: String,
    pub started_at: DateTime<Utc>,
    pub ended_at: Option<DateTime<Utc>>,
}

#[derive(Serialize)]
struct LiveKitVideoGrant<'a> {
    #[serde(rename = "roomJoin")]
    room_join: bool,
    room: &'a str,
    #[serde(rename = "canPublish")]
    can_publish: bool,
    #[serde(rename = "canSubscribe")]
    can_subscribe: bool,
    #[serde(rename = "canPublishData")]
    can_publish_data: bool,
}

#[derive(Serialize)]
struct LiveKitClaims<'a> {
    iss: &'a str,
    sub: String,
    name: &'a str,
    nbf: i64,
    exp: i64,
    video: LiveKitVideoGrant<'a>,
}

fn sign_livekit_hs256_jwt(
    api_key: &str,
    api_secret: &str,
    identity: Uuid,
    display_name: &str,
    room_name: &str,
    ttl_seconds: i64,
) -> Result<String, AppError> {
    let header_json = br#"{"alg":"HS256","typ":"JWT"}"#;
    let now = Utc::now().timestamp();
    let claims = LiveKitClaims {
        iss: api_key,
        sub: identity.to_string(),
        name: display_name,
        nbf: now - 5,
        exp: now + ttl_seconds,
        video: LiveKitVideoGrant {
            room_join: true,
            room: room_name,
            can_publish: true,
            can_subscribe: true,
            can_publish_data: true,
        },
    };
    let payload_json =
        serde_json::to_vec(&claims).map_err(|e| AppError::Internal(e.to_string()))?;

    let signing_input = format!(
        "{}.{}",
        URL_SAFE_NO_PAD.encode(header_json),
        URL_SAFE_NO_PAD.encode(payload_json)
    );
    let mut mac = HmacSha256::new_from_slice(api_secret.as_bytes())
        .map_err(|_| AppError::Internal("invalid LiveKit signing key".to_string()))?;
    mac.update(signing_input.as_bytes());
    let signature = mac.finalize().into_bytes();

    Ok(format!(
        "{}.{}",
        signing_input,
        URL_SAFE_NO_PAD.encode(signature)
    ))
}

/// Builds ephemeral coturn REST API credentials (`use-auth-secret` HMAC-SHA1).
fn build_turn_ice_servers(
    turn_url: Option<&str>,
    turn_secret: Option<&str>,
    user_id: Uuid,
    ttl_seconds: i64,
) -> Vec<IceServerDto> {
    let (Some(url), Some(secret)) = (turn_url, turn_secret) else {
        return Vec::new();
    };
    let exp = Utc::now().timestamp() + ttl_seconds;
    let username = format!("{exp}:{user_id}");
    let Ok(mut mac) = HmacSha1::new_from_slice(secret.as_bytes()) else {
        return Vec::new();
    };
    mac.update(username.as_bytes());
    let credential = STANDARD.encode(mac.finalize().into_bytes());
    let base = url.trim().trim_end_matches('/');
    let mut urls = vec![format!("{base}?transport=udp"), format!("{base}?transport=tcp")];
    urls.dedup();
    vec![IceServerDto {
        urls,
        username,
        credential,
    }]
}

pub async fn request_call_token(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
    Json(req): Json<CallTokenRequest>,
) -> Result<Json<CallTokenResponse>, AppError> {
    if req.media_type != "audio" && req.media_type != "video" {
        return Err(AppError::BadRequest(
            "media_type must be 'audio' or 'video'".to_string(),
        ));
    }
    assert_conversation_member(&state.store, req.conversation_id, claims.sub).await?;

    let (api_key, api_secret) = match (
        state.config.livekit_api_key.as_deref(),
        state.config.livekit_api_secret.as_deref(),
    ) {
        (Some(k), Some(s)) => (k, s),
        _ if state.config.is_production => {
            return Err(AppError::ServiceUnavailable(
                "LiveKit credentials are not configured".to_string(),
            ));
        }
        _ => ("devkey", "devsecret_hospital_lan_only_32bytes"),
    };

    let livekit_url = state
        .config
        .livekit_url
        .clone()
        .unwrap_or_else(|| "wss://chat.bvdkkh.local/livekit".to_string());
    let room_name = format!("conv-{}", req.conversation_id);
    let ttl_seconds = 3600;
    let token = sign_livekit_hs256_jwt(
        api_key,
        api_secret,
        claims.sub,
        &claims.emp,
        &room_name,
        ttl_seconds,
    )?;
    let ice_servers = build_turn_ice_servers(
        state.config.turn_url.as_deref(),
        state.config.turn_shared_secret.as_deref(),
        claims.sub,
        ttl_seconds,
    );

    let call_id = match &state.store {
        DataStore::Memory(mem) => {
            mem.upsert_call_session(req.conversation_id, &room_name, claims.sub, &req.media_type)
                .await
        }
        DataStore::Postgres(pool) => {
            let new_id = Uuid::now_v7();
            let row_id: Option<Uuid> = sqlx::query_scalar(
                r#"
                INSERT INTO call_sessions (id, conversation_id, livekit_room_name, initiator_id, media_type, status)
                VALUES ($1, $2, $3, $4, $5, 'ringing')
                ON CONFLICT (livekit_room_name) DO UPDATE SET
                    media_type = EXCLUDED.media_type,
                    status = CASE WHEN call_sessions.status = 'ended' THEN 'ringing' ELSE call_sessions.status END,
                    ended_at = CASE WHEN call_sessions.status = 'ended' THEN NULL ELSE call_sessions.ended_at END
                RETURNING id
                "#,
            )
            .bind(new_id)
            .bind(req.conversation_id)
            .bind(&room_name)
            .bind(claims.sub)
            .bind(&req.media_type)
            .fetch_optional(pool)
            .await
            .ok()
            .flatten();

            let resolved_id = row_id.unwrap_or(new_id);
            let _ = sqlx::query(
                r#"
                INSERT INTO call_participants (call_session_id, user_id)
                VALUES ($1, $2)
                ON CONFLICT (call_session_id, user_id) DO UPDATE SET left_at = NULL
                "#,
            )
            .bind(resolved_id)
            .bind(claims.sub)
            .execute(pool)
            .await;
            resolved_id
        }
    };

    let _ = crate::modules::audit::record_audit_event_ex(
        &state.store,
        Some(claims.sub),
        Some(claims.dev),
        "call.token_issued",
        shared_protocol::auth::AuditCategory::Call,
        shared_protocol::auth::AuditSeverity::Info,
        shared_protocol::auth::AuditOutcome::Success,
        "call_session",
        Some(call_id),
        serde_json::json!({
            "conversation_id": req.conversation_id,
            "media_type": req.media_type,
            "room_name": room_name,
        }),
    )
    .await;

    Ok(Json(CallTokenResponse {
        call_id,
        livekit_url,
        room_name,
        token,
        expires_in_seconds: ttl_seconds,
        ice_servers,
    }))
}

pub async fn list_call_history(
    State(state): State<AppState>,
    RequireAuth(claims): RequireAuth,
) -> Result<Json<Vec<CallHistoryDto>>, AppError> {
    match &state.store {
        DataStore::Memory(mem) => Ok(Json(mem.list_call_history(claims.sub).await)),
        DataStore::Postgres(pool) => {
            let rows = sqlx::query(
                r#"
                SELECT cs.id, cs.conversation_id, COALESCE(c.title, 'Cuộc gọi nội bộ') AS conversation_title,
                       cs.livekit_room_name, cs.initiator_id, cs.media_type, cs.status,
                       cs.started_at, cs.ended_at
                FROM call_sessions cs
                INNER JOIN conversation_members cm ON cm.conversation_id = cs.conversation_id
                INNER JOIN conversations c ON c.id = cs.conversation_id
                WHERE cm.user_id = $1
                ORDER BY cs.started_at DESC
                LIMIT 50
                "#,
            )
            .bind(claims.sub)
            .fetch_all(pool)
            .await
            .map_err(|e| AppError::Internal(format!("list call history failed: {e}")))?;

            let items = rows
                .into_iter()
                .map(|r| CallHistoryDto {
                    id: r.get("id"),
                    conversation_id: r.get("conversation_id"),
                    conversation_title: r.get("conversation_title"),
                    room_name: r.get("livekit_room_name"),
                    initiator_id: r.get("initiator_id"),
                    media_type: r.get("media_type"),
                    status: r.get("status"),
                    started_at: r.get("started_at"),
                    ended_at: r.get("ended_at"),
                })
                .collect();

            Ok(Json(items))
        }
    }
}

fn resolve_livekit_credentials(state: &AppState) -> Result<(&str, &str), AppError> {
    match (
        state.config.livekit_api_key.as_deref(),
        state.config.livekit_api_secret.as_deref(),
    ) {
        (Some(k), Some(s)) => Ok((k, s)),
        _ if state.config.is_production => Err(AppError::ServiceUnavailable(
            "LiveKit credentials are not configured".to_string(),
        )),
        _ => Ok(("devkey", "devsecret_hospital_lan_only_32bytes")),
    }
}

fn verify_livekit_webhook_jwt(
    auth_header: &str,
    api_key: &str,
    api_secret: &str,
    raw_body: &[u8],
) -> Result<(), AppError> {
    use sha2::Digest;

    let token = auth_header
        .trim()
        .strip_prefix("Bearer ")
        .unwrap_or(auth_header.trim());
    let parts: Vec<&str> = token.split('.').collect();
    if parts.len() != 3 {
        return Err(AppError::Unauthorized(
            "Malformed LiveKit webhook token".to_string(),
        ));
    }
    let signing_input = format!("{}.{}", parts[0], parts[1]);
    let sig_bytes = URL_SAFE_NO_PAD
        .decode(parts[2])
        .map_err(|_| AppError::Unauthorized("Invalid webhook signature encoding".to_string()))?;

    let mut mac = HmacSha256::new_from_slice(api_secret.as_bytes())
        .map_err(|_| AppError::Internal("invalid LiveKit signing key".to_string()))?;
    mac.update(signing_input.as_bytes());
    mac.verify_slice(&sig_bytes)
        .map_err(|_| AppError::Unauthorized("Invalid LiveKit webhook signature".to_string()))?;

    let payload_bytes = URL_SAFE_NO_PAD
        .decode(parts[1])
        .map_err(|_| AppError::Unauthorized("Invalid webhook payload encoding".to_string()))?;
    let claims: serde_json::Value = serde_json::from_slice(&payload_bytes)
        .map_err(|_| AppError::Unauthorized("Invalid webhook claims JSON".to_string()))?;

    if claims.get("iss").and_then(|v| v.as_str()) != Some(api_key) {
        return Err(AppError::Unauthorized(
            "LiveKit webhook issuer mismatch".to_string(),
        ));
    }
    let now = Utc::now().timestamp();
    if let Some(exp) = claims.get("exp").and_then(|v| v.as_i64())
        && exp <= now - 5
    {
        return Err(AppError::Unauthorized(
            "LiveKit webhook token expired".to_string(),
        ));
    }

    let claimed_sha = claims
        .get("sha256")
        .and_then(|v| v.as_str())
        .ok_or_else(|| AppError::Unauthorized("Missing sha256 claim in webhook token".to_string()))?;
    let actual_digest = Sha256::digest(raw_body);
    let expected_std = STANDARD.encode(actual_digest);
    let expected_url = URL_SAFE_NO_PAD.encode(actual_digest);
    let trimmed = claimed_sha.trim();
    if trimmed != expected_std && trimmed != expected_url {
        return Err(AppError::Unauthorized(
            "LiveKit webhook body hash mismatch".to_string(),
        ));
    }

    Ok(())
}

pub async fn livekit_webhook(
    State(state): State<AppState>,
    headers: HeaderMap,
    body: Bytes,
) -> Result<Json<serde_json::Value>, AppError> {
    let (api_key, api_secret) = resolve_livekit_credentials(&state)?;
    let auth_header = headers
        .get(axum::http::header::AUTHORIZATION)
        .and_then(|v| v.to_str().ok())
        .ok_or_else(|| AppError::Unauthorized("Missing LiveKit webhook Authorization".to_string()))?;
    verify_livekit_webhook_jwt(auth_header, api_key, api_secret, &body)?;

    let payload: serde_json::Value = serde_json::from_slice(&body)
        .map_err(|e| AppError::BadRequest(format!("Invalid webhook JSON payload: {e}")))?;

    let event = payload
        .get("event")
        .and_then(|v| v.as_str())
        .unwrap_or_default();
    let room_name = payload
        .get("room")
        .and_then(|r| r.get("name"))
        .and_then(|v| v.as_str());
    let participant_id = payload
        .get("participant")
        .and_then(|p| p.get("identity"))
        .and_then(|v| v.as_str())
        .and_then(|s| Uuid::parse_str(s).ok());

    tracing::info!(%event, ?room_name, "livekit webhook received");

    if let Some(room) = room_name {
        match &state.store {
            DataStore::Memory(mem) => {
                mem.apply_livekit_webhook(event, room, participant_id).await;
            }
            DataStore::Postgres(pool) => match event {
                "room_started" => {
                    let _ = sqlx::query(
                        "UPDATE call_sessions SET status = 'active' WHERE livekit_room_name = $1",
                    )
                    .bind(room)
                    .execute(pool)
                    .await;
                }
                "room_finished" => {
                    let _ = sqlx::query(
                        "UPDATE call_sessions SET status = 'ended', ended_at = NOW() WHERE livekit_room_name = $1",
                    )
                    .bind(room)
                    .execute(pool)
                    .await;
                }
                "participant_joined" => {
                    if let Some(uid) = participant_id {
                        let _ = sqlx::query(
                            r#"
                            INSERT INTO call_participants (call_session_id, user_id)
                            SELECT id, $2 FROM call_sessions WHERE livekit_room_name = $1
                            ON CONFLICT (call_session_id, user_id) DO UPDATE SET left_at = NULL
                            "#,
                        )
                        .bind(room)
                        .bind(uid)
                        .execute(pool)
                        .await;
                    }
                }
                "participant_left" => {
                    if let Some(uid) = participant_id {
                        let _ = sqlx::query(
                            r#"
                            UPDATE call_participants
                            SET left_at = NOW()
                            WHERE user_id = $2
                              AND call_session_id = (SELECT id FROM call_sessions WHERE livekit_room_name = $1)
                            "#,
                        )
                        .bind(room)
                        .bind(uid)
                        .execute(pool)
                        .await;
                    }
                }
                _ => {}
            },
        }
        if event == "room_finished" {
            let _ = crate::modules::audit::record_audit_event_ex(
                &state.store,
                None,
                None,
                "call.room_finished",
                shared_protocol::auth::AuditCategory::Call,
                shared_protocol::auth::AuditSeverity::Info,
                shared_protocol::auth::AuditOutcome::Success,
                "call_session",
                None,
                serde_json::json!({ "room_name": room }),
            )
            .await;
        }
    }

    Ok(Json(serde_json::json!({ "accepted": true })))
}
