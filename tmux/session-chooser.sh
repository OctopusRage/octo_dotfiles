#!/usr/bin/env bash
# tmux session chooser — run on Alacritty start.
# Shows an fzf menu of existing sessions + a "new session" entry.

set -euo pipefail

NEW_ENTRY="＋ new session"

# If no tmux server / no sessions exist yet, just start fresh.
sessions="$(tmux list-sessions -F '#{session_name}' 2>/dev/null || true)"
if [ -z "$sessions" ]; then
  exec tmux new-session
fi

choice="$(printf '%s\n%s\n' "$sessions" "$NEW_ENTRY" \
  | fzf --reverse --height=100% --border \
        --prompt='tmux session › ' \
        --header='Enter: attach   |   pick "＋ new session" to create')"

# Esc / no choice → drop to a plain shell instead of killing the window.
if [ -z "${choice:-}" ]; then
  exec "${SHELL:-/bin/sh}"
fi

if [ "$choice" = "$NEW_ENTRY" ]; then
  read -rp 'New session name (blank = auto): ' name
  if [ -n "$name" ]; then
    exec tmux new-session -s "$name"
  else
    exec tmux new-session
  fi
fi

exec tmux attach-session -t "$choice"
