#!/usr/bin/env bash
set -euo pipefail

echo "=========================================================="
echo "  Installing Infrastructure Status Monitoring System"
echo "  Target: status.abhrankan.duckdns.org"
echo "=========================================================="

if [ "$EUID" -ne 0 ]; then
  echo "Error: Please run this installer as root (e.g., sudo ./install.sh)" >&2
  exit 1
fi

# 1. Create target directories
echo "[1/6] Creating necessary filesystem paths..."
mkdir -p /usr/local/bin
mkdir -p /var/www/status
mkdir -p /etc/abhrankan
mkdir -p /etc/nginx/conf.d

# 2. Install executables
echo "[2/6] Installing executable binaries to /usr/local/bin/..."
cp bin/abhrankan-status /usr/local/bin/abhrankan-status
cp bin/abhrankan-domain /usr/local/bin/abhrankan-domain
chmod 755 /usr/local/bin/abhrankan-status /usr/local/bin/abhrankan-domain

# 3. Configure monitored domains inventory
echo "[3/6] Setting up certificate domains inventory..."
if [ ! -f /etc/abhrankan/domains.conf ]; then
  cp config/domains.conf.example /etc/abhrankan/domains.conf
  chmod 600 /etc/abhrankan/domains.conf
  echo "  -> Initialized /etc/abhrankan/domains.conf from template."
else
  echo "  -> /etc/abhrankan/domains.conf already exists, retaining existing entries."
fi

# 4. Install systemd timer and service
echo "[4/6] Installing systemd timer and service..."
cp systemd/abhrankan-status.service /etc/systemd/system/abhrankan-status.service
cp systemd/abhrankan-status.timer /etc/systemd/system/abhrankan-status.timer
chmod 644 /etc/systemd/system/abhrankan-status.service /etc/systemd/system/abhrankan-status.timer

systemctl daemon-reload
systemctl enable --now abhrankan-status.timer

# 5. Generate initial status files
echo "[5/6] Generating initial status report..."
/usr/local/bin/abhrankan-status

# 6. Verify Nginx configuration
echo "[6/6] Checking Nginx configuration..."
if [ -d /etc/nginx/conf.d ]; then
  if [ ! -f /etc/nginx/conf.d/status.conf ]; then
    cp nginx/status.conf /etc/nginx/conf.d/status.conf
    echo "  -> Copied nginx/status.conf to /etc/nginx/conf.d/status.conf"
  fi
  nginx -t && systemctl reload nginx || true
fi

echo ""
echo "=========================================================="
echo "  ✓ Installation complete!"
echo "  Status page: /var/www/status/index.html"
echo "  Status JSON: /var/www/status/status.json"
echo "=========================================================="
echo ""
echo "Timer status:"
systemctl list-timers --all | grep abhrankan-status || true
