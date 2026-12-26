use crate::error::AppError;
use crate::security::{EnvelopeEncryptor, hash_password_async};
use shared_protocol::auth::POS_ADMIN_IT;
use shared_protocol::crypto::normalize_vietnamese;
use sqlx::PgPool;
use uuid::Uuid;

/// Idempotently seeds initial hospital departments (Board, Khoa, Phong, Trung tam),
/// the first IT Admin account (`ADMIN001`), and a shared `"Thông báo toàn viện"`
/// department room when PostgreSQL starts completely empty and `BOOTSTRAP_ADMIN_PASSWORD` is provided.
pub async fn bootstrap_postgres_if_empty(
    pool: &PgPool,
    admin_password: &str,
    envelope: &EnvelopeEncryptor,
) -> Result<(), AppError> {
    let user_count: i64 = sqlx::query_scalar("SELECT COUNT(*) FROM users")
        .fetch_one(pool)
        .await
        .map_err(|e| AppError::Internal(format!("bootstrap count users failed: {e}")))?;
    if user_count > 0 {
        tracing::info!(user_count, "database already initialized; skipping bootstrap");
        return Ok(());
    }

    tracing::info!("bootstrapping empty PostgreSQL database with departments and ADMIN001");
    let admin_hash = hash_password_async(admin_password.to_string()).await?;

    let bgd_id = Uuid::now_v7();
    let cc_id = Uuid::now_v7();
    let noi_id = Uuid::now_v7();
    let cdha_id = Uuid::now_v7();
    let cntt_id = Uuid::now_v7();
    let ttxn_id = Uuid::now_v7();
    let admin_id = Uuid::now_v7();
    let conv_id = Uuid::now_v7();

    let mut tx = pool
        .begin()
        .await
        .map_err(|e| AppError::Internal(format!("bootstrap begin tx failed: {e}")))?;

    struct SeedDept<'a> {
        id: Uuid,
        parent_id: Option<Uuid>,
        code: &'a str,
        name: &'a str,
        sort_order: i32,
        unit_type: &'a str,
        description: &'a str,
    }
    let depts = vec![
        SeedDept { id: bgd_id, parent_id: None, code: "BGD", name: "Ban Giám đốc", sort_order: 1, unit_type: "board", description: "Ban lãnh đạo bệnh viện" },
        SeedDept { id: cc_id, parent_id: Some(bgd_id), code: "CC", name: "Khoa Cấp cứu", sort_order: 2, unit_type: "khoa", description: "Tiếp nhận và xử trí cấp cứu 24/7" },
        SeedDept { id: noi_id, parent_id: Some(bgd_id), code: "NOI", name: "Khoa Nội Tổng hợp", sort_order: 3, unit_type: "khoa", description: "Điều trị nội khoa tổng hợp" },
        SeedDept { id: cdha_id, parent_id: Some(bgd_id), code: "CDHA", name: "Khoa Chẩn đoán Hình ảnh", sort_order: 4, unit_type: "khoa", description: "X-Quang, CT, MRI và siêu âm" },
        SeedDept { id: cntt_id, parent_id: Some(bgd_id), code: "CNTT", name: "Phòng Công nghệ Thông tin", sort_order: 5, unit_type: "phong", description: "Quản trị hạ tầng LAN, bảo mật và phần mềm nội bộ" },
        SeedDept { id: ttxn_id, parent_id: Some(bgd_id), code: "TTXN", name: "Trung tâm Xét nghiệm", sort_order: 6, unit_type: "trung_tam", description: "Xét nghiệm huyết học, sinh hóa và vi sinh" },
    ];

    for d in depts {
        sqlx::query(
            r#"
            INSERT INTO departments (id, parent_id, code, name, sort_order, unit_type, description, is_active)
            VALUES ($1, $2, $3, $4, $5, $6, $7, TRUE)
            ON CONFLICT (code) DO NOTHING
            "#,
        )
        .bind(d.id)
        .bind(d.parent_id)
        .bind(d.code)
        .bind(d.name)
        .bind(d.sort_order)
        .bind(d.unit_type)
        .bind(d.description)
        .execute(&mut *tx)
        .await
        .map_err(|e| AppError::Internal(format!("bootstrap department failed: {e}")))?;
    }

    let resolved_cntt_id: Uuid =
        sqlx::query_scalar("SELECT id FROM departments WHERE code = 'CNTT'")
            .fetch_one(&mut *tx)
            .await
            .map_err(|e| AppError::Internal(format!("resolve CNTT dept failed: {e}")))?;
    let resolved_bgd_id: Uuid =
        sqlx::query_scalar("SELECT id FROM departments WHERE code = 'BGD'")
            .fetch_one(&mut *tx)
            .await
            .map_err(|e| AppError::Internal(format!("resolve BGD dept failed: {e}")))?;

    sqlx::query(
        r#"
        INSERT INTO users (id, employee_code, password_hash, full_name, full_name_normalized, title, department_id, role, position_id, status, must_change_password)
        VALUES ($1, 'ADMIN001', $2, 'Quản trị viên CNTT', $3, 'Trưởng phòng CNTT', $4, 'admin', $5, 'active', FALSE)
        "#,
    )
    .bind(admin_id)
    .bind(&admin_hash)
    .bind(normalize_vietnamese("Quản trị viên CNTT"))
    .bind(resolved_cntt_id)
    .bind(POS_ADMIN_IT)
    .execute(&mut *tx)
    .await
    .map_err(|e| AppError::Internal(format!("bootstrap admin failed: {e}")))?;

    sqlx::query(
        r#"
        INSERT INTO conversations (id, type, title, department_id, is_e2ee, last_seq_id, created_by)
        VALUES ($1, 'department', 'Thông báo toàn viện', $2, FALSE, 1, $3)
        "#,
    )
    .bind(conv_id)
    .bind(resolved_bgd_id)
    .bind(admin_id)
    .execute(&mut *tx)
    .await
    .map_err(|e| AppError::Internal(format!("bootstrap conversation failed: {e}")))?;

    sqlx::query(
        r#"
        INSERT INTO conversation_members (conversation_id, user_id, role)
        VALUES ($1, $2, 'owner')
        "#,
    )
    .bind(conv_id)
    .bind(admin_id)
    .execute(&mut *tx)
    .await
    .map_err(|e| AppError::Internal(format!("bootstrap member failed: {e}")))?;

    let welcome = "Chào mừng đến hệ thống trao đổi nội bộ BVDKKH (máy chủ LAN Docker độc lập).";
    let encrypted = envelope.encrypt(welcome.as_bytes())?;
    sqlx::query(
        r#"
        INSERT INTO messages (id, conversation_id, seq_id, client_msg_id, sender_id, kind,
                              body_ciphertext, body_nonce, key_version, search_normalized, is_urgent)
        VALUES ($1, $2, 1, $3, $4, 'text', $5, $6, $7, $8, FALSE)
        "#,
    )
    .bind(Uuid::now_v7())
    .bind(conv_id)
    .bind(Uuid::now_v7())
    .bind(admin_id)
    .bind(&encrypted.ciphertext)
    .bind(&encrypted.nonce)
    .bind(encrypted.key_version as i16)
    .bind(normalize_vietnamese(welcome))
    .execute(&mut *tx)
    .await
    .map_err(|e| AppError::Internal(format!("bootstrap welcome message failed: {e}")))?;

    tx.commit()
        .await
        .map_err(|e| AppError::Internal(format!("bootstrap commit failed: {e}")))?;

    tracing::info!("bootstrap completed: ADMIN001, 5 departments, and 'Thông báo toàn viện' created");
    Ok(())
}
