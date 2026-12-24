-- BVDKKH Hospital Internal Messaging — Dynamic RBAC Positions, Visibility Scopes,
-- Org Unit Types (Board / Khoa / Phong / Trung tam / To truc), Avatars & Presence Preference

-- 1. Extend departments with unit_type, description, and active flag
ALTER TABLE departments
    ADD COLUMN IF NOT EXISTS unit_type VARCHAR(32) NOT NULL DEFAULT 'khoa'
        CHECK (unit_type IN ('board', 'khoa', 'phong', 'trung_tam', 'to_truc')),
    ADD COLUMN IF NOT EXISTS description TEXT NOT NULL DEFAULT '',
    ADD COLUMN IF NOT EXISTS is_active BOOLEAN NOT NULL DEFAULT TRUE;

UPDATE departments SET unit_type = 'board' WHERE code = 'BGD';
UPDATE departments SET unit_type = 'phong' WHERE name ILIKE 'Phòng %' AND code <> 'BGD';
UPDATE departments SET unit_type = 'trung_tam' WHERE name ILIKE 'Trung tâm%';

-- 2. Dynamic positions & RBAC permissions
CREATE TABLE IF NOT EXISTS positions (
    id UUID PRIMARY KEY,
    code VARCHAR(64) NOT NULL UNIQUE,
    name VARCHAR(160) NOT NULL,
    description TEXT NOT NULL DEFAULT '',
    level INTEGER NOT NULL DEFAULT 100,
    is_system BOOLEAN NOT NULL DEFAULT FALSE,
    permissions JSONB NOT NULL DEFAULT '[]'::jsonb,
    default_visibility_scope VARCHAR(32) NOT NULL DEFAULT 'same_department'
        CHECK (default_visibility_scope IN ('all_hospital', 'department_tree', 'same_department', 'selected_departments')),
    default_visible_department_ids JSONB NOT NULL DEFAULT '[]'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_positions_level ON positions(level ASC, name ASC);

INSERT INTO positions (id, code, name, description, level, is_system, permissions, default_visibility_scope, default_visible_department_ids)
VALUES
    (
        '00000000-0000-4000-8000-000000000001',
        'ADMIN_IT',
        'Quản trị viên CNTT',
        'Toàn quyền quản trị hệ thống, tài khoản, đơn vị, chức vụ và nhật ký kiểm toán.',
        1,
        TRUE,
        '["manage_users","manage_departments","manage_positions","view_audit_logs","broadcast_all_hospital","create_department_room","create_group_chat","send_urgent_alert","view_all_users"]'::jsonb,
        'all_hospital',
        '[]'::jsonb
    ),
    (
        '00000000-0000-4000-8000-000000000002',
        'BOARD_DIRECTOR',
        'Ban Giám đốc',
        'Lãnh đạo bệnh viện, xem toàn viện và phát thông báo khẩn toàn viện.',
        10,
        TRUE,
        '["view_audit_logs","broadcast_all_hospital","create_department_room","create_group_chat","send_urgent_alert","view_all_users"]'::jsonb,
        'all_hospital',
        '[]'::jsonb
    ),
    (
        '00000000-0000-4000-8000-000000000003',
        'DEPT_HEAD',
        'Trưởng khoa / phòng / trung tâm',
        'Quản lý điều phối chuyên môn trong đơn vị và các đơn vị trực thuộc.',
        20,
        TRUE,
        '["create_department_room","create_group_chat","send_urgent_alert"]'::jsonb,
        'department_tree',
        '[]'::jsonb
    ),
    (
        '00000000-0000-4000-8000-000000000004',
        'DEPUTY_HEAD',
        'Phó khoa / phòng / trung tâm',
        'Hỗ trợ trưởng đơn vị điều phối trong cây đơn vị trực thuộc.',
        30,
        TRUE,
        '["create_department_room","create_group_chat","send_urgent_alert"]'::jsonb,
        'department_tree',
        '[]'::jsonb
    ),
    (
        '00000000-0000-4000-8000-000000000005',
        'HEAD_NURSE',
        'Điều dưỡng trưởng',
        'Điều phối kíp điều dưỡng trong cùng khoa/phòng/trung tâm.',
        40,
        TRUE,
        '["create_group_chat","send_urgent_alert"]'::jsonb,
        'same_department',
        '[]'::jsonb
    ),
    (
        '00000000-0000-4000-8000-000000000006',
        'DOCTOR',
        'Bác sĩ',
        'Bác sĩ điều trị, trao đổi và gửi hội chẩn khẩn cấp.',
        50,
        TRUE,
        '["create_group_chat","send_urgent_alert"]'::jsonb,
        'same_department',
        '[]'::jsonb
    ),
    (
        '00000000-0000-4000-8000-000000000007',
        'NURSE',
        'Điều dưỡng',
        'Điều dưỡng viên trực ca và trao đổi nội bộ trong đơn vị.',
        60,
        TRUE,
        '["create_group_chat","send_urgent_alert"]'::jsonb,
        'same_department',
        '[]'::jsonb
    ),
    (
        '00000000-0000-4000-8000-000000000008',
        'STAFF',
        'Nhân viên',
        'Nhân viên hành chính / hỗ trợ nội bộ.',
        70,
        TRUE,
        '["create_group_chat"]'::jsonb,
        'same_department',
        '[]'::jsonb
    )
ON CONFLICT (code) DO NOTHING;

-- 3. Extend users with position, visibility override, avatar_version, and presence_preference
ALTER TABLE users
    ADD COLUMN IF NOT EXISTS position_id UUID REFERENCES positions(id) ON DELETE SET NULL,
    ADD COLUMN IF NOT EXISTS visibility_scope_override VARCHAR(32)
        CHECK (visibility_scope_override IS NULL OR visibility_scope_override IN ('all_hospital', 'department_tree', 'same_department', 'selected_departments')),
    ADD COLUMN IF NOT EXISTS visible_department_ids_override JSONB,
    ADD COLUMN IF NOT EXISTS avatar_version BIGINT NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS presence_preference VARCHAR(24) NOT NULL DEFAULT 'online'
        CHECK (presence_preference IN ('online', 'on_duty', 'busy', 'offline'));

CREATE INDEX IF NOT EXISTS idx_users_position ON users(position_id);

UPDATE users
SET position_id = CASE role
    WHEN 'admin' THEN '00000000-0000-4000-8000-000000000001'::uuid
    WHEN 'department_head' THEN '00000000-0000-4000-8000-000000000003'::uuid
    WHEN 'doctor' THEN '00000000-0000-4000-8000-000000000006'::uuid
    WHEN 'nurse' THEN '00000000-0000-4000-8000-000000000007'::uuid
    ELSE '00000000-0000-4000-8000-000000000008'::uuid
END
WHERE position_id IS NULL;

-- 4. User avatars stored cleanly in PostgreSQL (PNG/JPG/WebP <= 2 MiB)
CREATE TABLE IF NOT EXISTS user_avatars (
    user_id UUID PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    mime_type VARCHAR(64) NOT NULL CHECK (mime_type IN ('image/png', 'image/jpeg', 'image/webp')),
    data BYTEA NOT NULL,
    size_bytes INTEGER NOT NULL CHECK (size_bytes > 0 AND size_bytes <= 2097152),
    sha256 CHAR(64) NOT NULL,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
