#!/usr/bin/env bash
set -euo pipefail

# Daily backup script for PostgreSQL, MinIO volume, and internal TLS certs (cron recommended at 02:00).
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
DEPLOY_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
BACKUP_ROOT="${1:-/var/backups/bvdkkh-chat}"
STAMP="$(date +%Y%m%d_%H%M%S)"
TARGET="$BACKUP_ROOT/$STAMP"
mkdir -p "$TARGET"

echo "==> Backing up PostgreSQL..."
docker exec bvdkkh-postgres pg_dump -U "${POSTGRES_USER:-bvdkkh}" -d "${POSTGRES_DB:-bvdkkh_chat}" -Fc \
  > "$TARGET/postgres.dump"
if [[ ! -s "$TARGET/postgres.dump" ]]; then
  echo "ERROR: postgres.dump is empty!" >&2
  exit 1
fi

echo "==> Detecting MinIO data volume..."
MINIO_VOLUME="$(docker inspect bvdkkh-minio --format '{{range .Mounts}}{{if eq .Destination "/data"}}{{.Name}}{{end}}{{end}}' 2>/dev/null || true)"
MINIO_VOLUME="${MINIO_VOLUME:-bvdkkh-chat_minio_data}"
echo "==> Archiving MinIO volume '$MINIO_VOLUME' using offline alpine:3.20..."
docker run --rm -v "${MINIO_VOLUME}:/data:ro" -v "$TARGET":/backup alpine:3.20 \
  tar czf /backup/minio_data.tar.gz -C /data .
if [[ ! -s "$TARGET/minio_data.tar.gz" ]]; then
  echo "ERROR: minio_data.tar.gz is empty!" >&2
  exit 1
fi

if [[ -d "$DEPLOY_DIR/certs" ]]; then
  echo "==> Backing up internal CA/TLS certs..."
  tar czf "$TARGET/certs.tar.gz" -C "$DEPLOY_DIR" certs
fi

(cd "$TARGET" && sha256sum *.dump *.tar.gz > SHA256SUMS)
echo "==> Backup completed at $TARGET"

# Retain last 30 days locally
find "$BACKUP_ROOT" -mindepth 1 -maxdepth 1 -type d -mtime +30 -exec rm -rf {} +
