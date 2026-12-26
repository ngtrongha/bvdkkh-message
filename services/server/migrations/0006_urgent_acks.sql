-- BVDKKH Hospital Internal Messaging — Urgent Message Acknowledgements
-- Tracks which staff members have explicitly acknowledged `[KHẨN]` alerts.

CREATE TABLE IF NOT EXISTS message_acks (
    message_id UUID NOT NULL REFERENCES messages(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    acked_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (message_id, user_id)
);

CREATE INDEX IF NOT EXISTS idx_message_acks_msg ON message_acks(message_id, acked_at ASC);
