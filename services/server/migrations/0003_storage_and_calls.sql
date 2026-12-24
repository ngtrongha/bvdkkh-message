-- BVDKKH Hospital Internal Messaging — MinIO Object Keys for Avatars &
-- Extended Attachment Scan Statuses (skipped when optional ClamAV is offline)

ALTER TABLE users
    ADD COLUMN IF NOT EXISTS avatar_object_key TEXT,
    ADD COLUMN IF NOT EXISTS avatar_mime_type VARCHAR(64);

ALTER TABLE attachments
    DROP CONSTRAINT IF EXISTS attachments_scan_status_check;

ALTER TABLE attachments
    ADD CONSTRAINT attachments_scan_status_check
    CHECK (scan_status IN ('pending', 'clean', 'infected', 'error', 'skipped'));
