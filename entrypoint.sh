#!/bin/sh
set -e

CERT_DIR="/etc/xray/tls"
CONFIG_FILE="/etc/xray/config.json"
UUID_FILE="/etc/xray/uuid"

# ── Generate or load UUID ──────────────────────────────────────────
mkdir -p /etc/xray
if [ -n "$XRAY_UUID" ]; then
  UUID="$XRAY_UUID"
  echo "Using UUID from environment variable."
elif [ -f "$UUID_FILE" ]; then
  UUID=$(cat "$UUID_FILE")
  echo "Loaded existing UUID from $UUID_FILE."
else
  UUID=$(xray uuid)
  echo "$UUID" > "$UUID_FILE"
  echo "Generated new UUID and saved to $UUID_FILE."
fi

# ── Generate self-signed TLS cert (if not already present) ─────────
mkdir -p "$CERT_DIR"

CERT_CN="${TLS_CN:-x.com}"
CERT_DAYS="${TLS_DAYS:-365}"

# Regenerate if the cert is missing or was issued for a different CN
if [ -f "$CERT_DIR/cert.pem" ] && [ -f "$CERT_DIR/key.pem" ]; then
  EXISTING_CN=$(openssl x509 -in "$CERT_DIR/cert.pem" -noout -subject -nameopt multiline 2>/dev/null \
    | sed -n 's/^ *commonName *= *//p')
  if [ "$EXISTING_CN" != "$CERT_CN" ]; then
    echo "Existing certificate CN ($EXISTING_CN) differs from TLS_CN ($CERT_CN), regenerating..."
    rm -f "$CERT_DIR/cert.pem" "$CERT_DIR/key.pem"
  fi
fi

if [ ! -f "$CERT_DIR/cert.pem" ] || [ ! -f "$CERT_DIR/key.pem" ]; then
  echo "Generating self-signed TLS certificate (CN=$CERT_CN, valid $CERT_DAYS days)..."
  openssl req -x509 -newkey rsa:4096 \
    -keyout "$CERT_DIR/key.pem" \
    -out "$CERT_DIR/cert.pem" \
    -days "$CERT_DAYS" -nodes \
    -subj "/CN=$CERT_CN" \
    -addext "subjectAltName=DNS:$CERT_CN" 2>/dev/null
  echo "TLS certificate generated."
else
  echo "TLS certificate already exists for CN=$CERT_CN, skipping generation."
fi

# ── Build Xray config from template ───────────────────────────────
LISTEN_PORT="${XRAY_PORT:-443}"
WS_PATH="${XRAY_WS_PATH:-/ws}"
LOG_LEVEL="${XRAY_LOG_LEVEL:-warning}"

sed \
  -e "s|__UUID__|$UUID|g" \
  -e "s|\"PORT_PLACEHOLDER\"|$LISTEN_PORT|g" \
  -e "s|__WS_PATH__|$WS_PATH|g" \
  -e "s|__LOG_LEVEL__|$LOG_LEVEL|g" \
  -e "s|__CERT_FILE__|$CERT_DIR/cert.pem|g" \
  -e "s|__KEY_FILE__|$CERT_DIR/key.pem|g" \
  /etc/xray/config.template.json > "$CONFIG_FILE"

echo ""
echo "========================================"
echo "  Xray Server Ready (TLS Passthrough)"
echo "========================================"
echo "  UUID:      $UUID"
echo "  Port:      $LISTEN_PORT"
echo "  WS Path:   $WS_PATH"
echo "  TLS CN:    $CERT_CN"
echo "  Log Level: $LOG_LEVEL"
echo "========================================"
echo ""

# ── Launch Xray ───────────────────────────────────────────────────
exec /usr/local/bin/xray run -config "$CONFIG_FILE"
