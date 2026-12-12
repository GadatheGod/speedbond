#!/usr/bin/env bash
# status.sh - read-only snapshot of the speedbond configuration. No sudo needed
# for routing; firewall listing may require sudo on some systems.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=common.sh
source "$SCRIPT_DIR/common.sh"
db_detect

hr(){ printf '%s\n' "------------------------------------------------------------"; }

echo "== speedbond status =="
db_summary
echo

hr; echo "ip rules (speedbond + defaults)"; hr
ip rule show | sed 's/^/  /'
echo

hr; echo "routing table $DB_TABLE_WIRED (wired)"; hr
ip route show table "$DB_TABLE_WIRED" 2>/dev/null | sed 's/^/  /' || echo "  (empty)"
echo
hr; echo "routing table $DB_TABLE_WIFI (wifi)"; hr
ip route show table "$DB_TABLE_WIFI" 2>/dev/null | sed 's/^/  /' || echo "  (empty)"
echo

hr; echo "iptables mangle DUALBAL chain (may need sudo)"; hr
if iptables -t mangle -L DUALBAL -n -v 2>/dev/null | sed 's/^/  /'; then
  :
else
  echo "  (could not read - try: sudo bash status.sh)"
fi
echo

hr; echo "public IP per interface"; hr
for pair in "Wired:$DB_WIRED_IF" "Wi-Fi:$DB_WIFI_IF"; do
  name="${pair%%:*}"; iface="${pair##*:}"
  pub=$(curl -s --interface "$iface" --max-time 8 https://api.ipify.org 2>/dev/null || echo "unreachable")
  printf '  %-7s (%s): %s\n' "$name" "$iface" "$pub"
done
echo

hr; echo "MPTCP"; hr
echo "  enabled=$(cat /proc/sys/net/mptcp/enabled 2>/dev/null || echo '?')  (1 = kernel multipath TCP on)"
echo "  active MPTCP sockets:"; ss -M 2>/dev/null | sed 's/^/    /' | head -10