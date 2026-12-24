-- BVDKKH Hospital Internal Messaging — My Document (Personal Cloud Storage & Folder Tree)
-- Default storage quota: 100 MiB (104,857,600 bytes) per user.

ALTER TABLE users
    ADD COLUMN IF NOT EXISTS storage_quota_bytes BIGINT NOT NULL DEFAULT 104857600
        CHECK (storage_quota_bytes >= 0);

CREATE TABLE IF NOT EXISTS personal_folders (
    id UUID PRIMARY KEY,
    owner_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    parent_id UUID REFERENCES personal_folders(id) ON DELETE CASCADE,
    name VARCHAR(200) NOT NULL,
    name_normalized VARCHAR(200) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_personal_folders_owner_parent
    ON personal_folders(owner_id, parent_id);
CREATE UNIQUE INDEX IF NOT EXISTS uq_personal_folders_root_name
    ON personal_folders(owner_id, LOWER(name))
    WHERE parent_id IS NULL;
CREATE UNIQUE INDEX IF NOT EXISTS uq_personal_folders_child_name
    ON personal_folders(owner_id, parent_id, LOWER(name))
    WHERE parent_id IS NOT NULL;

CREATE TABLE IF NOT EXISTS personal_documents (
    id UUID PRIMARY KEY,
    owner_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    folder_id UUID REFERENCES personal_folders(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    name_normalized VARCHAR(255) NOT NULL,
    mime_type VARCHAR(128) NOT NULL,
    size_bytes BIGINT NOT NULL CHECK (size_bytes > 0),
    sha256 CHAR(64) NOT NULL,
    object_key TEXT NOT NULL,
    scan_status VARCHAR(24) NOT NULL DEFAULT 'clean'
        CHECK (scan_status IN ('pending', 'clean', 'infected', 'error', 'skipped')),
    source_attachment_id UUID REFERENCES attachments(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_personal_documents_owner_folder
    ON personal_documents(owner_id, folder_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_personal_documents_owner_name_trgm
    ON personal_documents USING GIN (name_normalized gin_trgm_ops);
CREATE INDEX IF NOT EXISTS idx_personal_documents_object_key
    ON personal_documents(object_key);
