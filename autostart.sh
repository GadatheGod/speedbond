#!/usr/bin/env bash
# autostart.sh - called by the systemd service at boot.
# Waits for BOTH internet links to come up, then runs setup.sh.
# If a link never appears, it backs off gracefully (never blocks the boot).
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=common.sh
source "$SCRIPT_DIR/common.sh"

MAX_WAIT=60          # seconds to wait for both links
elapsed=0

echo "speedbond autostart: waiting for both internet links (up to ${MAX_WAIT}s)..."
while [ "$elapsed" -lt "$MAX_WAIT" ]; do
  db_detect
  if [ -n "$DB_WIRED_IF" ] && [ -n "$DB_WIFI_IF" ] && \
     [ -n "$DB_WIRED_IP" ] && [ -n "$DB_WIFI_IP" ]; then
    break
  fi
  sleep 3
  elapsed=$((elapsed + 3))
done

db_detect
if db_validate 2>/dev/null; then
  echo "speedbond autostart: both links detected after ${elapsed}s. Enabling..."
  bash "$SCRIPT_DIR/setup.sh"
else
  echo "speedbond autostart: WARNING - could not find both links after ${MAX_WAIT}s;" >&2
  echo "                      leaving routing untouched (nothing was changed)." >&2
fi

# Always exit 0 so a missing link never marks the boot as failed.
exit 0