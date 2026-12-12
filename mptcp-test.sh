#!/usr/bin/env bash
# mptcp-test.sh - diagnose Multipath TCP (MPTCP) support and optionally probe a
# live MPTCP connection to see whether subforms form across both links.
# No sudo required.
#
# Usage:
#   bash mptcp-test.sh                 # diagnostics only
#   bash mptcp-test.sh <host[:port]>   # also open a connection and watch subflows
set -uo pipefail

hr(){ printf '%s\n' "------------------------------------------------------------"; }

hr; echo "MPTCP kernel support"; hr
if [ -r /proc/sys/net/mptcp/enabled ]; then
  echo "  net.mptcp.enabled = $(cat /proc/sys/net/mptcp/enabled)  (1 = on)"
else
  echo "  /proc/sys/net/mptcp/enabled not found - kernel may lack MPTCP."
fi
echo "  kernel: $(uname -r)"
echo

hr; echo "MPTCP tooling"; hr
for t in "ip" "mptcp" "ss"; do
  if command -v "$t" >/dev/null 2>&1; then echo "  $t: $(command -v $t)"; else echo "  $t: MISSING"; fi
done
echo "  'ip mptcp' subcommand:"
ip mptcp 2>&1 | head -3 | sed 's/^/    /' || true
echo

hr; echo "Path-manager / scheduler settings (if exposed)"; hr
found=0
for f in $(find /sys/kernel/mptcp -maxdepth 4 \( -name '*scheduler*' -o -name '*reordering*' -o -name '*flags*' \) 2>/dev/null | head -10); do
  echo "  $f = $(cat "$f" 2>/dev/null)"; found=1
done
[ "$found" -eq 0 ] && echo "  (no sysfs knobs found; path manager is configured via 'ip mptcp'/netlink)"
echo

hr; echo "Active MPTCP sockets right now"; hr
ss -M 2>/dev/null | sed 's/^/  /' | head -15
echo

TARGET="${1:-}"
if [ -n "$TARGET" ]; then
  hr; echo "Live probe: connecting to $TARGET and watching subflows"; hr
  host="${TARGET%%:*}"; port="${TARGET##*:}"
  [ "$port" = "$host" ] && port=80
  echo "  Starting background connection to $host:$port ..."
  # Hold the connection open briefly while we sample ss -M
  ( exec 3<>"/dev/tcp/$host/$port" 2>/dev/null && sleep 4 ) &
  probe_pid=$!
  sleep 1
  echo "  ss -M snapshot:"
  ss -M 2>/dev/null | sed 's/^/    /' | head -15
  wait "$probe_pid" 2>/dev/null || true
  echo
  echo "  If you see two subflows with different Local/Peer addresses, MPTCP is"
  echo "  bonding across both links for that connection."
else
  hr; echo "No target given - diagnostics only"; hr
  echo "  To probe a live connection, pass an MPTCP-capable server, e.g.:"
  echo "    bash mptcp-test.sh example.com:443"
  echo
  echo "  Notes:"
  echo "   - The SERVER must support MPTCP for any bonding to happen."
  echo "   - The kernel initiates MPTCP automatically when net.mptcp.enabled=1."
  echo "   - Using BOTH interfaces for subflows may require path-manager config."
fi