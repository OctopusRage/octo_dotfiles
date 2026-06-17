#!/usr/bin/env bash
# Set up RetroArch emulation inside Wolf: download cores, install the gamepad
# autoconfig (so Moonlight controllers work in-game), and write Pegasus metadata
# for GBA + PS1.
#
# Requires a Wolf emulator app (Pegasus or RetroArch) to be RUNNING — launch it
# from Moonlight and leave it open, since this installs into its live container
# (persisted via the app's app_state_folder).
#
#   ./setup-emulators.sh                 # ROMs at ~/retrodeck/roms
#   ROMS_DIR=/path/to/roms ./setup-emulators.sh
set -euo pipefail
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROMS="${ROMS_DIR:-$HOME/retrodeck/roms}"

info() { printf '\033[0;32m==>\033[0m %s\n' "$*"; }

CID=$(docker ps --format '{{.Names}}' | grep -iE 'WolfPegasus|WolfRetroarch' | head -1)
[ -z "$CID" ] && { echo "[!] No running Wolf emulator container. Launch Pegasus or RetroArch from"; echo "    Moonlight and keep it open, then re-run."; exit 1; }
info "using container: $CID"

# 1. Cores (GOW's image ships none) — pull from the libretro buildbot, extract with 7z.
info "installing cores: mGBA (GBA), PCSX-ReARMed (PS1)"
docker exec "$CID" sh -c '
  mkdir -p "$HOME/.config/retroarch/cores"; cd "$HOME/.config/retroarch/cores"
  base="https://buildbot.libretro.com/nightly/linux/x86_64/latest"
  for c in mgba_libretro pcsx_rearmed_libretro; do
    [ -f "$c.so" ] && { echo "  $c already present"; continue; }
    wget -q "$base/$c.so.zip" -O "/tmp/$c.zip" && 7z x -y "/tmp/$c.zip" -o. >/dev/null && echo "  OK $c" || echo "  FAIL $c"
    rm -f "/tmp/$c.zip"
  done'

# 2. Gamepad autoconfig for Wolf's virtual Xbox pad (RetroArch ships no profiles).
info "installing gamepad autoconfig (Wolf X-Box One virtual pad)"
docker exec "$CID" sh -c 'mkdir -p "$HOME/.config/retroarch/autoconfig/udev"'
docker exec -i "$CID" sh -c 'cat > "$HOME/.config/retroarch/autoconfig/udev/Wolf X-Box One (virtual) pad.cfg"' \
  < "$REPO/Wolf-X-Box-One-virtual-pad.cfg"

# 3. Pegasus metadata (collection + container-correct launch command) per system.
#    Only written if absent — won't clobber metadata you've tuned (e.g. m3u setups).
info "writing Pegasus metadata into $ROMS/{gba,psx} (skips existing)"
mkdir -p "$ROMS/gba" "$ROMS/psx"
[ -f "$ROMS/gba/metadata.pegasus.txt" ] || cat > "$ROMS/gba/metadata.pegasus.txt" <<META
collection: Game Boy Advance
shortname: gba
extensions: gba
launch: /usr/games/retroarch -L /home/retro/.config/retroarch/cores/mgba_libretro.so "{file.path}"
META
# PS1: scan .chd + .m3u only (NOT .cue) — Pegasus recurses subfolders, so loose disc
# cues would clutter the list. Give each game one .m3u entry point:
#   - multi-disc (e.g. FF IX): m3u lists each disc's .cue (discs tucked in a subfolder)
#   - single-disc: a one-line m3u pointing at the .cue  (or just use .chd)
[ -f "$ROMS/psx/metadata.pegasus.txt" ] || cat > "$ROMS/psx/metadata.pegasus.txt" <<META
collection: PlayStation
shortname: psx
extensions: chd, pbp, m3u
launch: /usr/games/retroarch -L /home/retro/.config/retroarch/cores/pcsx_rearmed_libretro.so "{file.path}"
META

info "done. Relaunch the app from Moonlight to pick up cores / autoconfig / metadata."
