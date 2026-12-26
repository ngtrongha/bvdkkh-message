use crate::org::{PresenceStatus, UserPresenceItem};
use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use uuid::Uuid;

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ConversationType {
    Direct,
    Group,
    Department,
    SecretE2ee,
}

impl ConversationType {
    pub fn as_str(&self) -> &'static str {
        match self {
            Self::Direct => "direct",
            Self::Group => "group",
            Self::Department => "department",
            Self::SecretE2ee => "secret_e2ee",
        }
    }

    pub fn from_db_str(raw: &str) -> Self {
        match raw {
            "group" => Self::Group,
            "department" => Self::Department,
            "secret_e2ee" => Self::SecretE2ee,
            _ => Self::Direct,
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum MessageKind {
    Text,
    Image,
    File,
    Voice,
    Poll,
    CallLog,
    UrgentAlert,
    Recalled,
}

impl MessageKind {
    pub fn as_str(&self) -> &'static str {
        match self {
            Self::Text => "text",
            Self::Image => "image",
            Self::File => "file",
            Self::Voice => "voice",
            Self::Poll => "poll",
            Self::CallLog => "call_log",
            Self::UrgentAlert => "urgent_alert",
            Self::Recalled => "recalled",
        }
    }

    pub fn from_db_str(raw: &str) -> Self {
        match raw {
            "image" => Self::Image,
            "file" => Self::File,
            "voice" => Self::Voice,
            "poll" => Self::Poll,
            "call_log" => Self::CallLog,
            "urgent_alert" => Self::UrgentAlert,
            "recalled" => Self::Recalled,
            _ => Self::Text,
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum DeliveryStatus {
    Queued,
    Sending,
    Sent,
    Delivered,
    Seen,
    Failed,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum CallSignalKind {
    OfferRing,
    Accept,
    Decline,
    Hangup,
    Busy,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct CreateConversationRequest {
    pub conv_type: ConversationType,
    pub title: Option<String>,
    pub member_ids: Vec<Uuid>,
    pub department_id: Option<Uuid>,
    pub is_e2ee: bool,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct AddConversationMembersRequest {
    pub member_ids: Vec<Uuid>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ConversationMemberDto {
    pub user_id: Uuid,
    pub employee_code: String,
    pub full_name: String,
    pub title: String,
    pub department_id: Uuid,
    pub role: crate::auth::UserRole,
    pub member_role: String,
    pub presence: PresenceStatus,
    pub avatar_version: i64,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ConversationSummaryDto {
    pub id: Uuid,
    pub conv_type: ConversationType,
    pub title: Option<String>,
    pub department_id: Option<Uuid>,
    pub is_e2ee: bool,
    pub last_seq_id: i64,
    pub last_message_preview: Option<String>,
    pub last_message_at: Option<DateTime<Utc>>,
    pub member_count: u32,
    #[serde(default)]
    pub peer_user_id: Option<Uuid>,
    #[serde(default)]
    pub unread_count: u32,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct SendMessageHttpRequest {
    pub client_msg_id: Uuid,
    pub kind: MessageKind,
    pub body: String,
    pub reply_to_id: Option<Uuid>,
    pub is_urgent: bool,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ReactionRequest {
    pub reaction: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct MessageReactionDto {
    pub message_id: Uuid,
    pub user_id: Uuid,
    pub reaction: String,
    pub added: bool,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct UrgentMessageAckDto {
    pub message_id: Uuid,
    pub user_id: Uuid,
    pub full_name: String,
    pub acked_at: DateTime<Utc>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct SyncRequest {
    pub conversation_id: Uuid,
    pub after_seq_id: i64,
    pub limit: u32,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct SyncMessageItem {
    pub id: Uuid,
    pub conversation_id: Uuid,
    pub seq_id: i64,
    pub client_msg_id: Uuid,
    pub sender_id: Uuid,
    pub sender_name: String,
    pub kind: MessageKind,
    pub body: String,
    pub reply_to_id: Option<Uuid>,
    pub is_urgent: bool,
    pub recalled_at: Option<DateTime<Utc>>,
    pub created_at: DateTime<Utc>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(tag = "event", content = "payload", rename_all = "snake_case")]
pub enum ClientWsEvent {
    Heartbeat,
    SendMessage {
        conversation_id: Uuid,
        client_msg_id: Uuid,
        kind: MessageKind,
        body: String,
        reply_to_id: Option<Uuid>,
        is_urgent: bool,
    },
    AckRead {
        conversation_id: Uuid,
        last_read_seq_id: i64,
    },
    Typing {
        conversation_id: Uuid,
        is_typing: bool,
    },
    SyncConversation(SyncRequest),
    CallSignal {
        conversation_id: Uuid,
        call_id: Uuid,
        media_type: String,
        signal: CallSignalKind,
    },
    SetPresence {
        presence: PresenceStatus,
    },
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(tag = "event", content = "payload", rename_all = "snake_case")]
pub enum ServerWsEvent {
    HeartbeatAck {
        server_time: DateTime<Utc>,
    },
    MessageAck {
        client_msg_id: Uuid,
        server_msg_id: Uuid,
        conversation_id: Uuid,
        seq_id: i64,
        created_at: DateTime<Utc>,
    },
    NewMessage(SyncMessageItem),
    MessageRecalled {
        conversation_id: Uuid,
        message_id: Uuid,
        recalled_at: DateTime<Utc>,
    },
    ReactionUpdated {
        conversation_id: Uuid,
        message_id: Uuid,
        user_id: Uuid,
        reaction: String,
        added: bool,
    },
    UrgentMessageAcked {
        conversation_id: Uuid,
        message_id: Uuid,
        user_id: Uuid,
        full_name: String,
        acked_at: DateTime<Utc>,
    },
    ReadReceipt {
        conversation_id: Uuid,
        user_id: Uuid,
        last_read_seq_id: i64,
    },
    TypingIndicator {
        conversation_id: Uuid,
        user_id: Uuid,
        is_typing: bool,
    },
    PresenceUpdate {
        user_id: Uuid,
        presence: PresenceStatus,
    },
    PresenceSnapshot {
        statuses: Vec<UserPresenceItem>,
    },
    AvatarUpdated {
        user_id: Uuid,
        avatar_version: i64,
    },
    CallSignalEvent {
        conversation_id: Uuid,
        call_id: Uuid,
        from_user_id: Uuid,
        from_name: String,
        media_type: String,
        signal: CallSignalKind,
    },
    ForceLogout {
        reason: String,
    },
    SyncBatch {
        conversation_id: Uuid,
        items: Vec<SyncMessageItem>,
        has_more: bool,
    },
    Error {
        code: String,
        message: String,
    },
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn ws_event_round_trip_serialization() {
        let conv_id = Uuid::now_v7();
        let client_msg_id = Uuid::now_v7();
        let event = ClientWsEvent::SendMessage {
            conversation_id: conv_id,
            client_msg_id,
            kind: MessageKind::UrgentAlert,
            body: "Hội chẩn cấp cứu phòng 302".to_string(),
            reply_to_id: None,
            is_urgent: true,
        };

        let json = serde_json::to_string(&event).expect("serialize client ws event");
        let decoded: ClientWsEvent =
            serde_json::from_str(&json).expect("deserialize client ws event");

        match decoded {
            ClientWsEvent::SendMessage {
                conversation_id,
                client_msg_id: msg_id,
                kind,
                is_urgent,
                ..
            } => {
                assert_eq!(conversation_id, conv_id);
                assert_eq!(msg_id, client_msg_id);
                assert_eq!(kind, MessageKind::UrgentAlert);
                assert!(is_urgent);
            }
            other => panic!("unexpected variant: {other:?}"),
        }
    }

    #[test]
    fn call_signal_and_force_logout_round_trip() {
        let conv_id = Uuid::now_v7();
        let call_id = Uuid::now_v7();
        let client_sig = ClientWsEvent::CallSignal {
            conversation_id: conv_id,
            call_id,
            media_type: "video".to_string(),
            signal: CallSignalKind::OfferRing,
        };
        let encoded = serde_json::to_string(&client_sig).expect("encode call signal");
        let decoded: ClientWsEvent = serde_json::from_str(&encoded).expect("decode call signal");
        assert!(matches!(
            decoded,
            ClientWsEvent::CallSignal {
                signal: CallSignalKind::OfferRing,
                ..
            }
        ));

        let logout = ServerWsEvent::ForceLogout {
            reason: "session_revoked_by_admin".to_string(),
        };
        let logout_json = serde_json::to_string(&logout).expect("encode force logout");
        let decoded_logout: ServerWsEvent =
            serde_json::from_str(&logout_json).expect("decode force logout");
        assert!(matches!(decoded_logout, ServerWsEvent::ForceLogout { .. }));
    }

    #[test]
    fn presence_and_avatar_events_round_trip() {
        let uid = Uuid::now_v7();
        let set_pres = ClientWsEvent::SetPresence {
            presence: PresenceStatus::OnDuty,
        };
        let encoded = serde_json::to_string(&set_pres).expect("encode set_presence");
        let decoded: ClientWsEvent = serde_json::from_str(&encoded).expect("decode set_presence");
        assert!(matches!(
            decoded,
            ClientWsEvent::SetPresence {
                presence: PresenceStatus::OnDuty
            }
        ));

        let snap = ServerWsEvent::PresenceSnapshot {
            statuses: vec![UserPresenceItem {
                user_id: uid,
                presence: PresenceStatus::Busy,
            }],
        };
        let snap_json = serde_json::to_string(&snap).expect("encode snapshot");
        let decoded_snap: ServerWsEvent = serde_json::from_str(&snap_json).expect("decode snap");
        assert!(matches!(decoded_snap, ServerWsEvent::PresenceSnapshot { .. }));

        let av = ServerWsEvent::AvatarUpdated {
            user_id: uid,
            avatar_version: 3,
        };
        let av_json = serde_json::to_string(&av).expect("encode avatar");
        let decoded_av: ServerWsEvent = serde_json::from_str(&av_json).expect("decode avatar");
        assert!(matches!(
            decoded_av,
            ServerWsEvent::AvatarUpdated {
                avatar_version: 3,
                ..
            }
        ));
    }

    #[test]
    fn server_event_round_trip() {
        let event = ServerWsEvent::Error {
            code: "unauthorized".to_string(),
            message: "Token expired".to_string(),
        };
        let json = serde_json::to_string(&event).expect("serialize server ws event");
        let decoded: ServerWsEvent =
            serde_json::from_str(&json).expect("deserialize server ws event");
        match decoded {
            ServerWsEvent::Error { code, message } => {
                assert_eq!(code, "unauthorized");
                assert_eq!(message, "Token expired");
            }
            other => panic!("unexpected variant: {other:?}"),
        }
    }
}
