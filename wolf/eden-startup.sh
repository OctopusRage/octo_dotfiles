#!/bin/bash
# Wolf custom startup-app for Eden (Nintendo Switch emulator).
# Mounted over /opt/gow/startup-app.sh in the Eden Wolf app; runs in the
# RUN_GAMESCOPE session on Wolf's Wayland compositor.
#
# Expects (mounted into the container by the Wolf app definition):
#   ~/Games/Eden-Linux-*.appimage   the emulator
#   ~/Games/Keys-*/prod.keys        Switch decryption keys
#   ~/Games/<roms>                  your .nsp/.xci files
#
# Logs to host ~/Games/eden-debug.log.
exec > >(tee "$HOME/Games/eden-debug.log") 2>&1
set +e
echo "===== eden-startup begin ====="

GAMES="$HOME/Games"
EDEN="$(ls "$GAMES"/Eden-Linux-*.appimage 2>/dev/null | head -1)"
[ -z "$EDEN" ] && { echo "ERROR: Eden AppImage not found in $GAMES"; sleep 15; exit 1; }

# Install Switch decryption keys where Eden looks for them
for kd in "$HOME/.local/share/eden/keys" "$HOME/.local/share/yuzu/keys"; do
  mkdir -p "$kd"
  cp -f "$GAMES"/Keys-*/prod.keys  "$kd/" 2>/dev/null || true
  cp -f "$GAMES"/Keys-*/title.keys "$kd/" 2>/dev/null || true
done

# Extract the AppImage once (cached in HOME, which Wolf persists via app_state_folder).
# NOTE: Eden's real content is AppDir/; squashfs-root is just a symlink to it.
# APPIMAGE_EXTRACT_AND_RUN must be unset or --appimage-extract becomes a no-op.
EROOT="$HOME/.cache/eden-app"
if [ ! -x "$EROOT/AppRun" ]; then
  echo "extracting Eden to $EROOT (first run) ..."
  rm -rf "$EROOT" /tmp/sqx; mkdir -p /tmp/sqx
  ( cd /tmp/sqx && env -u APPIMAGE_EXTRACT_AND_RUN "$EDEN" --appimage-extract ) >/dev/null 2>&1
  mkdir -p "$(dirname "$EROOT")"
  if [ -d /tmp/sqx/AppDir ]; then mv /tmp/sqx/AppDir "$EROOT"
  else mv "$(readlink -f /tmp/sqx/squashfs-root)" "$EROOT"; fi
fi

# Eden's BUNDLED libwayland can't open Wolf's socket — remove it so the loader
# falls back to base-app's working system libwayland.
find "$EROOT" -name "libwayland-client.so*" -delete 2>/dev/null
find "$EROOT" -name "libwayland-cursor.so*" -delete 2>/dev/null

# THE KEY FIX: Eden's sharun launcher drops WAYLAND_DISPLAY, so Eden defaults to
# looking for wayland-0. Alias wayland-0 -> the real Wolf socket so it connects.
REAL_WL="${WAYLAND_DISPLAY:-wayland-3}"
ln -sf "$XDG_RUNTIME_DIR/$REAL_WL" "$XDG_RUNTIME_DIR/wayland-0" 2>/dev/null
export WAYLAND_DISPLAY="$REAL_WL"
export LANG=C.UTF-8

echo "launching Eden ($EDEN) on WAYLAND_DISPLAY=$WAYLAND_DISPLAY ..."
exec "$EROOT/AppRun" -platform wayland
