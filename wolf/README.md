# wolf — game streaming host (+ Eden / Switch custom app)

Self-hosted multi-session game streaming with **[Wolf](https://github.com/games-on-whales/wolf)**
(games-on-whales). Each device that connects gets its own isolated, GPU-accelerated
session — different game per device. Moonlight-compatible. Replaces Apollo/Sunshine
(uses the same ports), and unlike them it actually does isolated multi-session on Linux.

Includes a **custom "Eden (Switch)" app** that streams the Eden Switch emulator —
the fiddly bit, captured here so it's reproducible.

## Files

```
wolf/
├── wolf-up.sh                        # start the Wolf host container (+ installs the udev rule)
├── setup-emulators.sh                # install cores + gamepad autoconfig + Pegasus metadata
├── eden-app.toml                     # "Eden (Switch)" app definition for Wolf's config.toml
├── eden-startup.sh                   # → ~/.config/wolf/eden-startup.sh (symlinked by ../install.sh)
│                                     #   launches Eden inside the Wolf app; has the wayland-0 fix
├── 85-wolf-virtual-inputs.rules      # → /etc/udev/rules.d/  (REQUIRED for gamepads in-game)
└── Wolf-X-Box-One-virtual-pad.cfg    # RetroArch autoconfig for Wolf's virtual controller
```

## Setup on a new machine (Arch/CachyOS, AMD GPU)

### 1. Prereqs
- `docker` running, your user in the `docker` group
- `uinput` + `uhid` kernel modules (wolf-up.sh modprobes them)
- An AMD GPU; confirm its render node: `ls /dev/dri/by-path/*render*` (default assumed `/dev/dri/renderD128`)

### 2. Start Wolf
```sh
./wolf-up.sh                                   # AMD dGPU on renderD128
# WOLF_RENDER_NODE=/dev/dri/renderD129 ./wolf-up.sh   # if a different node
```

### 3. Pair (the gotchas that cost hours)
- Use the **Moonlight** client. **Artemis was rejected** by Wolf.
- mDNS discovery is **flaky** with multiple NICs or a VPN on the phone — **add the host
  manually by LAN IP**. Disable any phone VPN (e.g. Surfshark) — it blocks LAN access.
- There is **no web UI** at `:47989` (a blank page is normal). Pairing flow:
  1. one fresh pair attempt on the phone (note the PIN)
  2. `docker logs wolf | grep "Insert pin" | tail -1` → open that exact URL on the PC
  3. enter the PIN. "Key not found" = you used a stale URL; each attempt makes a new one.
- Firewall (ufw): allow `47984,47989,48010/tcp` and `47999,48100,48200,5353/udp`.

### 4. Add the Eden (Switch) app
- Symlink the launcher: from the repo root, `./install.sh` (puts `eden-startup.sh`
  at `~/.config/wolf/eden-startup.sh`).
- Put your emulator + ROMs + keys under `~/Games/`:
  - `~/Games/Eden-Linux-*.appimage`
  - `~/Games/Keys-*/prod.keys` (and `title.keys`)
  - `~/Games/switch/*.nsp|*.xci`
- Add the app to Wolf's config (see header of `eden-app.toml` — **stop wolf before editing**):
  ```sh
  docker stop wolf
  sudoedit /etc/wolf/cfg/config.toml     # paste the eden-app.toml block; fix /home path if needed
  docker start wolf
  ```
- Launch **"Eden (Switch)"** from Moonlight. First run extracts the AppImage (~30s).
  In Eden, add game directory `/home/retro/Games/switch`.

## Why Eden needed a custom launcher

Eden's AppImage uses **sharun** (static bundler) which (1) ships its own `libwayland`
that can't open Wolf's compositor socket, and (2) **drops `WAYLAND_DISPLAY`**, so Eden
falls back to `wayland-0` (which doesn't exist) → `Failed to create wl_display`.
`eden-startup.sh` fixes this: extract + run the AppRun directly, delete the bundled
wayland libs (use system ones), and **symlink `wayland-0` → the real socket**. That
last step is the magic.

## Retro emulation (GBA, PS1, …) via Pegasus + RetroArch

GOW's Pegasus/RetroArch images ship **without** libretro cores and **without** controller
autoconfigs, and Pegasus needs per-system metadata with a container-correct launch command.
`setup-emulators.sh` handles all of it.

1. Mount your ROM library into the Pegasus and/or RetroArch apps' `mounts` in
   `/etc/wolf/cfg/config.toml`, and give them an `app_state_folder` so cores persist:
   ```toml
   # Pegasus app
   app_state_folder = 'WolfPegasus'
   mounts = [ '/home/adyla/retrodeck/roms:/ROMs:rw' ]
   # RetroArch app
   app_state_folder = 'WolfRetroarch'
   mounts = [ '/home/adyla/retrodeck/roms:/roms:rw' ]
   ```
   (Edit config the safe way: `docker stop wolf` → `sudoedit` → `docker start wolf`.)
2. Launch **Pegasus** (or RetroArch) from Moonlight and leave it open, then run:
   ```sh
   ./setup-emulators.sh           # ROMS_DIR=~/retrodeck/roms by default
   ```
   This downloads the **mGBA** + **PCSX-ReARMed** cores, installs the gamepad autoconfig,
   and writes `metadata.pegasus.txt` for `gba`/`psx`. Relaunch the app to pick it up.
3. ROMs live in `~/retrodeck/roms/<platform>/` (e.g. `gba/*.gba`, `psx/*.chd|*.m3u`).
   PCSX-ReARMed boots most PS1 games BIOS-free.

### PS1 multi-disc (m3u)

The psx metadata scans `chd, pbp, m3u` (NOT `cue`) — Pegasus recurses subfolders, so
loose disc cues would clutter the list. Give every game one `.m3u` entry point:

- **Multi-disc** (e.g. Final Fantasy IX): tuck the discs' `.cue`+`.bin` in a subfolder and
  list them in an m3u in the system root — RetroArch loads it as one game; swap discs via
  **Quick Menu → Disc Control**:
  ```
  # psx/Final Fantasy IX (USA).m3u
  Final Fantasy IX/Final Fantasy IX (USA) (Disc 1) (v1.1).cue
  Final Fantasy IX/Final Fantasy IX (USA) (Disc 2) (v1.1).cue
  Final Fantasy IX/Final Fantasy IX (USA) (Disc 3) (v1.1).cue
  Final Fantasy IX/Final Fantasy IX (USA) (Disc 4) (v1.1).cue
  ```
- **Single-disc**: a one-line m3u pointing at the `.cue` (or just convert to `.chd`).

## Gamepad support (the part that bites everyone)

For a Moonlight controller to work **in-game** (not just in menus), two things are needed:

- **`85-wolf-virtual-inputs.rules`** in `/etc/udev/rules.d/` — seats Wolf's virtual pads so
  the device actually reaches the app container. `wolf-up.sh` installs it (needs `sudo` +
  `udevadm control --reload-rules && udevadm trigger`, then restart wolf). Without it, the
  pad works in the Wolf UI but the launched game gets **zero input**.
- **A RetroArch autoconfig** for the pad (`Wolf-X-Box-One-virtual-pad.cfg`, VID/PID
  `045e:02ea`) — RetroArch ships none, so the detected pad stays unbound. `setup-emulators.sh`
  installs it. If A/B (or X/Y) feel swapped (Nintendo-layout handhelds like the RG35XX H),
  swap the `input_a_btn`/`input_b_btn` (and `input_x_btn`/`input_y_btn`) values.

## Built-in apps

Wolf ships ready-made apps (Steam, Firefox, RetroArch, Pegasus, Lutris, EmulationStation,
Kodi, …).
