-- BVDKKH Hospital Internal Messaging & Calling Schema (PostgreSQL 17)
-- Security Level 1: Envelope Encryption (AES-256-GCM) + Audit Logs + Optional E2EE Rooms

CREATE EXTENSION IF NOT EXISTS pg_trgm;
CREATE EXTENSION IF NOT EXISTS unaccent;

-- 1. Organization hierarchy (Board -> Division -> Department -> Duty Team)
CREATE TABLE IF NOT EXISTS departments (
    id UUID PRIMARY KEY,
    parent_id UUID REFERENCES departments(id) ON DELETE SET NULL,
    code VARCHAR(64) NOT NULL UNIQUE,
    name VARCHAR(200) NOT NULL,
    sort_order INTEGER NOT NULL DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_departments_parent ON departments(parent_id);

-- 2. Staff accounts (Admin-provisioned only; no open signup or OAuth)
CREATE TABLE IF NOT EXISTS users (
    id UUID PRIMARY KEY,
    employee_code VARCHAR(64) NOT NULL UNIQUE,
    password_hash TEXT,
    full_name VARCHAR(200) NOT NULL,
    full_name_normalized VARCHAR(200) NOT NULL,
    title VARCHAR(160) NOT NULL DEFAULT '',
    department_id UUID NOT NULL REFERENCES departments(id),
    role VARCHAR(32) NOT NULL CHECK (role IN ('admin', 'department_head', 'doctor', 'nurse', 'staff')),
    status VARCHAR(32) NOT NULL CHECK (status IN ('pending_activation', 'active', 'suspended', 'deactivated')),
    totp_secret_enc BYTEA,
    totp_enabled BOOLEAN NOT NULL DEFAULT FALSE,
    must_change_password BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_users_department ON users(department_id);
CREATE INDEX IF NOT EXISTS idx_users_name_trgm ON users USING GIN (full_name_normalized gin_trgm_ops);

-- 3. One-time activation codes issued by IT Admin
CREATE TABLE IF NOT EXISTS activation_codes (
    id UUID PRIMARY KEY,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    code_hash VARCHAR(128) NOT NULL,
    expires_at TIMESTAMPTZ NOT NULL,
    used_at TIMESTAMPTZ,
    created_by UUID NOT NULL REFERENCES users(id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_activation_codes_user ON activation_codes(user_id);

-- 4. Bound devices & rotating refresh token families (supports remote wipe/revoke)
CREATE TABLE IF NOT EXISTS user_devices (
    device_id UUID NOT NULL,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    machine_name VARCHAR(200) NOT NULL,
    os_platform VARCHAR(64) NOT NULL,
    app_version VARCHAR(64) NOT NULL,
    refresh_token_hash VARCHAR(128) NOT NULL,
    token_family_id UUID NOT NULL,
    revoked_at TIMESTAMPTZ,
    last_seen_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (user_id, device_id)
);

CREATE INDEX IF NOT EXISTS idx_user_devices_family ON user_devices(token_family_id);

-- 5. Conversations & membership
CREATE TABLE IF NOT EXISTS conversations (
    id UUID PRIMARY KEY,
    type VARCHAR(32) NOT NULL CHECK (type IN ('direct', 'group', 'department', 'secret_e2ee')),
    title VARCHAR(250),
    department_id UUID REFERENCES departments(id) ON DELETE SET NULL,
    is_e2ee BOOLEAN NOT NULL DEFAULT FALSE,
    last_seq_id BIGINT NOT NULL DEFAULT 0,
    created_by UUID REFERENCES users(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS conversation_members (
    conversation_id UUID NOT NULL REFERENCES conversations(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    role VARCHAR(32) NOT NULL DEFAULT 'member' CHECK (role IN ('owner', 'admin', 'member')),
    last_read_seq_id BIGINT NOT NULL DEFAULT 0,
    muted_until TIMESTAMPTZ,
    pinned BOOLEAN NOT NULL DEFAULT FALSE,
    joined_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (conversation_id, user_id)
);

CREATE INDEX IF NOT EXISTS idx_conv_members_user ON conversation_members(user_id);

-- 6. Messages (envelope encrypted at rest + per-room seq_id for reliable offline sync)
CREATE TABLE IF NOT EXISTS messages (
    id UUID PRIMARY KEY,
    conversation_id UUID NOT NULL REFERENCES conversations(id) ON DELETE CASCADE,
    seq_id BIGINT NOT NULL,
    client_msg_id UUID NOT NULL,
    sender_id UUID NOT NULL REFERENCES users(id),
    kind VARCHAR(32) NOT NULL CHECK (kind IN ('text', 'image', 'file', 'voice', 'poll', 'call_log', 'urgent_alert', 'recalled')),
    body_ciphertext BYTEA NOT NULL,
    body_nonce BYTEA NOT NULL CHECK (octet_length(body_nonce) = 12),
    key_version SMALLINT NOT NULL DEFAULT 1,
    search_normalized TEXT,
    reply_to_id UUID REFERENCES messages(id) ON DELETE SET NULL,
    is_urgent BOOLEAN NOT NULL DEFAULT FALSE,
    recalled_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (conversation_id, seq_id),
    UNIQUE (sender_id, client_msg_id)
);

CREATE INDEX IF NOT EXISTS idx_messages_conv_seq_desc ON messages(conversation_id, seq_id DESC);
CREATE INDEX IF NOT EXISTS idx_messages_search_trgm ON messages USING GIN (search_normalized gin_trgm_ops)
    WHERE search_normalized IS NOT NULL;

CREATE TABLE IF NOT EXISTS message_reactions (
    message_id UUID NOT NULL REFERENCES messages(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    reaction VARCHAR(16) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (message_id, user_id, reaction)
);

-- 7. Attachments (SHA-256 deduplication + ClamAV offline scan tracking)
CREATE TABLE IF NOT EXISTS attachments (
    id UUID PRIMARY KEY,
    message_id UUID REFERENCES messages(id) ON DELETE SET NULL,
    uploader_id UUID NOT NULL REFERENCES users(id),
    original_filename VARCHAR(255) NOT NULL,
    mime_type VARCHAR(128) NOT NULL,
    size_bytes BIGINT NOT NULL CHECK (size_bytes >= 0),
    sha256 CHAR(64) NOT NULL,
    object_key TEXT NOT NULL,
    scan_status VARCHAR(24) NOT NULL DEFAULT 'pending' CHECK (scan_status IN ('pending', 'clean', 'infected', 'error')),
    scanned_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_attachments_sha256 ON attachments(sha256);

-- 8. Voice/Video Call history (synced via LiveKit webhook)
CREATE TABLE IF NOT EXISTS call_sessions (
    id UUID PRIMARY KEY,
    conversation_id UUID NOT NULL REFERENCES conversations(id) ON DELETE CASCADE,
    livekit_room_name VARCHAR(200) NOT NULL UNIQUE,
    initiator_id UUID NOT NULL REFERENCES users(id),
    media_type VARCHAR(16) NOT NULL CHECK (media_type IN ('audio', 'video')),
    status VARCHAR(24) NOT NULL CHECK (status IN ('ringing', 'active', 'ended', 'missed', 'declined')),
    started_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    ended_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS call_participants (
    call_session_id UUID NOT NULL REFERENCES call_sessions(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    joined_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    left_at TIMESTAMPTZ,
    PRIMARY KEY (call_session_id, user_id)
);

-- 9. Append-only Audit Logs
CREATE TABLE IF NOT EXISTS audit_logs (
    id UUID PRIMARY KEY,
    actor_user_id UUID REFERENCES users(id) ON DELETE SET NULL,
    actor_device_id UUID,
    actor_ip INET,
    action VARCHAR(128) NOT NULL,
    target_type VARCHAR(64) NOT NULL,
    target_id UUID,
    metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_audit_logs_actor_time ON audit_logs(actor_user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_audit_logs_action_time ON audit_logs(action, created_at DESC);
