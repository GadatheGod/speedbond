#!/usr/bin/env bash
# setup.sh - enable speedbond: per-ISP policy routing + TCP connection load balancing.
# Usage:  sudo bash setup.sh [--dry-run] [--no-balance]
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=common.sh
source "$SCRIPT_DIR/common.sh"

DRY_RUN=0
ENABLE_BALANCE=1
for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=1 ;;
    --no-balance) ENABLE_BALANCE=0 ;;
    -h|--help)
      echo "Usage: sudo bash setup.sh [--dry-run] [--no-balance]"
      echo "  --dry-run     print the commands instead of applying them"
      echo "  --no-balance  set up routing only, skip the load-balancing rules"
      exit 0 ;;
    *) echo "Unknown option: $arg" >&2; exit 1 ;;
  esac
done

DB_DRY_RUN="$DRY_RUN"
run() { db_run "$@"; }

if [ "$DRY_RUN" -eq 0 ]; then
  db_require_root
fi

echo "== speedbond setup =="
db_detect
db_validate
db_summary
echo

# Start from a clean slate so the script is idempotent.
echo "-- clearing any previous speedbond config --"
db_cleanup

# Friendly table names (cosmetic only - numeric table IDs work without them).
# Never let this abort the setup: tolerate a missing dir / write failure.
echo "-- registering table names (optional) --"
if [ -d /etc/iproute2 ]; then
  if ! grep -qE "^${DB_TABLE_WIRED}[[:space:]]" /etc/iproute2/rt_tables 2>/dev/null; then
    run sh -c "echo '${DB_TABLE_WIRED} wired' >> /etc/iproute2/rt_tables" || echo "  [warn] could not write rt_tables (harmless)"
  fi
  if ! grep -qE "^${DB_TABLE_WIFI}[[:space:]]" /etc/iproute2/rt_tables 2>/dev/null; then
    run sh -c "echo '${DB_TABLE_WIFI} wifi' >> /etc/iproute2/rt_tables" || echo "  [warn] could not write rt_tables (harmless)"
  fi
else
  echo "  [warn] /etc/iproute2 not present; skipping table names (harmless)."
fi

# Per-ISP routing tables. 'src' pins the source IP so replies return correctly.
echo "-- creating routing tables --"
run ip route replace default via "$DB_GW_WIRED" dev "$DB_WIRED_IF" src "$DB_WIRED_IP" table "$DB_TABLE_WIRED"
run ip route replace default via "$DB_GW_WIFI"    dev "$DB_WIFI_IF"    src "$DB_WIFI_IP"    table "$DB_TABLE_WIFI"

# Policy rules. fwmark rules (higher priority) distribute NEW connections;
# source rules keep every later packet of a connection on the same link.
echo "-- adding policy rules --"
run ip rule add pref "$DB_PREF_FWMARK_WIRED" fwmark "$DB_MARK_WIRED/0xffffffff" lookup "$DB_TABLE_WIRED"
run ip rule add pref "$DB_PREF_FWMARK_WIFI"    fwmark "$DB_MARK_WIFI/0xffffffff"    lookup "$DB_TABLE_WIFI"
run ip rule add pref "$DB_PREF_SRC_WIRED"    from "$DB_WIRED_IP" lookup "$DB_TABLE_WIRED"
run ip rule add pref "$DB_PREF_SRC_WIFI"       from "$DB_WIFI_IP"    lookup "$DB_TABLE_WIFI"

# Load balancing: alternate new TCP connections across the two links.
if [ "$ENABLE_BALANCE" -eq 1 ]; then
  echo "-- adding TCP load balancing (mangle/DUALBAL) --"
  run iptables -t mangle -N DUALBAL
  # Never balance local/LAN traffic.
  run iptables -t mangle -A DUALBAL -d "$DB_LAN_SUBNET" -j RETURN
  # Alternate new connections (SYN) between the wired and wireless links.
  run iptables -t mangle -A DUALBAL -p tcp --syn -m statistic --mode nth --every 2 --packet 0 -j MARK --set-mark "$DB_MARK_WIRED"
  run iptables -t mangle -A DUALBAL -p tcp --syn -m statistic --mode nth --every 2 --packet 1 -j MARK --set-mark "$DB_MARK_WIFI"
  # Stamp the mark onto the whole CONNECTION (connmark), then restore it for
  # every later packet of that connection. Without this, only the SYN was
  # marked, so the reply/data packets could be re-routed out the OTHER link
  # (asymmetric routing) and the far end would reset the connection.
  run iptables -t mangle -A DUALBAL -m mark --mark "$DB_MARK_WIRED/0xffffffff" -j CONNMARK --set-xmark "$DB_MARK_WIRED/0xffffffff"
  run iptables -t mangle -A DUALBAL -m mark --mark "$DB_MARK_WIFI/0xffffffff"    -j CONNMARK --set-xmark "$DB_MARK_WIFI/0xffffffff"
  run iptables -t mangle -A DUALBAL -j CONNMARK --restore-mark
  run iptables -t mangle -A OUTPUT -j DUALBAL
else
  echo "-- skipping load balancing (--no-balance) --"
fi

echo
echo "== done =="
echo "Routing + balancing are active. Verify with:  bash status.sh"
echo "Measure speed with:                           bash bench.sh"
echo "To undo everything:                           sudo bash teardown.sh"