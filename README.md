<div align="center">

<img src="assets/banner.svg" alt="audio-headphone-autoswitch: Plug in headphones, sound follows. Unplug, it comes back." width="100%">

**For laptops where Linux Mint never notices the headphone jack.**

![license: MIT](https://img.shields.io/badge/license-MIT-3fb950?style=flat-square) ![platform: Linux Mint 22](https://img.shields.io/badge/platform-Linux%20Mint%2022-87cf3e?style=flat-square&logo=linuxmint&logoColor=white) ![audio: PipeWire](https://img.shields.io/badge/audio-PipeWire-ff6ac1?style=flat-square) ![shell: bash](https://img.shields.io/badge/shell-bash-4eaa25?style=flat-square&logo=gnubash&logoColor=white)

[Install](#install) · [Usage](#what-it-does) · [Troubleshooting](#5-troubleshooting) · [License](#license) · [Issues](https://github.com/AqibTayyab/audio-headphone-autoswitch/issues)

</div>

---

## ✨ Highlights

- 🎧 **Reads the ALSA jack control directly**, because the card never reports plug events to PipeWire
- 🎤 **Microphone stays alive:** switches to the external mic only when the separate mic jack is in use
- 🩹 **Self-heals** the classic "No microphone found" state (default input stuck on the speaker `.monitor`)
- 🔧 **Configurable:** every card, jack and port name is a variable, with a guide for adapting it to your laptop

Written after three separate root causes were tracked down. They are all documented below, along with the dead ends.

---

Automatic headphone / speaker / microphone switching for Linux Mint laptops whose sound card does not report plug events to PipeWire.

Plug a wired headset into the headphone jack and sound moves to it; unplug and sound returns to the laptop speakers. The microphone keeps working in both cases.

**Status:** working and confirmed after a reboot (Nov 2026) on the machine below. Other laptops will probably need the settings changed (see [Adapting to another machine](#8-adapting-to-another-machine)).

| Tested on | |
|---|---|
| Laptop | Alienware 14 |
| OS | Linux Mint 22 (Ubuntu 24.04 "noble" base), kernel 7.0.0-42 |
| Audio server | PipeWire (with pipewire-pulse, so `pactl` also works) |
| Sound chip | Realtek ALC3661 (`snd_hda_codec_alc662`) |
| Analog card | ALSA card "PCH" (card 1). Card 0 = Intel HDMI, card 2 = NVIDIA HDMI |

The laptop has **two separate 3.5 mm jacks**: one for headphones, one for a microphone. A single-plug handsfree goes in the **headphone** jack.

## Install

```bash
git clone https://github.com/AqibTayyab/audio-headphone-autoswitch.git
cd audio-headphone-autoswitch
./install.sh
```

This copies `auto-audio.sh` to `~/.local/bin`, adds `~/.config/autostart/auto-audio.desktop` (starts it 5 seconds after login, so PipeWire is ready) and starts it now. Needs `alsa-utils` (`amixer`), `pactl` and `pw-metadata`, all present on a default Mint 22.

Remove everything with `./uninstall.sh` (it also resets output to speakers and input to the built-in mic).

## What it does

A loop that runs once per second and acts only on changes:

| Condition | Action |
|---|---|
| Headphone jack control = on | output port to the headphone port (`analog-output-headphones-2`) |
| Headphone jack control = off | output port to the speaker port (`analog-output-speaker`) |
| Mic jack control = on | input port to the external mic (`analog-input-mic`) |
| Mic jack control = off | input port to the built-in mic (`analog-input-internal-mic`) |
| Default source ends in `.monitor` | reset the default source to the real mic via `pw-metadata` |

All the names are variables at the top of `auto-audio.sh` and can be overridden with `AUTO_AUDIO_*` environment variables.

## 1. The original problem

Mint did not switch audio when a wire was plugged in, so Sound Settings had to be changed by hand every time. Later the microphone also stopped working in apps ("No microphone found" in Chrome). The same wire worked on Windows 10 on this laptop; why Windows differs is **not verified**.

## 2. Root causes found

There were three separate problems that looked like one.

### Cause A: the sound card does not report plug events to PipeWire

`pactl list sinks` / `pactl list sources` showed every headphone port as `availability unknown` and `analog-input-mic` as `not available`. PipeWire had no signal, so it never switched. The ALSA layer **does** expose the plug state as jack controls:

```
amixer -c PCH contents | grep -i -A3 jack
  'Headphone Front Jack'      off
  'Headphone Surround Jack'   on/off  <-- follows the headset plug on this laptop
  'Mic Jack'                  off     (on only when something is in the mic jack)
  'Internal Mic Phantom Jack' on      (always on, built-in mic)
  'Speaker Phantom Jack'      on      (always on, built-in speakers)
```

Watching `Headphone Surround Jack` with `watch` confirmed it flips when the wire is plugged and unplugged. The script reads this control directly.

### Cause B: an early version selected a port with nothing plugged in

The first working version switched the input to `analog-input-mic` whenever the **headphone** jack was plugged in. A single-plug handsfree in the headphone jack does **not** turn `Mic Jack` on, so `analog-input-mic` was an unavailable port. The built-in mic was switched off, PipeWire dropped its default source, and apps said "No microphone found".

Fix: switch the input to the external mic **only when `Mic Jack` is on**. Otherwise stay on the built-in mic.

### Cause C: default input stuck on the speaker monitor, and mic muted

1. `pactl get-default-source` returned `alsa_output....analog-stereo.monitor`. A `.monitor` device is the loopback of the speakers, not a microphone, so apps recorded system sound (silence).
2. `wpctl status` showed the mic as `[vol: 0.00 MUTED]`.

Fixes used:

```bash
systemctl --user restart pipewire pipewire-pulse wireplumber
wpctl set-mute   @DEFAULT_AUDIO_SOURCE@ 0
wpctl set-volume @DEFAULT_AUDIO_SOURCE@ 1.0
pw-metadata 0 default.audio.source '{"name":"alsa_input.pci-0000_00_1b.0.analog-stereo"}' Spa:String:JSON
```

`wpctl set-default` and `pactl set-default-source` did **not** change the default here, but `pw-metadata ... default.audio.source` did. The metadata showed `default.configured.audio.source` was correct while `default.audio.source` (the active one) pointed at the speakers.

**Why the default drifted onto the monitor is not fully explained.** The likely trigger was the Cause B port problem. The script now checks and repairs this every second as a safety net.

## 3. Verify it works

```bash
pgrep -f auto-audio.sh               # prints a number = running
pactl get-default-source             # must start with alsa_input, NOT end in .monitor
wpctl status | grep -A2 "Sources:"   # mic must show vol: 1.00 and no MUTED
```

Then plug the wire in and play a video (sound in the headset), speak (mic works), unplug (sound back on speakers, mic still works).

## 4. Known limits (not bugs)

- **With the wire in the headphone jack, your voice goes through the laptop's built-in mic, not the headset's own mic.** The headset mic only works from the separate mic jack. A single-plug (TRRS) headset needs a TRRS-to-dual-3.5 mm splitter to use both jacks. With a splitter `Mic Jack` should turn on and the script should switch the input automatically. **This was never tested.**
- The script polls once per second, so switching can take 1-2 seconds.
- Default values are specific to the tested laptop.
- Confirmed to survive a reboot. Behavior after major PipeWire or kernel updates is unknown.

## 5. Troubleshooting

| Symptom | Check / fix |
|---|---|
| No automatic switching | `pgrep -f auto-audio.sh` prints nothing: run `./install.sh`; check `cat ~/.config/autostart/auto-audio.desktop` |
| "No microphone found" / flat level bar | `pactl get-default-source` ends in `.monitor`: run the `pw-metadata` command from Cause C; check `wpctl status` for `MUTED` |
| Mic muted | `wpctl set-mute @DEFAULT_AUDIO_SOURCE@ 0 && wpctl set-volume @DEFAULT_AUDIO_SOURCE@ 1.0` |
| `Failure: No such entity` from `pactl set-*-port` | The device name changed (for example gained `.3`). Check `pactl list short sources` / `sinks`. The script looks names up each loop |
| `amixer: Cannot find the given element` | Missing `iface=CARD`. Use `amixer -c PCH cget iface=CARD,name='Headphone Surround Jack'` |
| Sound stays on headphones after unplugging | If that command says `values=on` with nothing plugged in, the jack sensor is stuck (hardware) |
| PipeWire seems broken | `systemctl --user restart pipewire pipewire-pulse wireplumber` |
| Quick manual fix | Sound Settings, Output: Speakers; Input: Internal Microphone |

Stop the script: `pkill -f auto-audio.sh`. Start it: `nohup ~/.local/bin/auto-audio.sh > /dev/null 2>&1 &`.

## 6. Reporting a problem

Run `./diagnose.sh plugged` with the wire in and `./diagnose.sh unplugged` with it out. Each writes `~/audio-diagnostics-<label>.txt` (laptop model, sound cards, jack states, PipeWire ports and defaults, whether the script runs, recent kernel audio messages). Read the files for anything private, then attach them to an issue along with your laptop model.

## 7. Undo everything

```bash
./uninstall.sh
```

or by hand:

```bash
pkill -f auto-audio.sh
rm -f ~/.local/bin/auto-audio.sh ~/.config/autostart/auto-audio.desktop
```

## 8. Adapting to another machine

The defaults come from one laptop. On a different computer:

1. **Find the sound card:** `cat /proc/asound/cards` (the analog one, not HDMI).
2. **Find which jack control follows the plug:**
   `amixer -c <card> contents | grep -i -A3 jack`, then
   `watch -n1 "amixer -c <card> contents | grep -A2 -i jack"`, plug and unplug the wire, and see which entry flips.
3. **Find device and port names:**
   `pactl list sinks | grep -E "Name:|Active Port|analog-output"` and
   `pactl list sources | grep -E "Name:|Active Port|analog-input"`.
4. Set the values at the top of `auto-audio.sh` (or the `AUTO_AUDIO_*` variables: `CARD`, `HP_JACK`, `MIC_JACK`, `OUT_HP`, `OUT_SPK`, `IN_MIC`, `IN_INT`, `SINK_PATTERN`, `SRC_PATTERN`), then run `./install.sh` again.
5. `hdajackretask` (package `alsa-tools-gui`) can show the codec pins. Use it **only to look**; do not apply changes unless you understand them.

## 9. Dead ends (so nobody repeats them)

1. **Wrong port name.** The first script searched `analog-input-headset-mic`. This laptop only has `analog-input-mic` and `analog-input-internal-mic`.
2. **Relying on PipeWire availability flags.** They are `unknown` / `not available` here, so a script waiting on them never fires. Read the ALSA jack control instead.
3. **Wrong card.** `amixer -c 0` is HDMI here. Using the card name `PCH` avoids number mix-ups.
4. **Missing `iface=CARD`** in `amixer cget`.
5. **Hard-coded device name.** It became `alsa_input...analog-stereo.3` after PipeWire restarts. Look it up dynamically.
6. **Switching input on the headphone jack** (Cause B). Switch on `Mic Jack` only.
7. **Blaming the script for "No microphone found"** when the default was the `.monitor` and the mic was muted. Stopping the script did not change the default.
8. **`wpctl set-default` and `pactl set-default-source` did not stick.** `pw-metadata 0 default.audio.source ...` did.
9. The first guess that drivers were missing was wrong. The driver was loaded and `dmesg` showed both mics detected.
10. `dmesg` contained `hda-codec: reconfiguring`, which can come from `hdajackretask`. Whether a pin change was ever applied is unknown. No pin retasking is part of the working setup.

## 10. Unverified

- Why Windows 10 handled the same wire differently.
- Exactly why the default input drifted to the `.monitor` in the first place.
- Whether the headset's own mic works from the mic jack (needs a splitter).
- Behavior after future kernel or PipeWire updates.

## License

MIT. See [LICENSE](LICENSE).

---

---

---

<div align="center">

<sub>Made by [Muhammad Aqib Tayyab](https://github.com/AqibTayyab) · Something behave differently on your laptop? [Open an issue](https://github.com/AqibTayyab/audio-headphone-autoswitch/issues) · ⭐ A star helps other Mint users find it</sub>

</div>
