# DOTFILES-SPEC.md

Build spec for a personal dotfiles repository. Everything in this document
was already decided and tested in a prior session — your job is to
implement it faithfully, test it for real, and flag anywhere you deviate.

## Goal

Version-control a terminal + AI-agentic-coding workflow (Ghostty, Herdr,
glow, Hunk, SpiceEdit, Claude Code plan conventions) so it can be
reproduced on a new machine with one clone + one script, and eventually
open-sourced.

## ⚠️ Read this before touching anything

1. **Read the human's actual `~/.zshrc` in full before writing anything to
   it.** Do not guess at its contents. A previous session attempt appended
   a new function to `.zshrc` using `>>` without checking whether the file
   already ended with a newline — this caused the last line of an existing
   function (`planview()`) to merge with the new content on one line,
   producing a shell syntax error that took several rounds to fix. **Always
   confirm the file ends with a newline before appending, or use a
   `printf '\n'` guard first.**
2. **A second real mistake from that session:** deleting a line with
   `sed -i '' '/pattern/d'` deleted an entire physical line that turned out
   to contain *two* things merged together (a function's closing `}` and an
   unrelated alias) — removing the alias also removed the closing brace,
   breaking the function. **Before deleting any line matching a pattern,
   view the surrounding context first (`sed -n 'N,Mp' file`) to confirm the
   line contains only what you intend to remove.**
3. **Never assume `~/.zshrc` is empty or only contains what's described
   below.** It has substantial existing content (pyenv, anaconda, nvm,
   PostgreSQL PATH exports, and possibly more not covered here). This spec
   only covers *additions* — everything else in the file must be left
   untouched.

## Repo structure to build

```
dotfiles/
├── README.md
├── install.sh
├── ghostty/config
├── herdr/config.toml
├── zsh/herdr-workflow.zsh
├── scripts/
│   ├── planview.sh
│   └── init-planning.sh
└── claude-templates/
    └── settings.json
```

## File-by-file contents

### `zsh/herdr-workflow.zsh`
A sourceable file, NOT a direct edit to `.zshrc`. Contains two functions:

```zsh
# planview — render the most recent plan file with glow.
# Checks local .planning/ first, falls back to global ~/.claude/plans/.
planview() {
  local local_dir="${1:-.planning}"
  local global_dir="$HOME/.claude/plans"
  local file=""
  local source_label=""

  if [[ -d "$local_dir" ]]; then
    file=$(ls -t "$local_dir"/*.md 2>/dev/null | head -1)
    [[ -n "$file" ]] && source_label="local ($local_dir)"
  fi

  if [[ -z "$file" ]]; then
    file=$(ls -t "$global_dir"/*.md 2>/dev/null | head -1)
    [[ -n "$file" ]] && source_label="global (~/.claude/plans)"
  fi

  if [[ -z "$file" ]]; then
    echo "No plan files found locally or globally."
    return 1
  fi

  echo "Showing: $file   [$source_label]"
  echo "---"
  glow "$file"
}

# herdr-agents — pretty-print `herdr agent list` (raw JSON by default).
# Requires: jq
herdr-agents() {
  herdr agent list | jq -r '.result.agents[] | "\(.name // .agent)  [\(.agent_status)]  \(.pane_id)  \(.cwd)"'
}
```

**Integration step (do this carefully, per the warnings above):**
Add exactly one line to the human's real `~/.zshrc`:
```
source ~/dotfiles/zsh/herdr-workflow.zsh
```
Check whether this line already exists before adding it (avoid duplicates).
Check the file ends in a newline before appending anything.

### `scripts/planview.sh`
Standalone version of the same logic (needed because Herdr's keybinding
below calls a real executable on `$PATH`, not a shell function):
```bash
#!/bin/bash
local_dir="${1:-.planning}"
global_dir="$HOME/.claude/plans"

file=""
source_label=""

if [[ -d "$local_dir" ]]; then
  file=$(ls -t "$local_dir"/*.md 2>/dev/null | head -1)
  [[ -n "$file" ]] && source_label="local ($local_dir)"
fi

if [[ -z "$file" ]]; then
  file=$(ls -t "$global_dir"/*.md 2>/dev/null | head -1)
  [[ -n "$file" ]] && source_label="global (~/.claude/plans)"
fi

if [[ -z "$file" ]]; then
  echo "No plan files found locally or globally."
  read -p "Press enter to close..."
  exit 1
fi

echo "Showing: $file   [$source_label]"
echo "---"
glow "$file"
read -p "Press enter to close..."
```
Make executable. Symlink or copy to `~/.local/bin/planview.sh` — check
whether `~/.local/bin` exists and is on `$PATH` first (it likely already is
— it's a common location; confirm with `echo $PATH`).

### `scripts/init-planning.sh`
```bash
#!/bin/bash
mkdir -p .planning
mkdir -p .claude
if [[ -f .claude/settings.json ]]; then
  echo "⚠️  .claude/settings.json already exists — add \"plansDirectory\": \".planning\" to it manually."
else
  echo '{
  "plansDirectory": ".planning"
}' > .claude/settings.json
  echo "Created .claude/settings.json with plansDirectory set."
fi
```
Make executable, install to `~/.local/bin/`.

### `claude-templates/settings.json`
```json
{
  "plansDirectory": ".planning"
}
```

### `ghostty/config`
```
theme = Catppuccin Mocha
font-family = "Hack Nerd Font Mono"
font-size = 16
window-save-state = always
window-padding-x = 10
window-padding-y = 10
macos-titlebar-style = tabs
confirm-close-surface = true
scrollback-limit = 50000000
```
Symlink to `~/.config/ghostty/config`.

**Important naming gotcha (already hit once):** Ghostty theme names use
spaces and title-case, e.g. `Catppuccin Mocha` — NOT `dark:catppuccin-mocha`
or `catppuccin-mocha`. Verify with `ghostty +list-themes | grep -i catppuccin`
before trusting this value on a new machine/Ghostty version. Same caution
for the font name — verify with `ghostty +list-fonts | grep -i hack`.

### `herdr/config.toml`
```toml
[keys]
prefix = "ctrl+space"

[[keys.command]]
key = "prefix+shift+g"
type = "shell"
command = "herdr pane split --direction right --current && herdr pane run --current \"planview.sh\""
description = "View latest plan with glow"
```
Symlink to `~/.config/herdr/config.toml`.

**Known macOS gotcha:** `ctrl+space` conflicts with macOS's built-in
"Select the previous input source" shortcut (System Settings → Keyboard →
Keyboard Shortcuts → Input Sources). This must be unchecked or Herdr's
prefix key silently does nothing. **Check with the human whether this is
already disabled before assuming the prefix will work** — don't just apply
the config and declare success without confirming the keystroke actually
reaches Herdr.

**Recovery path if the prefix change locks anyone out:** open a NEW
terminal window (not the affected one) and run:
```
herdr config reset-keys
herdr server reload-config
```

### `install.sh`
```bash
#!/bin/bash
set -e

DOTFILES="$HOME/dotfiles"

echo "==> Linking configs..."
mkdir -p "$HOME/.config/ghostty" "$HOME/.config/herdr"
ln -sf "$DOTFILES/ghostty/config" "$HOME/.config/ghostty/config"
ln -sf "$DOTFILES/herdr/config.toml" "$HOME/.config/herdr/config.toml"

echo "==> Installing scripts to ~/.local/bin..."
mkdir -p "$HOME/.local/bin"
cp "$DOTFILES/scripts/"*.sh "$HOME/.local/bin/"
chmod +x "$HOME/.local/bin/"*.sh

echo "==> Zsh functions..."
echo "    Add this line to your ~/.zshrc if it isn't there yet:"
echo "    source $DOTFILES/zsh/herdr-workflow.zsh"

echo ""
echo "==> Now install the actual tools (not managed by this repo):"
echo "    brew install --cask ghostty"
echo "    brew install herdr glow jq"
echo "    brew tap cloudmanic/spice-edit https://github.com/cloudmanic/spice-edit"
echo "    brew install cloudmanic/spice-edit/spice-edit"
echo "    brew install modem-dev/tap/hunk"
echo "    brew install --cask font-hack-nerd-font"
echo ""
echo "==> macOS-specific: before Herdr's ctrl+space prefix will work, disable:"
echo "    System Settings → Keyboard → Keyboard Shortcuts → Input Sources"
echo "    → uncheck 'Select the previous input source'"
echo ""
echo "==> Per-project setup (run inside each project you want plan tracking in):"
echo "    cd your-project && init-planning.sh"
echo ""
echo "Done."
```

### `README.md`
Document every file above: what it does, how to install it, the security
note on Herdr (below), the known upstream issues (below), and a table of
configured Herdr keybindings. Model the tone on a real engineering README —
short sections, code blocks, no fluff. Update it if your implementation
ends up differing from this spec in any way.

## Security note to include in the README

Install Herdr via `brew install herdr` only. Do **not** run
`npx skills add ogulcancelik/herdr --skill herdr -g` — a security audit
found a prompt-injection payload embedded in a vendored dependency in that
repo (`vendor/libghostty-vt/AGENTS.md`), designed to manipulate AI agents
that read it as context. The brew-installed binary never reads that file,
so it isn't exposed to that risk.

## Known upstream issues to document in the README

- Herdr: `herdr pane rename` (or `prefix+shift+p`) only updates the pane
  border label, NOT the Agents sidebar panel. Use `herdr agent rename
  <pane_id> "name"` instead — get pane IDs via `herdr agent list` or the
  `herdr-agents` function. This is a confirmed, currently-open gap between
  the two commands.
- Herdr: if multiple agents share one workspace, the sidebar can show the
  workspace label instead of each agent's individual name (open issue #145
  upstream).
- Herdr: no visible pane-ID label on panes by default — must run
  `herdr agent list` / `herdr-agents` to find IDs.
- SpiceEdit: no config file by design (a stated, permanent philosophy per
  its own FAQ) — no keybinding remapping is possible. Home/End work for
  line start/end (on Mac laptop keyboards: `Fn+Left`/`Fn+Right`). Paste may
  render slowly/character-by-character on large pastes, likely due to
  missing bracketed-paste-mode support — unconfirmed upstream, worth filing
  an issue with reproduction steps if it becomes a real problem.

## Testing checklist — actually run each of these, don't just eyeball the files

- [ ] `zsh -n ~/.zshrc` — confirm no syntax errors after the integration step
- [ ] `source ~/.zshrc && planview` — confirm the function loads and runs
      (test in a directory both with and without a `.planning/` folder, to
      confirm the local/global fallback actually works)
- [ ] `herdr-agents` — confirm it prints readable output, not raw JSON or
      a jq error
- [ ] `ghostty +list-themes | grep -i catppuccin` — confirm the exact theme
      string in `ghostty/config` matches what's actually installed
- [ ] Reload Ghostty (`Cmd+Shift+P` → "reload") — confirm no config error
      banner appears
- [ ] `herdr server reload-config` — confirm no error, then test the
      `ctrl+space` prefix actually responds (`ctrl+space` then `?` opens
      the help panel) — if it doesn't, check the macOS Input Sources
      setting before assuming the config is wrong
- [ ] Test the `prefix+shift+g` keybinding inside an actual Herdr workspace
      — confirm it splits a pane and runs `planview.sh` correctly
- [ ] `cd` into a test project, run `init-planning.sh`, confirm
      `.planning/` and `.claude/settings.json` are created correctly
- [ ] `~/.local/bin/planview.sh` and `~/.local/bin/init-planning.sh` are
      executable (`ls -la`) and on `$PATH` (`which planview.sh`)

Only report the task complete once every checkbox above has actually been
run and confirmed — not assumed from reading the code.
