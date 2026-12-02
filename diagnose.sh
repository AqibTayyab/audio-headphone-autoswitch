#!/bin/bash
# Collects audio diagnostics into one text file you can attach to a bug report.
# Run with the headphone wire PLUGGED IN, then again UNPLUGGED, and attach both.
#   bash diagnose.sh plugged
#   bash diagnose.sh unplugged
LABEL="${1:-run}"
CARD="${AUTO_AUDIO_CARD:-PCH}"
OUT="$HOME/audio-diagnostics-$LABEL.txt"

{
echo "=== $(date) | label: $LABEL ==="
echo; echo "--- machine / kernel ---"
cat /sys/class/dmi/id/sys_vendor /sys/class/dmi/id/product_name 2>/dev/null
uname -r
echo; echo "--- sound cards ---"
cat /proc/asound/cards
echo; echo "--- capture devices ---"
arecord -l
echo; echo "--- loaded sound modules ---"
lsmod | grep snd_hda
echo; echo "--- ALSA jack controls (card $CARD) ---"
amixer -c "$CARD" contents | grep -i -A3 jack
echo; echo "--- capture switch / volume ---"
amixer -c "$CARD" contents | grep -i -A3 capture
echo; echo "--- default source / sink ---"
pactl get-default-source
pactl get-default-sink
echo; echo "--- pactl short sources / sinks ---"
pactl list short sources
pactl list short sinks
echo; echo "--- sources: name, active port, ports ---"
pactl list sources | grep -E "Name:|Active Port|analog-input|Mute:|Volume:"
echo; echo "--- sinks: name, active port, ports ---"
pactl list sinks | grep -E "Name:|Active Port|analog-output"
echo; echo "--- wpctl status (sources) ---"
wpctl status | grep -A6 "Sources:"
echo; echo "--- PipeWire default metadata ---"
pw-metadata -n default
echo; echo "--- is the switch script running? ---"
pgrep -af auto-audio.sh || echo "NOT RUNNING"
echo; echo "--- autostart file ---"
cat "$HOME/.config/autostart/auto-audio.desktop" 2>/dev/null || echo "MISSING"
echo; echo "--- installed script (first 60 lines) ---"
head -n 60 "$HOME/.local/bin/auto-audio.sh" 2>/dev/null || echo "MISSING"
echo; echo "--- recent sound kernel messages ---"
sudo dmesg 2>/dev/null | grep -i -E "snd|hda|alc3661|codec" | tail -n 30
} > "$OUT" 2>&1

echo "Saved to: $OUT"
echo "Check it for anything private, then attach it to your issue."
