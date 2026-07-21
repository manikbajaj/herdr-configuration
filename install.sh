#!/bin/bash
set -e

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SHARE_DIR="$HOME/.local/share/dotfiles"

echo "==> Dotfiles root: $DOTFILES"
echo "    Everything below is COPIED to stable locations outside this repo."
echo "    Deleting/moving this repo after install will not break anything."

# ---------------------------------------------------------------------------
# 1. Homebrew
# ---------------------------------------------------------------------------
if ! command -v brew >/dev/null 2>&1; then
  echo "==> Homebrew not found — installing..."
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  eval "$(/opt/homebrew/bin/brew shellenv)"
else
  echo "==> Homebrew already installed, skipping."
fi

# ---------------------------------------------------------------------------
# 2. Taps
# ---------------------------------------------------------------------------
echo "==> Tapping formula/cask sources..."
brew tap modem-dev/tap
brew tap cloudmanic/spice-edit

# ---------------------------------------------------------------------------
# 3. Formulae + casks (idempotent — skip anything already installed)
# ---------------------------------------------------------------------------
install_formula() {
  local name="$1"
  if brew list --formula "$name" >/dev/null 2>&1; then
    echo "    $name already installed, skipping."
  else
    echo "    installing $name..."
    brew install "$name"
  fi
}

install_cask() {
  local name="$1"
  if brew list --cask "$name" >/dev/null 2>&1; then
    echo "    $name already installed, skipping."
  else
    echo "    installing --cask $name..."
    brew install --cask "$name"
  fi
}

echo "==> Installing CLI tools..."
install_formula herdr
install_formula glow
install_formula jq
# Fully qualified: modem-dev/tap/hunk shadows an unrelated homebrew/core/hunk formula.
install_formula modem-dev/tap/hunk
install_formula cloudmanic/spice-edit/spice-edit

echo "==> Installing casks..."
install_cask ghostty
install_cask font-hack-nerd-font

# ---------------------------------------------------------------------------
# 4. Configs — COPY, never symlink, and never overwrite silently.
#
# Why not symlink: apps like Herdr rewrite their own config file on disk
# when you change settings through their UI (write-new-file-then-rename,
# which replaces whatever is at that path — including a symlink — with a
# plain file). A symlink back into this repo would make your live config
# permanently entangled with wherever this repo happens to live, and a
# later `ln -sf` re-run would silently blow away any live changes Herdr
# (or you) made outside the repo. Copies avoid both problems: this repo
# can be deleted or moved at any time with zero effect on your working
# configs, and re-running install.sh never overwrites a differing config
# without asking first.
# ---------------------------------------------------------------------------
install_config() {
  local src="$1" dest="$2" label="$3"
  mkdir -p "$(dirname "$dest")"

  if [[ ! -e "$dest" ]]; then
    cp "$src" "$dest"
    echo "    $label: no existing config found — installed fresh at $dest"
    return
  fi

  if diff -q "$dest" "$src" >/dev/null 2>&1; then
    echo "    $label: already matches repo version, skipping"
    return
  fi

  echo ""
  echo "    ⚠️  $label: $dest already exists and differs from this repo's version."
  echo "    --- diff (< yours, > repo's) ---"
  diff -u "$dest" "$src" || true
  echo "    --------------------------------"
  read -r -p "    Overwrite your existing $label config with the repo's version? [y/N] " reply
  case "$reply" in
    [yY]|[yY][eE][sS])
      local backup="${dest}.pre-dotfiles-backup-$(date +%s)"
      cp "$dest" "$backup"
      cp "$src" "$dest"
      echo "    Backed up your previous config to $backup, installed repo's version."
      ;;
    *)
      echo "    Left your existing $label config untouched (nothing written)."
      echo "    Repo's version is at $src — merge by hand if you want it, or rerun install.sh later."
      ;;
  esac
}

echo "==> Installing configs..."
install_config "$DOTFILES/ghostty/config" "$HOME/.config/ghostty/config" "Ghostty"
install_config "$DOTFILES/herdr/config.toml" "$HOME/.config/herdr/config.toml" "Herdr"

# ---------------------------------------------------------------------------
# 5. Scripts
# ---------------------------------------------------------------------------
echo "==> Installing scripts to ~/.local/bin..."
mkdir -p "$HOME/.local/bin"
cp "$DOTFILES/scripts/"*.sh "$HOME/.local/bin/"
chmod +x "$HOME/.local/bin/"*.sh

# ---------------------------------------------------------------------------
# 6. Zsh integration — copy the functions file to a stable location outside
# this repo, then source THAT copy. Same reasoning as the configs above:
# ~/.zshrc should never depend on this repo's path still existing.
# ---------------------------------------------------------------------------
echo "==> Installing zsh functions..."
mkdir -p "$SHARE_DIR"
cp "$DOTFILES/zsh/herdr-workflow.zsh" "$SHARE_DIR/herdr-workflow.zsh"
FUNC_FILE="$SHARE_DIR/herdr-workflow.zsh"

ZSHRC="$HOME/.zshrc"
touch "$ZSHRC"
if grep -qF "herdr-workflow.zsh" "$ZSHRC"; then
  echo "    ~/.zshrc already sources herdr-workflow.zsh, skipping."
else
  # Guard against appending onto a non-newline-terminated last line.
  if [[ -s "$ZSHRC" ]] && [[ "$(tail -c 1 "$ZSHRC")" != "" ]]; then
    printf '\n' >> "$ZSHRC"
  fi
  {
    echo ""
    echo "[[ -f \"$FUNC_FILE\" ]] && source \"$FUNC_FILE\""
  } >> "$ZSHRC"
  echo "    Added source line to ~/.zshrc (points at $FUNC_FILE, not at this repo)."
fi

# ---------------------------------------------------------------------------
# 7. Reload Herdr config
# ---------------------------------------------------------------------------
echo "==> Reloading Herdr config..."
herdr server reload-config || echo "    (herdr server not running yet — reload skipped, will pick up config on next start)"

# ---------------------------------------------------------------------------
# 8. Manual steps
# ---------------------------------------------------------------------------
cat <<'EOF'

==> Done. A few things can't be automated — see README.md "Manual steps
    after install" for full detail, but in short:

    1. macOS: System Settings → Keyboard → Keyboard Shortcuts → Input
       Sources → uncheck "Select the previous input source"
       (otherwise Herdr's ctrl+space prefix silently does nothing).
    2. Reload Ghostty (Cmd+Shift+P → "reload") and confirm no config-error
       banner appears.
    3. In a Herdr workspace, test: ctrl+space then ? (opens help panel),
       and ctrl+space then shift+g (splits a pane, runs planview.sh).
    4. Per-project: cd into a project and run `init-planning.sh` to set up
       .planning/ + .claude/settings.json for Claude Code plan tracking.

EOF
