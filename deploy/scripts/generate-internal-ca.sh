#!/usr/bin/env bash
set -euo pipefail

# Generate an Internal Root CA and SAN server TLS certificate for the air-gapped LAN.
# Deploy ca.crt to Windows clients via Active Directory GPO and pin in Rust client_core.

DOMAIN="${1:-chat.bvdkkh.local}"
LAN_IP="${2:-10.10.0.10}"
OUT_DIR="$(cd "$(dirname "$0")/.." && pwd)/certs"

mkdir -p "$OUT_DIR"

echo "==> Generating Internal Root CA..."
openssl genrsa -out "$OUT_DIR/ca.key" 4096
openssl req -x509 -new -nodes -key "$OUT_DIR/ca.key" -sha256 -days 3650 \
  -subj "/C=VN/O=BVDKKH/OU=IT Department/CN=BVDKKH Internal Root CA" \
  -out "$OUT_DIR/ca.crt"

echo "==> Generating server certificate for $DOMAIN ($LAN_IP)..."
openssl genrsa -out "$OUT_DIR/server.key" 2048
openssl req -new -key "$OUT_DIR/server.key" \
  -subj "/C=VN/O=BVDKKH/OU=IT Department/CN=$DOMAIN" \
  -out "$OUT_DIR/server.csr"

cat > "$OUT_DIR/server.ext" <<EOF
authorityKeyIdentifier=keyid,issuer
basicConstraints=CA:FALSE
keyUsage = digitalSignature, keyEncipherment
extendedKeyUsage = serverAuth
subjectAltName = @alt_names

[alt_names]
DNS.1 = $DOMAIN
IP.1 = $LAN_IP
EOF

openssl x509 -req -in "$OUT_DIR/server.csr" -CA "$OUT_DIR/ca.crt" -CAkey "$OUT_DIR/ca.key" \
  -CAcreateserial -out "$OUT_DIR/server.crt" -days 825 -sha256 -extfile "$OUT_DIR/server.ext"

rm -f "$OUT_DIR/server.csr" "$OUT_DIR/server.ext"
chmod 600 "$OUT_DIR/ca.key" "$OUT_DIR/server.key"
echo "==> Done. Certificates created in $OUT_DIR"
echo "    Keep ca.key OFFLINE in a secure IT vault after signing!"
