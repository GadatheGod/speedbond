#!/usr/bin/env bash
# install-monitor.sh - install the speedbond link monitor as a systemd service.
#
# This is the "smart" mode: speedbond turns itself ON at boot and stays ON only
# while BOTH links are healthy. If either drops, it backs off
# to the single working link automatically.  Needs sudo.
#
# Usage:
#   sudo bash install-monitor.sh            # install + enable + start now
#   sudo bash install-monitor.sh --remove   # stop + disable + uninstall
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SERVICE="speedbond-monitor.service"
UNIT="/etc/systemd/system/$SERVICE"
OLD_SERVICE="speedbond.service"          # the earlier simple autostart (if present)
OLD_UNIT="/etc/systemd/system/$OLD_SERVICE"

REMOVE=0
for a in "$@"; do
  case "$a" in
    --remove) REMOVE=1 ;;
    -h|--help) echo "Usage: sudo bash install-monitor.sh [--remove]"; exit 0 ;;
    *) echo "Unknown option: $a" >&2; exit 1 ;;
  esac
done

if [ "$(id -u)" -ne 0 ]; then
  echo "This must be run with sudo:  sudo bash install-monitor.sh" >&2
  exit 1
fi

if [ "$REMOVE" -eq 1 ]; then
  systemctl disable --now "$SERVICE" 2>/dev/null || true
  rm -f "$UNIT"
  systemctl daemon-reload
  echo "speedbond monitor removed. Speedbond will no longer run automatically."
  echo "(If you also want to clear any currently-applied rules: sudo bash teardown.sh)"
  exit 0
fi

chmod +x "$SCRIPT_DIR/monitor.sh" 2>/dev/null || true

# If the older simple autostart service exists, disable it so the two don't fight.
if [ -f "$OLD_UNIT" ]; then
  echo "Note: disabling the older '$OLD_SERVICE' (the monitor supersedes it)."
  systemctl disable --now "$OLD_SERVICE" 2>/dev/null || true
  rm -f "$OLD_UNIT"
fi

cat > "$UNIT" <<EOF
[Unit]
Description=speedbond monitor: keep both links balanced, back off if one drops
After=network-online.target NetworkManager.service
Wants=network-online.target

[Service]
Type=simple
ExecStart=$SCRIPT_DIR/monitor.sh
Restart=on-failure
RestartSec=10

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable "$SERVICE" >/dev/null 2>&1
systemctl restart "$SERVICE" 2>/dev/null || systemctl start "$SERVICE"

echo "speedbond monitor installed, enabled, and started."
echo "  -> At boot it waits for both links, then balances them."
echo "  -> If either link drops, it automatically uses the healthy one only."
echo
echo "Useful commands:"
echo "  systemctl status $SERVICE      # see what it's doing"
echo "  journalctl -u $SERVICE -f      # follow its log live"
echo "  sudo bash install-monitor.sh --remove   # turn it all off"