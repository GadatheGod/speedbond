#!/usr/bin/env bash
# install-autostart.sh - install & enable the speedbond systemd service.
# This makes speedbond turn itself ON at every boot.  Needs sudo.
#
# Usage:
#   sudo bash install-autostart.sh            # install + enable
#   sudo bash install-autostart.sh --remove   # disable + uninstall
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SERVICE="speedbond.service"
UNIT="/etc/systemd/system/$SERVICE"

REMOVE=0
for a in "$@"; do
  case "$a" in
    --remove) REMOVE=1 ;;
    -h|--help) echo "Usage: sudo bash install-autostart.sh [--remove]"; exit 0 ;;
    *) echo "Unknown option: $a" >&2; exit 1 ;;
  esac
done

if [ "$(id -u)" -ne 0 ]; then
  echo "This must be run with sudo:  sudo bash install-autostart.sh" >&2
  exit 1
fi

if [ "$REMOVE" -eq 1 ]; then
  systemctl disable --now "$SERVICE" 2>/dev/null || true
  rm -f "$UNIT"
  systemctl daemon-reload
  echo "speedbond autostart removed. It will no longer run at boot."
  exit 0
fi

# Write the service unit. ExecStart points at this folder's autostart.sh.
cat > "$UNIT" <<EOF
[Unit]
Description=speedbond: use two internet connections together for faster downloads
After=network-online.target NetworkManager.service
Wants=network-online.target

[Service]
Type=oneshot
ExecStart=$SCRIPT_DIR/autostart.sh
RemainAfterExit=yes
TimeoutStartSec=120

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable "$SERVICE" >/dev/null 2>&1

echo "speedbond autostart installed and enabled."
echo "  -> It will run setup.sh automatically at every boot."
echo
echo "To turn it ON right now (without rebooting), run either:"
echo "    sudo systemctl start $SERVICE"
echo "    sudo bash setup.sh"
echo
echo "To check it:   systemctl status $SERVICE"
echo "To undo:       sudo bash install-autostart.sh --remove"