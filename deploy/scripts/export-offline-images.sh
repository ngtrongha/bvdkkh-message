#!/usr/bin/env bash
set -euo pipefail

# Run on an internet-connected staging machine to export Docker images for air-gapped transfer.
OUT_FILE="${1:-bvdkkh-chat-images.tar}"

IMAGES=(
  "caddy:2-alpine"
  "postgres:17-alpine"
  "valkey/valkey:8-alpine"
  "pgsty/minio:latest"
  "livekit/livekit-server:latest"
  "coturn/coturn:latest"
  "clamav/clamav:latest"
)

echo "==> Pulling images..."
for img in "${IMAGES[@]}"; do
  docker pull "$img"
done

echo "==> Building hospital-chat-server image..."
docker build -f "$(cd "$(dirname "$0")/.." && pwd)/Dockerfile.server" \
  -t bvdkkh/hospital-chat-server:0.1.0 \
  "$(cd "$(dirname "$0")/../.." && pwd)"

echo "==> Saving all images to $OUT_FILE..."
docker save -o "$OUT_FILE" "${IMAGES[@]}" "bvdkkh/hospital-chat-server:0.1.0"
sha256sum "$OUT_FILE" > "$OUT_FILE.sha256"
echo "==> Export complete. Verify checksum before importing on the air-gapped server."
