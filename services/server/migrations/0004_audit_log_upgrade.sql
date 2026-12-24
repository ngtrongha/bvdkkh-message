-- BVDKKH Hospital Internal Messaging — Healthcare Security Level 1 Audit Log Upgrade
-- Adds append-only enforcement triggers, tamper-evident SHA-256 hash chain,
-- request correlation (request_id, user_agent), classification (category/severity/outcome),
-- and query indexes for fast filtered search & compliance reporting.

ALTER TABLE audit_logs
    ADD COLUMN IF NOT EXISTS seq_no BIGINT,
    ADD COLUMN IF NOT EXISTS category VARCHAR(32) NOT NULL DEFAULT 'system',
    ADD COLUMN IF NOT EXISTS severity VARCHAR(16) NOT NULL DEFAULT 'info'
        CHECK (severity IN ('info', 'warning', 'critical')),
    ADD COLUMN IF NOT EXISTS outcome VARCHAR(16) NOT NULL DEFAULT 'success'
        CHECK (outcome IN ('success', 'failure', 'denied')),
    ADD COLUMN IF NOT EXISTS user_agent VARCHAR(256),
    ADD COLUMN IF NOT EXISTS request_id VARCHAR(64),
    ADD COLUMN IF NOT EXISTS chain_version SMALLINT NOT NULL DEFAULT 1
        CHECK (chain_version IN (0, 1)),
    ADD COLUMN IF NOT EXISTS prev_hash CHAR(64) NOT NULL DEFAULT repeat('0', 64),
    ADD COLUMN IF NOT EXISTS entry_hash CHAR(64) NOT NULL DEFAULT '';

-- Backfill any pre-existing legacy rows before installing the append-only trigger.
WITH ordered AS (
    SELECT id, ROW_NUMBER() OVER (ORDER BY created_at ASC, id ASC) AS rn
    FROM audit_logs
    WHERE seq_no IS NULL
)
UPDATE audit_logs a
SET
    seq_no = ordered.rn,
    chain_version = 0,
    prev_hash = repeat('0', 64),
    entry_hash = repeat('0', 64),
    category = CASE split_part(a.action, '.', 1)
        WHEN 'auth' THEN 'auth'
        WHEN 'admin' THEN 'admin'
        WHEN 'user' THEN 'user'
        WHEN 'chat' THEN 'chat'
        WHEN 'media' THEN 'media'
        WHEN 'call' THEN 'call'
        WHEN 'security' THEN 'security'
        ELSE 'system'
    END
FROM ordered
WHERE a.id = ordered.id;

ALTER TABLE audit_logs
    ALTER COLUMN seq_no SET NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS idx_audit_logs_seq_no ON audit_logs(seq_no);
CREATE INDEX IF NOT EXISTS idx_audit_logs_created_desc ON audit_logs(created_at DESC, id DESC);
CREATE INDEX IF NOT EXISTS idx_audit_logs_category_time ON audit_logs(category, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_audit_logs_severity_time ON audit_logs(severity, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_audit_logs_outcome_time ON audit_logs(outcome, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_audit_logs_request_id ON audit_logs(request_id) WHERE request_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_audit_logs_target ON audit_logs(target_type, target_id, created_at DESC);

CREATE OR REPLACE FUNCTION enforce_audit_logs_append_only()
RETURNS TRIGGER AS $$
BEGIN
    IF TG_OP IN ('UPDATE', 'DELETE') THEN
        RAISE EXCEPTION 'audit_logs is append-only: % is prohibited', TG_OP;
    END IF;

    IF TG_OP = 'INSERT' THEN
        IF NEW.chain_version <> 1
            OR NEW.seq_no <= 0
            OR length(trim(NEW.prev_hash)) <> 64
            OR length(trim(NEW.entry_hash)) <> 64 THEN
            RAISE EXCEPTION 'audit_logs insert rejected: invalid chain metadata';
        END IF;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION enforce_audit_logs_no_truncate()
RETURNS TRIGGER AS $$
BEGIN
    RAISE EXCEPTION 'audit_logs is append-only: TRUNCATE is prohibited';
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_audit_logs_append_only ON audit_logs;
CREATE TRIGGER trg_audit_logs_append_only
    BEFORE INSERT OR UPDATE OR DELETE ON audit_logs
    FOR EACH ROW
    EXECUTE FUNCTION enforce_audit_logs_append_only();

DROP TRIGGER IF EXISTS trg_audit_logs_no_truncate ON audit_logs;
CREATE TRIGGER trg_audit_logs_no_truncate
    BEFORE TRUNCATE ON audit_logs
    FOR EACH STATEMENT
    EXECUTE FUNCTION enforce_audit_logs_no_truncate();
