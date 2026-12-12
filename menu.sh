#!/usr/bin/env bash
# menu.sh - simple interactive control panel for speedbond.
# Launched from the Ubuntu menu entry, or run directly in a terminal.
cd "$(dirname "$0")" || exit 1

while true; do
  clear 2>/dev/null || true
  echo "=============================================="
  echo "           speedbond  control panel"
  echo "=============================================="
  echo "  1) Show status"
  echo "  2) Enable now   (run setup)"
  echo "  3) Disable      (run teardown)"
  echo "  4) Run speed benchmark"
  echo "  5) Test MPTCP   (bonus mode)"
  echo "  0) Quit"
  echo "=============================================="
  read -rp "Pick a number: " choice
  case "$choice" in
    1) bash status.sh ;;
    2) sudo bash setup.sh ;;
    3) sudo bash teardown.sh ;;
    4) bash bench.sh ;;
    5) bash mptcp-test.sh ;;
    0) echo "Bye!"; exit 0 ;;
    *) echo "Invalid choice." ;;
  esac
  echo
  read -rp "Press Enter to go back to the menu..." _
done