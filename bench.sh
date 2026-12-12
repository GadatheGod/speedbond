#!/usr/bin/env bash
# bench.sh - measure single-link and combined throughput.
# No sudo required. Uses curl bound to each interface.
#
# Usage:
#   bash bench.sh                 # single-link (wired, Wi-Fi) + combined
#   bash bench.sh --auto [N]      # N unbound parallel downloads (tests balancing)
#   bash bench.sh --size 50000000 --url <URL>
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=common.sh
source "$SCRIPT_DIR/common.sh"
db_detect

# ---- options ----
SIZE=50000000   # bytes to download per stream
URL="https://speed.cloudflare.com/__down?bytes=${SIZE}"
MAXTIME=60
AUTO=0
NPAR=8
while [ $# -gt 0 ]; do
  case "$1" in
    --auto) AUTO=1; shift
            if [ $# -gt 0 ] && [[ "$1" =~ ^[0-9]+$ ]]; then NPAR="$1"; shift; fi ;;
    --size) SIZE="$2"; URL="https://speed.cloudflare.com/__down?bytes=${SIZE}"; shift 2 ;;
    --url)  URL="$2"; shift 2 ;;
    -h|--help)
      echo "Usage: bash bench.sh [--auto [N]] [--size BYTES] [--url URL]"; exit 0 ;;
    *) echo "Unknown option: $1" >&2; exit 1 ;;
  esac
done

hr(){ printf '%s\n' "------------------------------------------------------------"; }

# Run one download bound to an interface; print "speed_Bps".
measure_bound() {
  local iface="$1"
  curl -s --interface "$iface" -o /dev/null --max-time "$MAXTIME" \
       -w '%{speed_download}' "$URL" 2>/dev/null || echo 0
}

# Convert bytes/sec -> MB/s (decimal) with 2 decimals.
mps(){ awk -v b="$1" 'BEGIN{printf "%.2f", b/1000000}'; }

echo "== speedbond benchmark =="
echo "  test size : $SIZE bytes per stream"
echo "  url       : $URL"
echo "  Wired    : $DB_WIRED_IF"
echo "  Wi-Fi    : $DB_WIFI_IF"
echo

if [ "$AUTO" -eq 1 ]; then
  hr; echo "AUTO mode: $NPAR unbound parallel downloads (exercises load balancing)"; hr
  pids=(); start=$(date +%s.%N)
  for i in $(seq 1 "$NPAR"); do
    curl -s -o /dev/null --max-time "$MAXTIME" "$URL" &
    pids+=($!)
  done
  for p in "${pids[@]}"; do wait "$p"; done
  end=$(date +%s.%N)
  elapsed=$(awk -v a="$start" -v b="$end" 'BEGIN{printf "%.2f", b-a}')
  total_mb=$(awk -v n="$NPAR" -v s="$SIZE" 'BEGIN{printf "%.1f", n*s/1000000}')
  agg=$(awk -v n="$NPAR" -v s="$SIZE" -v e="$elapsed" 'BEGIN{printf "%.2f", (n*s/1000000)/e}')
  echo "  downloaded ${total_mb} MB in ${elapsed}s"
  echo "  aggregate throughput: ${agg} MB/s"
  echo "  (with balancing ON this should approach the sum of both links)"
  exit 0
fi

hr; echo "Single-link speeds"; hr
a=$(measure_bound "$DB_WIRED_IF")
printf '  Wired (%s): %s MB/s\n' "$DB_WIRED_IF" "$(mps "$a")"
c=$(measure_bound "$DB_WIFI_IF")
printf '  Wi-Fi  (%s): %s MB/s\n' "$DB_WIFI_IF" "$(mps "$c")"
echo

hr; echo "Combined (both links in parallel)"; hr
start=$(date +%s.%N)
measure_bound "$DB_WIRED_IF" > /tmp/db_airel.speed & pidA=$!
measure_bound "$DB_WIFI_IF"    > /tmp/db_act.speed    & pidC=$!
wait "$pidA"; wait "$pidC"
end=$(date +%s.%N)
a=$(cat /tmp/db_airel.speed 2>/dev/null || echo 0)
c=$(cat /tmp/db_act.speed 2>/dev/null || echo 0)
rm -f /tmp/db_airel.speed /tmp/db_act.speed
elapsed=$(awk -v s="$start" -v e="$end" 'BEGIN{printf "%.2f", e-s}')
combined=$(awk -v x="$a" -v y="$c" 'BEGIN{printf "%.2f", (x+y)/1000000}')
printf '  Wired stream : %s MB/s\n' "$(mps "$a")"
printf '  Wi-Fi stream    : %s MB/s\n' "$(mps "$c")"
printf '  COMBINED      : %s MB/s  (target ~22)\n' "$combined"
echo
echo "Tip: with balancing ON, multi-connection downloads (download managers,"
echo "     torrents) will automatically spread across both links to reach the"
echo "     combined rate. Verify distribution with: sudo bash status.sh"