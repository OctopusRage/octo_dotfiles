# dotfiles

Personal terminal config: **tmux** + **Alacritty**, with an fzf-based tmux
session chooser that runs whenever an Alacritty window opens.

## What's inside

```
dotfiles/
├── install.sh                 # symlinks everything into place (idempotent)
├── tmux/
│   ├── tmux.conf              # → ~/.tmux.conf  (Ctrl-a prefix, vim panes, Nord status bar)
│   └── session-chooser.sh     # → ~/.local/bin/tmux-session-chooser
├── alacritty/
│   └── alacritty.toml         # → ~/.config/alacritty/alacritty.toml
└── wolf/                      # game streaming host + Eden/Switch app (see wolf/README.md)
    ├── wolf-up.sh             # start the Wolf container
    ├── eden-app.toml          # "Eden (Switch)" app for Wolf's config.toml
    └── eden-startup.sh        # → ~/.config/wolf/eden-startup.sh
```

> **wolf/** is an opt-in module (Docker-based game streaming with Moonlight). `install.sh`
> only symlinks the Eden launcher; run `wolf/wolf-up.sh` and follow `wolf/README.md` to set up
> the host itself.

## Setup on a new machine

```sh
git clone <your-repo-url> ~/dotfiles
cd ~/dotfiles
./install.sh
```

`install.sh` will:

1. **Auto-install missing dependencies** (`tmux`, `fzf`, `alacritty`) via
   `pacman` on Arch/CachyOS — uses `sudo`, so it may prompt for your password.
   On a non-pacman distro it just warns; install them manually.
2. **Create symlinks** (backing up any existing files to `*.bak`), so editing a
   file here updates the live config and vice-versa.

Re-run it anytime — it's idempotent.

### Dependencies

- `tmux` (≥ 3.0)
- `fzf` — powers the session picker
- `alacritty`
- `~/.local/bin` on your `PATH` (Alacritty resolves the chooser command from PATH).
  For fish: `fish_add_path $HOME/.local/bin`

On Arch/CachyOS these are auto-installed by `install.sh`. Elsewhere, install
them with your package manager first.

## Behavior

- **New Alacritty window** → fzf menu of existing tmux sessions + `＋ new session`.
  - Enter on a session → attach. Pick *new* → prompts for a name (blank = auto).
  - Esc → plain shell. No tmux server yet → starts a fresh session directly.
- **Inside tmux:** `prefix + c` makes a new *session*; `prefix + C` makes a new window.
  (prefix is `Ctrl-a`.)
