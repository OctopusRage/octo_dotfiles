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
├── wolf-up.sh        # start the Wolf host container (docker)
├── eden-app.toml     # the "Eden (Switch)" app definition for Wolf's config.toml
└── eden-startup.sh   # → ~/.config/wolf/eden-startup.sh (symlinked by ../install.sh)
                      #   launches Eden inside the Wolf app; contains the wayland-0 fix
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

## Built-in apps

Wolf ships ready-made apps (Steam, Firefox, RetroArch, Pegasus, Lutris, EmulationStation,
Kodi, …). Console ROMs work via **Pegasus** (bundles RetroArch/PCSX2/Dolphin/RPCS3/CEMU/Xemu)
— mount your ROM folder to `/ROMs/` in that app and organize as `/ROMs/<platform>/`.
