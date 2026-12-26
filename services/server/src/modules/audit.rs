use crate::error::AppError;
use crate::logging::current_request_context;
use crate::security::sha256_hex;
use crate::store::DataStore;
use chrono::{DateTime, Utc};
use shared_protocol::auth::{
    AuditCategory, AuditChainVerifyResponse, AuditLogDto, AuditLogPageResponse,
    AuditLogSummaryDto, AuditOutcome, AuditSeverity,
};
use sqlx::{Postgres, QueryBuilder, Row};
use uuid::Uuid;

pub const GENESIS_HASH: &str = "0000000000000000000000000000000000000000000000000000000000000000";

#[derive(Debug, Clone, Default)]
pub struct AuditQueryFilter {
    pub q: Option<String>,
    pub action: Option<String>,
    pub category: Option<AuditCategory>,
    pub severity: Option<AuditSeverity>,
    pub outcome: Option<AuditOutcome>,
    pub actor_user_id: Option<Uuid>,
    pub target_type: Option<String>,
    pub from: Option<DateTime<Utc>>,
    pub to: Option<DateTime<Utc>>,
    pub limit: usize,
    pub offset: usize,
}

impl AuditQueryFilter {
    pub fn normalized_limit(&self, default_limit: usize, max_limit: usize) -> usize {
        let raw = if self.limit == 0 {
            default_limit
        } else {
            self.limit
        };
        raw.clamp(1, max_limit)
    }
}

pub fn now_truncated_millis() -> DateTime<Utc> {
    let ms = Utc::now().timestamp_millis();
    DateTime::from_timestamp_millis(ms).unwrap_or_else(Utc::now)
}

pub fn canonicalize_metadata(value: &serde_json::Value) -> String {
    serde_json::to_string(value).unwrap_or_else(|_| "{}".to_string())
}

pub fn canonicalize_metadata_str(raw: &str) -> String {
    match serde_json::from_str::<serde_json::Value>(raw) {
        Ok(val) => canonicalize_metadata(&val),
        Err(_) => raw.to_string(),
    }
}

#[allow(clippy::too_many_arguments)]
pub fn compute_audit_entry_hash(
    seq_no: i64,
    prev_hash: &str,
    id: Uuid,
    created_at: DateTime<Utc>,
    actor_user_id: Option<Uuid>,
    actor_device_id: Option<Uuid>,
    actor_ip: Option<&str>,
    action: &str,
    category: AuditCategory,
    severity: AuditSeverity,
    outcome: AuditOutcome,
    target_type: &str,
    target_id: Option<Uuid>,
    request_id: Option<&str>,
    canonical_metadata: &str,
) -> String {
    let payload = format!(
        "v1|{}|{}|{}|{}|{}|{}|{}|{}|{}|{}|{}|{}|{}|{}|{}",
        seq_no,
        prev_hash.trim(),
        id,
        created_at.timestamp_millis(),
        actor_user_id.map(|v| v.to_string()).unwrap_or_default(),
        actor_device_id.map(|v| v.to_string()).unwrap_or_default(),
        actor_ip.unwrap_or_default(),
        action,
        category.as_str(),
        severity.as_str(),
        outcome.as_str(),
        target_type,
        target_id.map(|v| v.to_string()).unwrap_or_default(),
        request_id.unwrap_or_default(),
        canonical_metadata,
    );
    sha256_hex(payload.as_bytes())
}

pub fn default_severity_and_outcome(action: &str) -> (AuditSeverity, AuditOutcome) {
    match action {
        "media.malware_blocked" | "auth.refresh_reuse_detected" => {
            (AuditSeverity::Critical, AuditOutcome::Denied)
        }
        "auth.rate_limited" | "security.permission_denied" | "media.upload_blocked"
        | "media.download_denied" => (AuditSeverity::Warning, AuditOutcome::Denied),
        a if a.ends_with("_failed") => (AuditSeverity::Warning, AuditOutcome::Failure),
        "admin.revoke_sessions" | "admin.reset_activation_code" | "admin.export_audit_logs" => {
            (AuditSeverity::Warning, AuditOutcome::Success)
        }
        a if a.starts_with("admin.delete_") => (AuditSeverity::Warning, AuditOutcome::Success),
        _ => (AuditSeverity::Info, AuditOutcome::Success),
    }
}

pub async fn record_audit_event(
    store: &DataStore,
    actor_user_id: Option<Uuid>,
    actor_device_id: Option<Uuid>,
    action: &str,
    target_type: &str,
    target_id: Option<Uuid>,
    metadata: serde_json::Value,
) -> Result<(), AppError> {
    let category = AuditCategory::infer_from_action(action);
    let (severity, outcome) = default_severity_and_outcome(action);
    record_audit_event_ex(
        store,
        actor_user_id,
        actor_device_id,
        action,
        category,
        severity,
        outcome,
        target_type,
        target_id,
        metadata,
    )
    .await
}

#[allow(clippy::too_many_arguments)]
pub async fn record_security_event(
    store: &DataStore,
    actor_user_id: Option<Uuid>,
    actor_device_id: Option<Uuid>,
    action: &str,
    severity: AuditSeverity,
    outcome: AuditOutcome,
    target_type: &str,
    target_id: Option<Uuid>,
    metadata: serde_json::Value,
) -> Result<(), AppError> {
    let category = AuditCategory::infer_from_action(action);
    record_audit_event_ex(
        store,
        actor_user_id,
        actor_device_id,
        action,
        category,
        severity,
        outcome,
        target_type,
        target_id,
        metadata,
    )
    .await
}

#[allow(clippy::too_many_arguments)]
pub async fn record_audit_event_ex(
    store: &DataStore,
    actor_user_id: Option<Uuid>,
    actor_device_id: Option<Uuid>,
    action: &str,
    category: AuditCategory,
    severity: AuditSeverity,
    outcome: AuditOutcome,
    target_type: &str,
    target_id: Option<Uuid>,
    metadata: serde_json::Value,
) -> Result<(), AppError> {
    let id = Uuid::now_v7();
    let created_at = now_truncated_millis();
    let req_ctx = current_request_context();
    let actor_ip = req_ctx.as_ref().and_then(|c| c.client_ip.clone());
    let user_agent = req_ctx.as_ref().and_then(|c| c.user_agent.clone());
    let request_id = req_ctx.as_ref().map(|c| c.request_id.clone());
    let metadata_json = canonicalize_metadata(&metadata);

    match severity {
        AuditSeverity::Critical => tracing::error!(
            audit_id = %id,
            actor_user_id = ?actor_user_id,
            actor_device_id = ?actor_device_id,
            actor_ip = ?actor_ip,
            request_id = ?request_id,
            category = category.as_str(),
            severity = severity.as_str(),
            outcome = outcome.as_str(),
            action,
            target_type,
            target_id = ?target_id,
            metadata = %metadata_json,
            "audit_event"
        ),
        AuditSeverity::Warning => tracing::warn!(
            audit_id = %id,
            actor_user_id = ?actor_user_id,
            actor_device_id = ?actor_device_id,
            actor_ip = ?actor_ip,
            request_id = ?request_id,
            category = category.as_str(),
            severity = severity.as_str(),
            outcome = outcome.as_str(),
            action,
            target_type,
            target_id = ?target_id,
            metadata = %metadata_json,
            "audit_event"
        ),
        AuditSeverity::Info => tracing::info!(
            audit_id = %id,
            actor_user_id = ?actor_user_id,
            actor_device_id = ?actor_device_id,
            actor_ip = ?actor_ip,
            request_id = ?request_id,
            category = category.as_str(),
            severity = severity.as_str(),
            outcome = outcome.as_str(),
            action,
            target_type,
            target_id = ?target_id,
            metadata = %metadata_json,
            "audit_event"
        ),
    }

    let result: Result<(), AppError> = match store {
        DataStore::Postgres(pool) => {
            let mut tx = pool
                .begin()
                .await
                .map_err(|e| AppError::Internal(format!("begin audit tx failed: {e}")))?;

            sqlx::query("SELECT pg_advisory_xact_lock(hashtext('bvdkkh_audit_log_chain'))")
                .execute(&mut *tx)
                .await
                .map_err(|e| AppError::Internal(format!("audit chain lock failed: {e}")))?;

            let prev_row = sqlx::query(
                r#"
                SELECT seq_no, trim(entry_hash) AS entry_hash, chain_version
                FROM audit_logs
                ORDER BY seq_no DESC
                LIMIT 1
                "#,
            )
            .fetch_optional(&mut *tx)
            .await
            .map_err(|e| AppError::Internal(format!("read latest audit hash failed: {e}")))?;

            let (seq_no, prev_hash) = match prev_row {
                Some(row) => {
                    let prev_seq: i64 = row.get("seq_no");
                    let prev_ver: i16 = row.get("chain_version");
                    let prev_entry_hash: String = row.get("entry_hash");
                    let link = if prev_ver == 1 && prev_entry_hash.len() == 64 {
                        prev_entry_hash
                    } else {
                        GENESIS_HASH.to_string()
                    };
                    (prev_seq + 1, link)
                }
                None => (1, GENESIS_HASH.to_string()),
            };

            let entry_hash = compute_audit_entry_hash(
                seq_no,
                &prev_hash,
                id,
                created_at,
                actor_user_id,
                actor_device_id,
                actor_ip.as_deref(),
                action,
                category,
                severity,
                outcome,
                target_type,
                target_id,
                request_id.as_deref(),
                &metadata_json,
            );

            sqlx::query(
                r#"
                INSERT INTO audit_logs (
                    id, seq_no, actor_user_id, actor_device_id, actor_ip, user_agent, request_id,
                    category, severity, outcome, action, target_type, target_id,
                    metadata, chain_version, prev_hash, entry_hash, created_at
                )
                VALUES (
                    $1, $2, $3, $4, $5::inet, $6, $7,
                    $8, $9, $10, $11, $12, $13,
                    $14, 1, $15, $16, $17
                )
                "#,
            )
            .bind(id)
            .bind(seq_no)
            .bind(actor_user_id)
            .bind(actor_device_id)
            .bind(actor_ip.as_deref())
            .bind(user_agent.as_deref())
            .bind(request_id.as_deref())
            .bind(category.as_str())
            .bind(severity.as_str())
            .bind(outcome.as_str())
            .bind(action)
            .bind(target_type)
            .bind(target_id)
            .bind(&metadata)
            .bind(&prev_hash)
            .bind(&entry_hash)
            .bind(created_at)
            .execute(&mut *tx)
            .await
            .map_err(|e| AppError::Internal(format!("failed to persist audit log: {e}")))?;

            tx.commit()
                .await
                .map_err(|e| AppError::Internal(format!("commit audit tx failed: {e}")))?;
            Ok(())
        }
        DataStore::Memory(mem) => {
            mem.record_audit_chained(
                id,
                created_at,
                actor_user_id,
                actor_device_id,
                actor_ip,
                user_agent,
                request_id,
                category,
                severity,
                outcome,
                action,
                target_type,
                target_id,
                metadata_json,
            )
            .await;
            Ok(())
        }
    };

    if let Err(ref err) = result {
        tracing::error!(error = %err, action, target_type, "failed to persist audit log");
    }

    result
}

fn push_audit_filters<'a>(qb: &mut QueryBuilder<'a, Postgres>, filter: &'a AuditQueryFilter) {
    qb.push(" WHERE 1=1");
    if let Some(cat) = filter.category {
        qb.push(" AND a.category = ").push_bind(cat.as_str());
    }
    if let Some(sev) = filter.severity {
        qb.push(" AND a.severity = ").push_bind(sev.as_str());
    }
    if let Some(out) = filter.outcome {
        qb.push(" AND a.outcome = ").push_bind(out.as_str());
    }
    if let Some(uid) = filter.actor_user_id {
        qb.push(" AND a.actor_user_id = ").push_bind(uid);
    }
    if let Some(action) = filter.action.as_deref().map(str::trim).filter(|s| !s.is_empty()) {
        let pattern = format!("%{}%", action.to_lowercase());
        qb.push(" AND lower(a.action) LIKE ").push_bind(pattern);
    }
    if let Some(target_type) = filter
        .target_type
        .as_deref()
        .map(str::trim)
        .filter(|s| !s.is_empty())
    {
        qb.push(" AND a.target_type = ").push_bind(target_type);
    }
    if let Some(from) = filter.from {
        qb.push(" AND a.created_at >= ").push_bind(from);
    }
    if let Some(to) = filter.to {
        qb.push(" AND a.created_at <= ").push_bind(to);
    }
    if let Some(q) = filter.q.as_deref().map(str::trim).filter(|s| !s.is_empty()) {
        let pattern = format!("%{}%", q.to_lowercase());
        qb.push(" AND (lower(a.action) LIKE ")
            .push_bind(pattern.clone())
            .push(" OR lower(a.target_type) LIKE ")
            .push_bind(pattern.clone())
            .push(" OR lower(a.metadata::text) LIKE ")
            .push_bind(pattern.clone())
            .push(" OR lower(COALESCE(a.request_id, '')) LIKE ")
            .push_bind(pattern.clone())
            .push(" OR lower(COALESCE(host(a.actor_ip), '')) LIKE ")
            .push_bind(pattern.clone())
            .push(" OR lower(COALESCE(u.employee_code, '')) LIKE ")
            .push_bind(pattern.clone())
            .push(" OR lower(COALESCE(u.full_name, '')) LIKE ")
            .push_bind(pattern)
            .push(")");
    }
}

pub async fn query_audit_logs(
    store: &DataStore,
    filter: &AuditQueryFilter,
) -> Result<AuditLogPageResponse, AppError> {
    let limit = filter.normalized_limit(50, 5000);
    let offset = filter.offset;

    match store {
        DataStore::Memory(mem) => Ok(mem.query_audit_logs(filter, limit, offset).await),
        DataStore::Postgres(pool) => {
            let mut count_qb = QueryBuilder::<Postgres>::new(
                "SELECT COUNT(*) FROM audit_logs a LEFT JOIN users u ON u.id = a.actor_user_id",
            );
            push_audit_filters(&mut count_qb, filter);
            let total: i64 = count_qb
                .build_query_scalar()
                .fetch_one(pool)
                .await
                .map_err(|e| AppError::Internal(format!("count audit logs failed: {e}")))?;

            let mut list_qb = QueryBuilder::<Postgres>::new(
                r#"
                SELECT
                    a.id, a.seq_no, a.actor_user_id,
                    u.employee_code AS actor_employee_code,
                    u.full_name AS actor_full_name,
                    a.actor_device_id,
                    host(a.actor_ip) AS actor_ip,
                    a.user_agent, a.request_id,
                    a.category, a.severity, a.outcome,
                    a.action, a.target_type, a.target_id,
                    a.metadata::text AS metadata_json,
                    trim(a.prev_hash) AS prev_hash,
                    trim(a.entry_hash) AS entry_hash,
                    a.created_at
                FROM audit_logs a
                LEFT JOIN users u ON u.id = a.actor_user_id
                "#,
            );
            push_audit_filters(&mut list_qb, filter);
            list_qb
                .push(" ORDER BY a.seq_no DESC LIMIT ")
                .push_bind(limit as i64)
                .push(" OFFSET ")
                .push_bind(offset as i64);

            let rows = list_qb
                .build()
                .fetch_all(pool)
                .await
                .map_err(|e| AppError::Internal(format!("list audit logs failed: {e}")))?;

            let items: Vec<AuditLogDto> = rows
                .into_iter()
                .map(|r| AuditLogDto {
                    id: r.get("id"),
                    seq_no: r.get("seq_no"),
                    actor_user_id: r.get("actor_user_id"),
                    actor_employee_code: r.get("actor_employee_code"),
                    actor_full_name: r.get("actor_full_name"),
                    actor_device_id: r.get("actor_device_id"),
                    actor_ip: r.get("actor_ip"),
                    user_agent: r.get("user_agent"),
                    request_id: r.get("request_id"),
                    category: AuditCategory::from_db_str(&r.get::<String, _>("category")),
                    severity: AuditSeverity::from_db_str(&r.get::<String, _>("severity")),
                    outcome: AuditOutcome::from_db_str(&r.get::<String, _>("outcome")),
                    action: r.get("action"),
                    target_type: r.get("target_type"),
                    target_id: r.get("target_id"),
                    metadata_json: r.get("metadata_json"),
                    prev_hash: r.get("prev_hash"),
                    entry_hash: r.get("entry_hash"),
                    created_at: r.get("created_at"),
                })
                .collect();

            let summary_row = sqlx::query(
                r#"
                SELECT
                    COUNT(*)::bigint AS total_24h,
                    COUNT(*) FILTER (WHERE severity = 'critical')::bigint AS critical_24h,
                    COUNT(*) FILTER (WHERE severity = 'warning')::bigint AS warning_24h,
                    COUNT(*) FILTER (WHERE outcome IN ('failure', 'denied'))::bigint AS failure_24h
                FROM audit_logs
                WHERE created_at >= NOW() - INTERVAL '24 hours'
                "#,
            )
            .fetch_one(pool)
            .await
            .map_err(|e| AppError::Internal(format!("audit summary failed: {e}")))?;

            let summary = AuditLogSummaryDto {
                total_24h: summary_row.get("total_24h"),
                critical_24h: summary_row.get("critical_24h"),
                warning_24h: summary_row.get("warning_24h"),
                failure_24h: summary_row.get("failure_24h"),
            };

            let has_more = (offset as i64 + items.len() as i64) < total;
            Ok(AuditLogPageResponse {
                items,
                total,
                limit,
                offset,
                has_more,
                summary,
            })
        }
    }
}

pub async fn verify_audit_chain(store: &DataStore) -> Result<AuditChainVerifyResponse, AppError> {
    match store {
        DataStore::Memory(mem) => Ok(mem.verify_audit_chain().await),
        DataStore::Postgres(pool) => {
            let legacy_count: i64 =
                sqlx::query_scalar("SELECT COUNT(*) FROM audit_logs WHERE chain_version = 0")
                    .fetch_one(pool)
                    .await
                    .map_err(|e| AppError::Internal(format!("count legacy audit logs failed: {e}")))?;

            let mut expected_prev = GENESIS_HASH.to_string();
            let mut expected_seq: Option<i64> = None;
            let mut checked_count = 0i64;
            let mut latest_seq = 0i64;
            let mut latest_hash: Option<String> = None;
            let mut cursor_seq = 0i64;
            const PAGE_SIZE: i64 = 1000;

            loop {
                let rows = sqlx::query(
                    r#"
                    SELECT
                        id, seq_no, actor_user_id, actor_device_id,
                        host(actor_ip) AS actor_ip, request_id,
                        category, severity, outcome, action, target_type, target_id,
                        metadata::text AS metadata_json,
                        trim(prev_hash) AS prev_hash,
                        trim(entry_hash) AS entry_hash,
                        created_at
                    FROM audit_logs
                    WHERE chain_version = 1 AND seq_no > $1
                    ORDER BY seq_no ASC
                    LIMIT $2
                    "#,
                )
                .bind(cursor_seq)
                .bind(PAGE_SIZE)
                .fetch_all(pool)
                .await
                .map_err(|e| AppError::Internal(format!("read audit chain failed: {e}")))?;

                if rows.is_empty() {
                    break;
                }
                let batch_len = rows.len() as i64;

                for r in rows {
                    let id: Uuid = r.get("id");
                    let seq_no: i64 = r.get("seq_no");
                    cursor_seq = seq_no;
                    let actor_user_id: Option<Uuid> = r.get("actor_user_id");
                    let actor_device_id: Option<Uuid> = r.get("actor_device_id");
                    let actor_ip: Option<String> = r.get("actor_ip");
                    let request_id: Option<String> = r.get("request_id");
                    let category = AuditCategory::from_db_str(&r.get::<String, _>("category"));
                    let severity = AuditSeverity::from_db_str(&r.get::<String, _>("severity"));
                    let outcome = AuditOutcome::from_db_str(&r.get::<String, _>("outcome"));
                    let action: String = r.get("action");
                    let target_type: String = r.get("target_type");
                    let target_id: Option<Uuid> = r.get("target_id");
                    let metadata_raw: String = r.get("metadata_json");
                    let prev_hash: String = r.get("prev_hash");
                    let entry_hash: String = r.get("entry_hash");
                    let created_at: DateTime<Utc> = r.get("created_at");

                    if let Some(exp_seq) = expected_seq
                        && seq_no != exp_seq
                    {
                        return Ok(AuditChainVerifyResponse {
                            valid: false,
                            checked_count,
                            legacy_count,
                            first_broken_seq: Some(seq_no),
                            first_broken_id: Some(id),
                            latest_seq,
                            latest_hash,
                            message: format!(
                                "Phát hiện đứt gãy số thứ tự audit log tại seq #{seq_no} (kỳ vọng #{exp_seq})"
                            ),
                        });
                    }

                    if prev_hash != expected_prev {
                        return Ok(AuditChainVerifyResponse {
                            valid: false,
                            checked_count,
                            legacy_count,
                            first_broken_seq: Some(seq_no),
                            first_broken_id: Some(id),
                            latest_seq,
                            latest_hash,
                            message: format!(
                                "Liên kết prev_hash không khớp tại seq #{seq_no}"
                            ),
                        });
                    }

                    let canonical_meta = canonicalize_metadata_str(&metadata_raw);
                    let computed = compute_audit_entry_hash(
                        seq_no,
                        &prev_hash,
                        id,
                        created_at,
                        actor_user_id,
                        actor_device_id,
                        actor_ip.as_deref(),
                        &action,
                        category,
                        severity,
                        outcome,
                        &target_type,
                        target_id,
                        request_id.as_deref(),
                        &canonical_meta,
                    );

                    if computed != entry_hash {
                        return Ok(AuditChainVerifyResponse {
                            valid: false,
                            checked_count,
                            legacy_count,
                            first_broken_seq: Some(seq_no),
                            first_broken_id: Some(id),
                            latest_seq,
                            latest_hash,
                            message: format!(
                                "Dữ liệu bị thay đổi hoặc hash không hợp lệ tại seq #{seq_no}"
                            ),
                        });
                    }

                    expected_prev = entry_hash.clone();
                    expected_seq = Some(seq_no + 1);
                    checked_count += 1;
                    latest_seq = seq_no;
                    latest_hash = Some(entry_hash);
                }

                if batch_len < PAGE_SIZE {
                    break;
                }
            }

            Ok(AuditChainVerifyResponse {
                valid: true,
                checked_count,
                legacy_count,
                first_broken_seq: None,
                first_broken_id: None,
                latest_seq,
                latest_hash,
                message: if checked_count == 0 {
                    "Chưa có bản ghi chuỗi hash v1 nào để kiểm tra.".to_string()
                } else {
                    format!("Chuỗi băm SHA-256 toàn vẹn ({checked_count} bản ghi).")
                },
            })
        }
    }
}

fn escape_csv_cell(raw: &str) -> String {
    let neutralized = if raw.starts_with(['=', '+', '-', '@', '\t', '\r']) {
        format!("'{raw}")
    } else {
        raw.to_string()
    };
    let escaped = neutralized.replace('"', "\"\"");
    format!("\"{escaped}\"")
}

pub fn render_audit_logs_csv(logs: &[AuditLogDto]) -> String {
    let mut out = String::from("\u{FEFF}");
    out.push_str(
        "seq_no,created_at,severity,outcome,category,action,actor_employee_code,actor_full_name,actor_user_id,actor_device_id,actor_ip,request_id,target_type,target_id,user_agent,metadata_json,prev_hash,entry_hash\r\n",
    );
    for entry in logs {
        let cells = [
            entry.seq_no.to_string(),
            entry.created_at.to_rfc3339(),
            entry.severity.as_str().to_string(),
            entry.outcome.as_str().to_string(),
            entry.category.as_str().to_string(),
            entry.action.clone(),
            entry.actor_employee_code.clone().unwrap_or_default(),
            entry.actor_full_name.clone().unwrap_or_default(),
            entry
                .actor_user_id
                .map(|v| v.to_string())
                .unwrap_or_default(),
            entry
                .actor_device_id
                .map(|v| v.to_string())
                .unwrap_or_default(),
            entry.actor_ip.clone().unwrap_or_default(),
            entry.request_id.clone().unwrap_or_default(),
            entry.target_type.clone(),
            entry.target_id.map(|v| v.to_string()).unwrap_or_default(),
            entry.user_agent.clone().unwrap_or_default(),
            entry.metadata_json.clone(),
            entry.prev_hash.clone(),
            entry.entry_hash.clone(),
        ];
        let line = cells
            .iter()
            .map(|c| escape_csv_cell(c))
            .collect::<Vec<_>>()
            .join(",");
        out.push_str(&line);
        out.push_str("\r\n");
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn csv_neutralizes_formulas_and_includes_utf8_bom() {
        let entry = AuditLogDto {
            id: Uuid::nil(),
            seq_no: 1,
            actor_user_id: None,
            actor_employee_code: Some("ADMIN001".to_string()),
            actor_full_name: Some("Quản trị viên".to_string()),
            actor_device_id: None,
            actor_ip: Some("10.0.2.5".to_string()),
            user_agent: Some("=SUM(A1:A2)".to_string()),
            request_id: Some("req-1".to_string()),
            category: AuditCategory::Admin,
            severity: AuditSeverity::Warning,
            outcome: AuditOutcome::Success,
            action: "admin.export_audit_logs".to_string(),
            target_type: "audit_log".to_string(),
            target_id: None,
            metadata_json: "{\"note\":\"+cmd\"}".to_string(),
            prev_hash: GENESIS_HASH.to_string(),
            entry_hash: GENESIS_HASH.to_string(),
            created_at: now_truncated_millis(),
        };
        let csv = render_audit_logs_csv(&[entry]);
        assert!(csv.starts_with('\u{FEFF}'));
        assert!(csv.contains("\"'=SUM(A1:A2)\""));
        assert!(csv.contains("Quản trị viên"));
    }
}
