#!/usr/bin/env bash
set -euo pipefail

# Run on the air-gapped hospital Linux server after copying the tar + sha256 file.
ARCHIVE="${1:-bvdkkh-chat-images.tar}"

if [[ -f "$ARCHIVE.sha256" ]]; then
  echo "==> Verifying SHA-256 checksum..."
  sha256sum -c "$ARCHIVE.sha256"
fi

echo "==> Loading images into local Docker daemon..."
docker load -i "$ARCHIVE"
echo "==> Import complete."
