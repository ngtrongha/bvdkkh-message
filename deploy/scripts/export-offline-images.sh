#!/usr/bin/env bash
set -euo pipefail

# Run on an internet-connected staging machine to export Docker images for air-gapped transfer.
OUT_FILE="${1:-bvdkkh-chat-images.tar}"

IMAGES=(
  "caddy:2.9.1-alpine"
  "postgres:17.4-alpine"
  "valkey/valkey:8.0.2-alpine"
  "pgsty/minio:RELEASE.2025-02-18T16-25-55Z"
  "livekit/livekit-server:v1.8.4"
  "coturn/coturn:4.6.3-r0-alpine"
  "clamav/clamav:1.4.2"
  "alpine:3.20"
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
