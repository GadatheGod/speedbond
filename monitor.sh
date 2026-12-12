#!/usr/bin/env bash
# monitor.sh - keep speedbond active ONLY while BOTH links are healthy.
#
# Runs as a systemd service (or manually as root). Every CHECK_INTERVAL it:
#   * both links up + reachable  -> make sure speedbond setup is applied
#   * either link down           -> remove the setup so all traffic uses the
#                                   single healthy link (normal routing)
#
# It uses hysteresis (STABLE_NEEDED) so a flapping link doesn't cause churn.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=common.sh
source "$SCRIPT_DIR/common.sh"

CHECK_INTERVAL="${SPEEDBOND_INTERVAL:-15}"   # seconds between checks
STABLE_NEEDED=2                              # consecutive checks before acting
ONCE=0
[ "${1:-}" = "--once" ] && ONCE=1

# Is a given link usable right now?
#  1) interface has an IPv4 address, 2) its gateway answers, 3) internet works via it.
link_healthy() {
  local iface="$1" gw="$2"
  ip -4 -o addr show dev "$iface" 2>/dev/null | grep -q 'inet ' || return 1
  ping -c1 -W2 "$gw" >/dev/null 2>&1 || return 1
  curl -s --interface "$iface" --max-time 6 -o /dev/null https://api.ipify.org >/dev/null 2>&1 || return 1
  return 0
}

# Is the balancing currently applied? (DUALBAL chain exists)
setup_active() {
  iptables -t mangle -L DUALBAL -n >/dev/null 2>&1
}

echo "speedbond monitor: checking every ${CHECK_INTERVAL}s (both-links-required mode)."

want_both=0
want_single=0

while true; do
  db_detect
  both_ok=0
  if db_validate >/dev/null 2>&1 \
     && link_healthy "$DB_WIRED_IF" "$DB_GW_WIRED" \
     && link_healthy "$DB_WIFI_IF" "$DB_GW_WIFI"; then
    both_ok=1
  fi

  if [ "$both_ok" -eq 1 ]; then
    want_both=$((want_both + 1)); want_single=0
    if [ "$want_both" -ge "$STABLE_NEEDED" ]; then
      if ! setup_active; then
        echo "[$(date '+%H:%M:%S')] Both links healthy -> enabling speedbond."
        if ! bash "$SCRIPT_DIR/setup.sh"; then
          echo "  [!] setup.sh reported an error (full output above)."
        fi
      fi
      want_both=0
    fi
  else
    want_single=$((want_single + 1)); want_both=0
    if [ "$want_single" -ge "$STABLE_NEEDED" ]; then
      if setup_active; then
        echo "[$(date '+%H:%M:%S')] A link is down -> disabling speedbond; using the healthy link only."
        bash "$SCRIPT_DIR/teardown.sh" >/dev/null 2>&1 || echo "  teardown failed (see: journalctl -u speedbond-monitor)"
      fi
      want_single=0
    fi
  fi

  [ "$ONCE" -eq 1 ] && break
  sleep "$CHECK_INTERVAL"
done