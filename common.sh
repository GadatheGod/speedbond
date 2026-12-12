#!/usr/bin/env bash
# common.sh - shared config & interface detection for speedbond.
# Sourced by setup.sh / teardown.sh / status.sh / bench.sh.
#
# You can override auto-detected values by exporting these before running,
# or by editing the defaults below:
#   DB_WIRED_IF  wired interface (Ethernet)   e.g. eth0
#   DB_WIFI_IF     wireless interface (Wi-Fi)   e.g. wlan0

# ---------- Tunables (edit if needed) ----------
DB_TABLE_WIRED=100
DB_TABLE_WIFI=200
DB_MARK_WIRED=0x1
DB_MARK_WIFI=0x2

# ip-rule priorities (lower = evaluated first). Keep fwmark above source rules.
DB_PREF_FWMARK_WIRED=100
DB_PREF_FWMARK_WIFI=101
DB_PREF_SRC_WIRED=110
DB_PREF_SRC_WIFI=111

# Subnet to exclude from balancing (LAN / local traffic). Adjust if your LAN differs.
DB_LAN_SUBNET="192.168.0.0/16"

# ---------- Overridable interface selection ----------
DB_WIRED_IF="${DB_WIRED_IF:-}"
DB_WIFI_IF="${DB_WIFI_IF:-}"

# Populated by db_detect()
DB_WIRED_IP=""
DB_WIFI_IP=""
DB_GW_WIRED=""
DB_GW_WIFI=""

# ---------- Helpers ----------
# Global dry-run flag; set by setup/teardown. When 1, mutations are echoed only.
DB_DRY_RUN="${DB_DRY_RUN:-0}"

# Echo-or-execute wrapper so --dry-run never touches the system.
# On real failure, report the exact command that failed (helps debugging under
# `set -e`, which would otherwise abort silently).
db_run() {
  if [ "$DB_DRY_RUN" -eq 1 ]; then
    echo "  [dry-run] $*"
  else
    "$@" || { echo "  [error] command failed: $*" >&2; return 1; }
  fi
}

db_require_root() {
  if [ "$(id -u)" -ne 0 ]; then
    echo "ERROR: this script must be run with sudo (it changes routing/firewall)." >&2
    exit 1
  fi
}

db_have_cmd() { command -v "$1" >/dev/null 2>&1; }

# Detect wired (Ethernet) + wireless (Wi-Fi) interfaces that hold an IPv4 address
# and carry a default route.
db_detect() {
  local i ip4 gw
  for i in $(ls /sys/class/net/ 2>/dev/null | grep -vE '^(lo|docker|veth|br-|virbr|tap|tun|wg)'); do
    ip4=$(ip -4 -o addr show "$i" 2>/dev/null | awk '{print $4}' | head -1 | cut -d/ -f1)
    [ -z "$ip4" ] && continue
    # Only consider interfaces that actually have a default route
    gw=$(ip route show default dev "$i" 2>/dev/null | awk '{print $3}' | head -1)
    [ -z "$gw" ] && continue
    if [ -d "/sys/class/net/$i/wireless" ]; then
      if [ -z "$DB_WIFI_IF" ]; then DB_WIFI_IF="$i"; DB_WIFI_IP="$ip4"; DB_GW_WIFI="$gw"; fi
    else
      if [ -z "$DB_WIRED_IF" ]; then DB_WIRED_IF="$i"; DB_WIRED_IP="$ip4"; DB_GW_WIRED="$gw"; fi
    fi
  done
}

db_validate() {
  local ok=1
  if [ -z "$DB_WIRED_IF" ] || [ -z "$DB_WIRED_IP" ]; then
    echo "ERROR: could not detect the wired (Ethernet) interface." >&2; ok=0
  fi
  if [ -z "$DB_WIFI_IF" ] || [ -z "$DB_WIFI_IP" ]; then
    echo "ERROR: could not detect the wireless (Wi-Fi) interface." >&2; ok=0
  fi
  if [ "$ok" -eq 0 ]; then
    echo "  Set DB_WIRED_IF / DB_WIFI_IF in common.sh (or export them) and retry." >&2
    return 1
  fi
  return 0
}

db_summary() {
  echo "  Wired (eth)   : $DB_WIRED_IF  ip=$DB_WIRED_IP  gw=$DB_GW_WIRED  table=$DB_TABLE_WIRED  mark=$DB_MARK_WIRED"
  echo "  Wi-Fi (wlan)  : $DB_WIFI_IF  ip=$DB_WIFI_IP  gw=$DB_GW_WIFI  table=$DB_TABLE_WIFI  mark=$DB_MARK_WIFI"
}

# Remove every speedbond artefact (ip rules, routing tables, iptables chain).
# Safe to call when nothing is configured (all deletions are best-effort).
# Priority-based rule deletion makes this independent of current IP addresses.
db_cleanup() {
  local p
  # ip rules we installed (by priority)
  for p in "$DB_PREF_FWMARK_WIRED" "$DB_PREF_FWMARK_WIFI" "$DB_PREF_SRC_WIRED" "$DB_PREF_SRC_WIFI"; do
    db_run ip rule del priority "$p" 2>/dev/null || true
  done
  # Routing tables
  db_run ip route flush table "$DB_TABLE_WIRED" 2>/dev/null || true
  db_run ip route flush table "$DB_TABLE_WIFI" 2>/dev/null || true
  # iptables mangle chain + hook
  if db_have_cmd iptables; then
    db_run iptables -t mangle -D OUTPUT -j DUALBAL 2>/dev/null || true
    db_run iptables -t mangle -F DUALBAL 2>/dev/null || true
    db_run iptables -t mangle -X DUALBAL 2>/dev/null || true
  fi
}