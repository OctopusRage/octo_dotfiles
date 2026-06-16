#!/usr/bin/env bash
# Dotfiles installer — symlinks tmux + alacritty config into place.
# Idempotent: safe to re-run. Backs up any existing real files to *.bak.
#
#   ./install.sh          # install / update symlinks
#
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN_DIR="$HOME/.local/bin"

info() { printf '\033[0;32m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[0;33m[!]\033[0m %s\n' "$*"; }

# link <source-in-repo> <target-in-home>
link() {
  local src="$1" dst="$2"
  mkdir -p "$(dirname "$dst")"
  # Already the correct symlink? Nothing to do.
  if [ -L "$dst" ] && [ "$(readlink -f "$dst")" = "$(readlink -f "$src")" ]; then
    info "ok    $dst"
    return
  fi
  # Back up an existing real file / wrong symlink.
  if [ -e "$dst" ] || [ -L "$dst" ]; then
    mv "$dst" "$dst.bak"
    warn "backed up existing $dst -> $dst.bak"
  fi
  ln -s "$src" "$dst"
  info "link  $dst -> $src"
}

# --- Dependencies (auto-install via pacman) ------------------------------
missing=()
for dep in tmux fzf alacritty; do
  command -v "$dep" >/dev/null 2>&1 || missing+=("$dep")
done

if [ "${#missing[@]}" -gt 0 ]; then
  if command -v pacman >/dev/null 2>&1; then
    info "Installing missing deps via pacman: ${missing[*]}"
    sudo pacman -S --needed --noconfirm "${missing[@]}"
  else
    warn "Missing: ${missing[*]} — and pacman not found. Install them manually for full functionality."
  fi
fi

# --- Symlinks ------------------------------------------------------------
link "$REPO/tmux/tmux.conf"           "$HOME/.tmux.conf"
link "$REPO/alacritty/alacritty.toml" "$HOME/.config/alacritty/alacritty.toml"
link "$REPO/tmux/session-chooser.sh"  "$BIN_DIR/tmux-session-chooser"
chmod +x "$REPO/tmux/session-chooser.sh"

# Wolf game-streaming: Eden launcher. (Wolf itself is opt-in — see wolf/README.md
# and run wolf/wolf-up.sh; not auto-installed here.)
link "$REPO/wolf/eden-startup.sh"     "$HOME/.config/wolf/eden-startup.sh"
chmod +x "$REPO/wolf/eden-startup.sh" "$REPO/wolf/wolf-up.sh"

# --- PATH sanity check ---------------------------------------------------
case ":$PATH:" in
  *":$BIN_DIR:"*) ;;
  *) warn "$BIN_DIR is not on your PATH. Alacritty won't find 'tmux-session-chooser'."
     warn "Add it in your shell rc, e.g. (fish):  fish_add_path \$HOME/.local/bin" ;;
esac

info "Done. Open a new Alacritty window (or run: tmux source-file ~/.tmux.conf)."
