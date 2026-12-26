pub mod config;
pub mod error;
pub mod infra;
pub mod logging;
pub mod modules;
pub mod realtime;
pub mod security;
pub mod state;
pub mod store;

use crate::modules::{admin, auth, call, chat, documents, health, media, org, releases, users};
use crate::state::AppState;
use axum::{
    Router,
    http::{HeaderValue, header},
    middleware,
    routing::{delete, get, post, put},
};
use tower_http::{limit::RequestBodyLimitLayer, set_header::SetResponseHeaderLayer};

pub fn build_router(state: AppState) -> Router {
    let max_body = state.config.max_body_bytes;

    let standard_routes = Router::new()
        .route("/api/v1/health", get(health::health_check))
        .route("/api/v1/health/metrics", get(health::admin_metrics))
        // Client release manifest & offline LAN auto-update downloads
        .route("/api/v1/releases/latest", get(releases::get_latest_release))
        .route(
            "/api/v1/releases/download/{filename}",
            get(releases::download_release_file),
        )
        // Authentication (Admin-provisioned accounts only)
        .route("/api/v1/auth/login", post(auth::login))
        .route("/api/v1/auth/activate", post(auth::activate))
        .route("/api/v1/auth/refresh", post(auth::refresh))
        .route("/api/v1/auth/logout", post(auth::logout))
        .route("/api/v1/auth/me", get(auth::me))
        // Self-service presence, profile, password & avatar settings
        .route("/api/v1/users/me/presence", put(users::update_my_presence))
        .route("/api/v1/users/me/profile", put(users::update_my_profile))
        .route("/api/v1/users/me/password", put(users::change_my_password))
        .route(
            "/api/v1/users/me/avatar",
            put(users::upload_my_avatar).delete(users::delete_my_avatar),
        )
        .route("/api/v1/users/{id}/avatar", get(users::get_user_avatar))
        .route(
            "/api/v1/users/{id}/avatar/raw",
            get(users::get_user_avatar_raw),
        )
        // Admin provisioning, dynamic RBAC positions, org unit CRUD & audit logs
        .route(
            "/api/v1/admin/users",
            get(admin::list_users).post(admin::provision_user),
        )
        .route("/api/v1/admin/users/{id}", put(admin::update_user))
        .route(
            "/api/v1/admin/users/{id}/storage-quota",
            put(admin::update_user_storage_quota),
        )
        .route(
            "/api/v1/admin/users/{id}/avatar",
            put(users::admin_upload_user_avatar).delete(users::admin_delete_user_avatar),
        )
        .route(
            "/api/v1/admin/users/import",
            post(admin::bulk_provision_users),
        )
        .route(
            "/api/v1/admin/users/{id}/reset-activation",
            post(admin::reset_activation_code),
        )
        .route(
            "/api/v1/admin/users/{id}/status",
            post(admin::update_user_status),
        )
        .route(
            "/api/v1/admin/users/{id}/revoke-sessions",
            post(admin::revoke_user_sessions),
        )
        .route(
            "/api/v1/admin/departments",
            get(admin::list_admin_departments).post(admin::create_department),
        )
        .route(
            "/api/v1/admin/departments/{id}",
            put(admin::update_department).delete(admin::delete_department),
        )
        .route(
            "/api/v1/admin/positions",
            get(admin::list_positions).post(admin::create_position),
        )
        .route(
            "/api/v1/admin/positions/{id}",
            put(admin::update_position).delete(admin::delete_position),
        )
        .route("/api/v1/admin/audit-logs", get(admin::list_audit_logs))
        .route(
            "/api/v1/admin/audit-logs/search",
            get(admin::search_audit_logs),
        )
        .route(
            "/api/v1/admin/audit-logs/export",
            get(admin::export_audit_logs),
        )
        .route(
            "/api/v1/admin/audit-logs/verify",
            get(admin::verify_audit_logs),
        )
        // Organization directory
        .route("/api/v1/org/departments", get(org::list_departments))
        .route("/api/v1/org/staff", get(org::list_staff))
        // Messaging, Vietnamese search, recall, reactions, urgent acks & WebSocket gateway
        .route(
            "/api/v1/conversations",
            get(chat::list_conversations).post(chat::create_conversation),
        )
        .route(
            "/api/v1/conversations/{id}/members",
            get(chat::list_members).post(chat::add_members),
        )
        .route(
            "/api/v1/conversations/{id}/members/{user_id}",
            delete(chat::remove_member),
        )
        .route(
            "/api/v1/conversations/{id}/messages",
            get(chat::get_messages).post(chat::send_message_http),
        )
        .route(
            "/api/v1/conversations/{id}/messages/{msg_id}/recall",
            post(chat::recall_message),
        )
        .route(
            "/api/v1/conversations/{id}/messages/{msg_id}/reactions",
            post(chat::toggle_reaction),
        )
        .route(
            "/api/v1/conversations/{id}/messages/{msg_id}/ack",
            post(chat::ack_urgent_message),
        )
        .route(
            "/api/v1/conversations/{id}/messages/{msg_id}/acks",
            get(chat::list_urgent_message_acks),
        )
        .route("/api/v1/messages/search", get(chat::search_messages))
        .route("/api/v1/ws", get(chat::ws_handler))
        // Media safety init, upload/download/stream (MinIO + ClamAV) & LiveKit/coturn calls
        .route("/api/v1/media/init", post(media::init_media_upload))
        .route("/api/v1/media/{id}/upload", put(media::upload_media_content))
        .route(
            "/api/v1/media/{id}/download",
            get(media::download_media_content),
        )
        .route(
            "/api/v1/media/{id}/stream",
            get(media::stream_media_content),
        )
        // Personal cloud documents (My Document) & hierarchical folder tree
        .route("/api/v1/documents", get(documents::get_workspace))
        .route("/api/v1/documents/quota", get(documents::get_quota))
        .route(
            "/api/v1/documents/folders",
            post(documents::create_folder),
        )
        .route(
            "/api/v1/documents/folders/{id}",
            put(documents::update_folder).delete(documents::delete_folder),
        )
        .route("/api/v1/documents/upload", post(documents::upload_document))
        .route(
            "/api/v1/documents/from-attachment",
            post(documents::save_from_attachment),
        )
        .route(
            "/api/v1/documents/{id}",
            put(documents::update_document).delete(documents::delete_document),
        )
        .route(
            "/api/v1/documents/{id}/download",
            get(documents::download_document),
        )
        .route(
            "/api/v1/documents/{id}/stream",
            get(documents::stream_document),
        )
        .route(
            "/api/v1/documents/{id}/to-attachment",
            post(documents::document_to_attachment),
        )
        .route("/api/v1/calls/token", post(call::request_call_token))
        .route("/api/v1/calls/history", get(call::list_call_history))
        .route("/api/v1/calls/livekit-webhook", post(call::livekit_webhook))
        .layer(RequestBodyLimitLayer::new(max_body));

    // Dedicated binary streaming upload route supporting medical/DICOM files up to 512 MiB
    let raw_upload_route = Router::new()
        .route(
            "/api/v1/media/{id}/upload-raw",
            put(media::upload_media_raw),
        )
        .layer(axum::extract::DefaultBodyLimit::max(512 * 1024 * 1024));

    standard_routes
        .merge(raw_upload_route)
        .layer(SetResponseHeaderLayer::overriding(
            header::X_CONTENT_TYPE_OPTIONS,
            HeaderValue::from_static("nosniff"),
        ))
        .layer(SetResponseHeaderLayer::overriding(
            header::X_FRAME_OPTIONS,
            HeaderValue::from_static("DENY"),
        ))
        .layer(middleware::from_fn(crate::logging::request_context_middleware))
        .with_state(state)
}
