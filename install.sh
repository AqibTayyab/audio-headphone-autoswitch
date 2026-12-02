#!/usr/bin/env bash
# Installs auto-audio.sh to ~/.local/bin, starts it at every login, and starts it now.
# Run from inside this folder:  ./install.sh
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEST="$HOME/.local/bin/auto-audio.sh"

pkill -f auto-audio.sh 2>/dev/null || true
rm -f "$HOME/auto-audio.sh"          # old location used by earlier versions

mkdir -p "$HOME/.local/bin" "$HOME/.config/autostart"
install -m 755 "$HERE/auto-audio.sh" "$DEST"

cat > "$HOME/.config/autostart/auto-audio.desktop" <<DESKTOP
[Desktop Entry]
Type=Application
Name=Auto Audio Switch
Exec=bash -c "sleep 5 && $DEST"
Terminal=false
X-GNOME-Autostart-enabled=true
DESKTOP

nohup "$DEST" > /dev/null 2>&1 &
sleep 2

echo "Installed: $DEST"
echo "Running now? -> pgrep -f auto-audio.sh  (should print a number)"
pgrep -f auto-audio.sh || echo "NOT running - see README.md troubleshooting"
