#!/bin/bash
# =============================================================================
# auto-audio.sh  -  automatic headphone / speaker / microphone switching
#
# Tested on: Alienware 14, Realtek ALC3661 (ALSA card "PCH"), Linux Mint 22
#            (Ubuntu 24.04 base, PipeWire audio server)
#
# WHY THIS EXISTS
#   On some laptops the sound card does NOT report plug/unplug events to PipeWire
#   (the ports show "availability unknown" / "not available"), so Mint never
#   switched audio by itself. The card DOES expose the plug state at the ALSA
#   level as a "jack" control, so this script reads that directly.
#
# WHAT IT DOES (checks once per second, acts only when something changes)
#   headphone jack on  -> output = headphone port;  off -> speaker port
#   mic jack on        -> input  = external mic port; off -> built-in mic port
#   Also: if PipeWire's default input drifts onto a ".monitor" device (which is
#   the speakers' loopback, not a microphone), it is set back to the real mic.
#
# IMPORTANT BEHAVIOUR
#   The input is switched to "analog-input-mic" ONLY when the separate Mic Jack
#   has something in it. A single-plug handsfree in the headphone hole does NOT
#   turn Mic Jack on, so the laptop's built-in mic stays active in that case.
#   (An earlier version switched input whenever the headphone jack was plugged
#   in. That selected an unavailable port, killed the built-in mic, and made
#   apps report "No microphone found". Do not go back to that logic.)
#
# CONFIGURATION (defaults are for an Alienware 14 / Realtek ALC3661; change them
# for another computer, either by editing the values below or by setting the
# environment variables named on each line). See README.md, "Adapting to another
# machine", for how to find the right values.
# =============================================================================

CARD="${AUTO_AUDIO_CARD:-PCH}"                              # ALSA card name or number (amixer -c ...)
HP_JACK="${AUTO_AUDIO_HP_JACK:-Headphone Surround Jack}"    # ALSA jack control that follows the headphone plug
MIC_JACK="${AUTO_AUDIO_MIC_JACK:-Mic Jack}"                 # ALSA jack control for the separate mic hole
OUT_HP="${AUTO_AUDIO_OUT_HP:-analog-output-headphones-2}"   # PipeWire output port: headphones
OUT_SPK="${AUTO_AUDIO_OUT_SPK:-analog-output-speaker}"      # PipeWire output port: speakers
IN_MIC="${AUTO_AUDIO_IN_MIC:-analog-input-mic}"             # PipeWire input port: external mic
IN_INT="${AUTO_AUDIO_IN_INT:-analog-input-internal-mic}"    # PipeWire input port: built-in mic
SINK_PATTERN="${AUTO_AUDIO_SINK_PATTERN:-alsa_output.pci-0000_00_1b.0.analog-stereo}"
SRC_PATTERN="${AUTO_AUDIO_SRC_PATTERN:-alsa_input.pci-0000_00_1b.0.analog-stereo}"

last=""

# jack "<control name>" -> success if that ALSA jack control reports values=on
# NOTE: iface=CARD is required; without it amixer looks in MIXER and fails.
jack() { amixer -c "$CARD" cget iface=CARD,name="$1" 2>/dev/null | grep -q 'values=on'; }

while true; do
  # Device names can gain a suffix such as ".3" after PipeWire restarts, so
  # they are looked up every loop instead of being hard-coded.
  SINK=$(pactl list short sinks   | awk -v p="$SINK_PATTERN" '$2 ~ p {print $2; exit}')
  SRC=$(pactl list short sources | awk -v p="$SRC_PATTERN"  '$2 ~ p {print $2; exit}')

  if jack "$HP_JACK";  then out=$OUT_HP;  else out=$OUT_SPK; fi
  if jack "$MIC_JACK"; then inp=$IN_MIC; else inp=$IN_INT; fi

  state="$out $inp"
  if [ "$state" != "$last" ]; then
    echo "$state"
    [ -n "$SINK" ] && pactl set-sink-port   "$SINK" "$out"
    [ -n "$SRC" ]  && pactl set-source-port "$SRC"  "$inp"
    last=$state
  fi

  # Self-heal: default input must never stay on a ".monitor" (speaker loopback).
  case "$(pactl get-default-source)" in
    *.monitor) pw-metadata 0 default.audio.source "{\"name\":\"$SRC\"}" Spa:String:JSON >/dev/null ;;
  esac

  sleep 1
done
