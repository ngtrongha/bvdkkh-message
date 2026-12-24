#!/usr/bin/env bash
set -euo pipefail

# Daily backup script for PostgreSQL and MinIO volume (cron recommended at 02:00).
BACKUP_ROOT="${1:-/var/backups/bvdkkh-chat}"
STAMP="$(date +%Y%m%d_%H%M%S)"
TARGET="$BACKUP_ROOT/$STAMP"
mkdir -p "$TARGET"

echo "==> Backing up PostgreSQL..."
docker exec bvdkkh-postgres pg_dump -U "${POSTGRES_USER:-bvdkkh}" -d "${POSTGRES_DB:-bvdkkh_chat}" -Fc \
  > "$TARGET/postgres.dump"

echo "==> Archiving MinIO data volume..."
docker run --rm -v bvdkkh-message_minio_data:/data:ro -v "$TARGET":/backup alpine \
  tar czf /backup/minio_data.tar.gz -C /data .

sha256sum "$TARGET/postgres.dump" "$TARGET/minio_data.tar.gz" > "$TARGET/SHA256SUMS"
echo "==> Backup completed at $TARGET"

# Retain last 30 days locally
find "$BACKUP_ROOT" -mindepth 1 -maxdepth 1 -type d -mtime +30 -exec rm -rf {} +
