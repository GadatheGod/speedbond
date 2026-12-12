#!/usr/bin/env bash
# install-menu.sh - add a "speedbond" entry to the Ubuntu application menu.
# No sudo needed (installs into your own ~/.local/share/applications).
#
# Usage:
#   bash install-menu.sh            # add to menu
#   bash install-menu.sh --remove   # remove from menu
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_DIR="$HOME/.local/share/applications"
DESKTOP="$APP_DIR/speedbond.desktop"
MENU="$SCRIPT_DIR/menu.sh"

REMOVE=0
for a in "$@"; do
  case "$a" in
    --remove) REMOVE=1 ;;
    -h|--help) echo "Usage: bash install-menu.sh [--remove]"; exit 0 ;;
    *) echo "Unknown option: $a" >&2; exit 1 ;;
  esac
done

if [ "$REMOVE" -eq 1 ]; then
  rm -f "$DESKTOP"
  command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "$APP_DIR" 2>/dev/null
  echo "speedbond removed from the application menu."
  exit 0
fi

chmod +x "$MENU" 2>/dev/null || true

# Find a terminal emulator and build the command that opens menu.sh in it.
EXEC_LINE=""
if command -v gnome-terminal    >/dev/null 2>&1; then EXEC_LINE="gnome-terminal --title=speedbond -- $MENU"
elif command -v xfce4-terminal  >/dev/null 2>&1; then EXEC_LINE="xfce4-terminal --title=speedbond -x $MENU"
elif command -v konsole         >/dev/null 2>&1; then EXEC_LINE="konsole --title speedbond -e $MENU"
elif command -v mate-terminal   >/dev/null 2>&1; then EXEC_LINE="mate-terminal --title=speedbond -- $MENU"
elif command -v terminator      >/dev/null 2>&1; then EXEC_LINE="terminator --title=speedbond -x $MENU"
elif command -v x-terminal-emulator >/dev/null 2>&1; then EXEC_LINE="x-terminal-emulator -e $MENU"
elif command -v xterm           >/dev/null 2>&1; then EXEC_LINE="xterm -e $MENU"
fi

mkdir -p "$APP_DIR"

if [ -n "$EXEC_LINE" ]; then
  cat > "$DESKTOP" <<EOF
[Desktop Entry]
Type=Application
Name=speedbond
GenericName=Dual-Internet booster
Comment=Use two internet connections together for faster downloads
Exec=$EXEC_LINE
Icon=network-wired
Terminal=false
Categories=Network;Internet;
Keywords=internet;speed;download;network;boost;
StartupNotify=false
EOF
else
  # No terminal found: fall back to just showing status in a terminal-less way.
  cat > "$DESKTOP" <<EOF
[Desktop Entry]
Type=Application
Name=speedbond
Comment=Use two internet connections together for faster downloads
Exec=$SCRIPT_DIR/status.sh
Icon=network-wired
Terminal=true
Categories=Network;Internet;
StartupNotify=false
EOF
fi

chmod +x "$DESKTOP"
command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "$APP_DIR" 2>/dev/null || true

echo "speedbond added to the application menu."
echo "  Open your Ubuntu 'apps' grid (press the Super/Windows key, type: speedbond)."
echo "  Clicking it opens the speedbond control panel."
echo
echo "To remove it later:  bash install-menu.sh --remove"