#!/usr/bin/env bash
# teardown.sh - remove everything setup.sh added and restore normal routing.
# Usage:  sudo bash teardown.sh [--dry-run]
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=common.sh
source "$SCRIPT_DIR/common.sh"

DRY_RUN=0
for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=1 ;;
    -h|--help) echo "Usage: sudo bash teardown.sh [--dry-run]"; exit 0 ;;
    *) echo "Unknown option: $arg" >&2; exit 1 ;;
  esac
done

DB_DRY_RUN="$DRY_RUN"
run() { db_run "$@"; }

if [ "$DRY_RUN" -eq 0 ]; then
  db_require_root
fi

echo "== speedbond teardown =="
db_detect 2>/dev/null || true   # populate table/mark vars for cleanup
db_cleanup
echo "Removed speedbond ip rules, routing tables, and iptables chain."
echo "Your default routing is back to normal (main table)."
echo
echo "Note: /etc/iproute2/rt_tables may still list 'wired'/'wifi' names;"
echo "      they are harmless. Remove them manually if you want."