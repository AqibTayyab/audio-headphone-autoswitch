#!/usr/bin/env bash
# Stops and removes the auto-switch completely, then resets to speakers + built-in mic.
# Uses the same settings as auto-audio.sh (AUTO_AUDIO_* variables).
pkill -f auto-audio.sh 2>/dev/null || true
rm -f "$HOME/.local/bin/auto-audio.sh" "$HOME/auto-audio.sh" "$HOME/.config/autostart/auto-audio.desktop"

SINK=$(pactl list short sinks   | awk -v p="${AUTO_AUDIO_SINK_PATTERN:-alsa_output.pci-0000_00_1b.0.analog-stereo}" '$2 ~ p {print $2; exit}')
SRC=$(pactl list short sources  | awk -v p="${AUTO_AUDIO_SRC_PATTERN:-alsa_input.pci-0000_00_1b.0.analog-stereo}"  '$2 ~ p {print $2; exit}')
[ -n "$SINK" ] && pactl set-sink-port   "$SINK" "${AUTO_AUDIO_OUT_SPK:-analog-output-speaker}"
[ -n "$SRC"  ] && pactl set-source-port "$SRC"  "${AUTO_AUDIO_IN_INT:-analog-input-internal-mic}"

echo "Removed. Audio reset to speakers + internal mic."
