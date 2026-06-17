#!/usr/bin/env bash
# Start the Wolf game-streaming host container.
# Wolf = games-on-whales: multi-session Moonlight host, one isolated container
# per connecting device. Replaces Apollo/Sunshine (uses the same Moonlight ports).
#
#   ./wolf-up.sh            # create + start (or just start) the wolf container
#
set -euo pipefail

# AMD dGPU render node. Override if your GPU is a different node:
#   WOLF_RENDER_NODE=/dev/dri/renderD129 ./wolf-up.sh
RENDER_NODE="${WOLF_RENDER_NODE:-/dev/dri/renderD128}"

info() { printf '\033[0;32m==>\033[0m %s\n' "$*"; }

command -v docker >/dev/null || { echo "docker not installed"; exit 1; }
[ -e "$RENDER_NODE" ] || echo "[!] $RENDER_NODE not found — set WOLF_RENDER_NODE to your GPU render node (ls /dev/dri)"

# uinput/uhid needed for virtual input devices
sudo modprobe uinput uhid 2>/dev/null || true

# Virtual-input udev rule — REQUIRED for gamepads to reach the app containers
# in-game (seats Wolf's virtual pads so RetroArch etc. can read them).
RULE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/85-wolf-virtual-inputs.rules"
if [ -f "$RULE" ] && ! cmp -s "$RULE" /etc/udev/rules.d/85-wolf-virtual-inputs.rules 2>/dev/null; then
  info "installing Wolf virtual-input udev rule (gamepad support)"
  sudo cp "$RULE" /etc/udev/rules.d/ && sudo udevadm control --reload-rules && sudo udevadm trigger
fi

if docker ps -a --format '{{.Names}}' | grep -qx wolf; then
  info "wolf container exists — starting it"
  docker start wolf
else
  info "creating + starting wolf (pulls ~2GB image on first run)"
  docker run -d --name wolf --network=host \
    --restart unless-stopped \
    -e WOLF_RENDER_NODE="$RENDER_NODE" \
    -e HOST_APPS_STATE_FOLDER=/etc/wolf \
    -v /etc/wolf:/etc/wolf:rw \
    -v /var/run/docker.sock:/var/run/docker.sock:rw \
    --device /dev/dri/ --device /dev/uinput --device /dev/uhid \
    -v /dev/:/dev/:rw -v /run/udev:/run/udev:rw \
    --device-cgroup-rule "c 13:* rmw" \
    ghcr.io/games-on-whales/wolf:stable
fi

info "wolf is up. Pair with the Moonlight client (NOT Artemis):"
info "  - add host MANUALLY by LAN IP (mDNS is flaky with multiple NICs / a phone VPN)"
info "  - one fresh pair attempt -> grab newest URL: docker logs wolf | grep 'Insert pin' | tail -1"
info "  - open that URL on this PC, enter the PIN. No web UI exists at :47989."
