#!/usr/bin/env bash
set -euo pipefail

# Disaster-recovery restore script for PostgreSQL, MinIO volume, and optional internal TLS certs.
# Usage: ./restore-hospital-data.sh <backup_dir> [--restore-certs] [--yes]

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
DEPLOY_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

BACKUP_DIR=""
RESTORE_CERTS=false
ASSUME_YES=false

for arg in "$@"; do
  case "$arg" in
    --restore-certs) RESTORE_CERTS=true ;;
    --yes|-y) ASSUME_YES=true ;;
    -h|--help)
      echo "Usage: $0 <backup_dir> [--restore-certs] [--yes]"
      exit 0
      ;;
    *)
      if [[ -z "$BACKUP_DIR" ]]; then
        BACKUP_DIR="$arg"
      else
        echo "ERROR: Unexpected argument: $arg" >&2
        exit 1
      fi
      ;;
  esac
done

if [[ -z "$BACKUP_DIR" || ! -d "$BACKUP_DIR" ]]; then
  echo "ERROR: Backup directory not found. Usage: $0 <backup_dir> [--restore-certs] [--yes]" >&2
  exit 1
fi

for required in postgres.dump minio_data.tar.gz SHA256SUMS; do
  if [[ ! -s "$BACKUP_DIR/$required" ]]; then
    echo "ERROR: Missing or empty required backup file: $BACKUP_DIR/$required" >&2
    exit 1
  fi
done

echo "==> Verifying backup SHA-256 checksums..."
(cd "$BACKUP_DIR" && sha256sum -c SHA256SUMS)

if [[ -f "$DEPLOY_DIR/.env" ]]; then
  set -a
  # shellcheck disable=SC1090
  source "$DEPLOY_DIR/.env"
  set +a
fi

PG_USER="${POSTGRES_USER:-bvdkkh}"
PG_DB="${POSTGRES_DB:-bvdkkh_chat}"

if [[ "$ASSUME_YES" != true ]]; then
  echo "WARNING: This will overwrite PostgreSQL database '$PG_DB' and MinIO data volume from '$BACKUP_DIR'."
  if [[ "$RESTORE_CERTS" == true ]]; then
    echo "WARNING: --restore-certs is set; '$DEPLOY_DIR/certs' will also be overwritten."
  fi
  read -r -p "Continue? [y/N] " REPLY
  if [[ ! "$REPLY" =~ ^[Yy]$ ]]; then
    echo "Restore aborted."
    exit 1
  fi
fi

echo "==> Detecting MinIO data volume..."
MINIO_VOLUME="$(docker inspect bvdkkh-minio --format '{{range .Mounts}}{{if eq .Destination "/data"}}{{.Name}}{{end}}{{end}}' 2>/dev/null || true)"
MINIO_VOLUME="${MINIO_VOLUME:-bvdkkh-chat_minio_data}"

echo "==> Stopping server and MinIO..."
docker stop bvdkkh-server bvdkkh-minio >/dev/null 2>&1 || true

echo "==> Restoring PostgreSQL database '$PG_DB'..."
docker exec -i bvdkkh-postgres pg_restore \
  -U "$PG_USER" \
  -d "$PG_DB" \
  --clean \
  --if-exists \
  --no-owner \
  --no-privileges \
  < "$BACKUP_DIR/postgres.dump"

echo "==> Restoring MinIO volume '$MINIO_VOLUME' using offline alpine:3.20..."
docker run --rm -v "${MINIO_VOLUME}:/data" -v "$BACKUP_DIR":/backup:ro alpine:3.20 \
  sh -c 'find /data -mindepth 1 -maxdepth 1 -exec rm -rf {} + && tar xzf /backup/minio_data.tar.gz -C /data'

if [[ "$RESTORE_CERTS" == true ]]; then
  if [[ ! -s "$BACKUP_DIR/certs.tar.gz" ]]; then
    echo "ERROR: --restore-certs requested but $BACKUP_DIR/certs.tar.gz is missing or empty!" >&2
    exit 1
  fi
  echo "==> Restoring internal CA/TLS certs into $DEPLOY_DIR/certs..."
  rm -rf "$DEPLOY_DIR/certs"
  tar xzf "$BACKUP_DIR/certs.tar.gz" -C "$DEPLOY_DIR"
fi

echo "==> Restarting MinIO and server..."
docker start bvdkkh-minio >/dev/null
docker start bvdkkh-server >/dev/null

echo "==> Waiting for server healthcheck (up to 30s)..."
for i in $(seq 1 15); do
  if docker exec bvdkkh-server curl -fsS http://127.0.0.1:8080/api/v1/health >/dev/null 2>&1; then
    echo "==> Restore completed and server is healthy!"
    exit 0
  fi
  sleep 2
done

echo "ERROR: Server did not report healthy within 30 seconds after restore." >&2
exit 1
