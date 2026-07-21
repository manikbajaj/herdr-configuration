# dotfiles

Personal terminal + AI-agentic-coding workflow, version-controlled so it
can be reproduced on a new Mac with one clone and one script.

Covers: [Ghostty](https://ghostty.org/) (terminal), [Herdr](https://herdr.dev)
(multi-agent pane orchestration), [glow](https://github.com/charmbracelet/glow)
(markdown rendering), [Hunk](https://github.com/modem-dev/hunk) (diff viewer),
[SpiceEdit](https://github.com/cloudmanic/spice-edit) (terminal editor), and
a Claude Code plan-management convention (`.planning/` + `plansDirectory`).

## One-command install

```bash
git clone <this-repo-url> ~/dotfiles   # or clone anywhere — install.sh finds itself
cd ~/dotfiles
./install.sh
```

`install.sh` does all of the following, and is safe to re-run (every step
either skips what's already done or asks before overwriting anything):

1. Installs [Homebrew](https://brew.sh) if it isn't present.
2. Taps `modem-dev/tap` (Hunk) and `cloudmanic/spice-edit` (SpiceEdit).
3. Installs formulae: `herdr`, `glow`, `jq`, `modem-dev/tap/hunk`,
   `cloudmanic/spice-edit/spice-edit`.
4. Installs casks: `ghostty`, `font-hack-nerd-font`.
5. **Copies** `ghostty/config` → `~/.config/ghostty/config` and
   `herdr/config.toml` → `~/.config/herdr/config.toml` — see "Why copies,
   not symlinks" below. If a config already exists there and differs from
   the repo's version, it shows you the diff and asks before overwriting;
   declining leaves your file untouched.
6. Copies `scripts/*.sh` to `~/.local/bin/` and makes them executable.
7. Copies `zsh/herdr-workflow.zsh` to `~/.local/share/dotfiles/` and adds a
   guarded `source` line pointing at *that* copy (not at this repo) to
   `~/.zshrc` — only if it isn't already there, and only after confirming
   the file ends in a newline (see "Two mistakes to never repeat" below).
8. Runs `herdr server reload-config` so the keybinding is live immediately.

It does **not** touch anything else in `~/.zshrc`, `~/.config/ghostty/`,
or `~/.config/herdr/` beyond what's listed above.

## Why copies, not symlinks

This repo intentionally does **not** symlink your live configs back into
itself. Everything `install.sh` installs — configs, scripts, shell
functions — is a real, independent copy living outside this repo (in
`~/.config/`, `~/.local/bin/`, `~/.local/share/dotfiles/`). **Deleting or
moving this repo after running `install.sh` has zero effect on your
working setup.** This repo is a one-time (or opt-in re-run) installer, not
a runtime dependency.

The reason symlinks are actively wrong here, not just unnecessary: apps
like Herdr rewrite their own config file on disk when you change settings
through their UI — typically by writing a new file and renaming it over
the old path, which silently replaces whatever was there (including a
symlink) with a plain file. A symlinked config would then drift out of
sync with the repo the moment you touched an in-app setting, and a later
`ln -sf` re-run would blow away that live change with no warning. Copies
sidestep this entirely: `install.sh` only ever writes to your live config
after showing you a diff and asking first.

To pull an update from this repo into an already-configured machine
later, just rerun `./install.sh` — it'll re-copy scripts and shell
functions unconditionally (they're not meant to be hand-edited) and
prompt before touching any config file that's changed since.

## Manual steps after install

A few things genuinely can't be scripted safely — do these once, by hand:

1. **macOS Input Sources conflict.** `ctrl+space` is Herdr's prefix key,
   but macOS binds the same combo to "Select the previous input source."
   Go to **System Settings → Keyboard → Keyboard Shortcuts → Input
   Sources** and uncheck it, or Herdr's prefix will silently do nothing.
2. **Reload Ghostty** (`Cmd+Shift+P` → "reload") and confirm no
   config-error banner appears.
3. **Test the keybindings** inside a real Herdr workspace:
   - `ctrl+space` then `?` → opens the help panel
   - `ctrl+space` then `shift+g` → splits a pane and runs `planview.sh`
4. **Per-project plan tracking** — in any project where you want Claude
   Code plans kept locally instead of `~/.claude/plans/`:
   ```bash
   cd your-project && init-planning.sh
   ```

**Recovery path** if a keybinding change ever locks you out of Herdr: open
a *new* terminal window (not the affected one) and run:
```bash
herdr config reset-keys
herdr server reload-config
```

## What's in this repo

| Path | Purpose |
|---|---|
| `install.sh` | Full installer — see above |
| `ghostty/config` | Ghostty config (Catppuccin Mocha, Hack Nerd Font Mono) — copied to `~/.config/ghostty/config` |
| `herdr/config.toml` | Herdr config — theme, UI, and the `prefix+shift+g` keybinding — copied to `~/.config/herdr/config.toml` |
| `zsh/herdr-workflow.zsh` | `planview()` and `herdr-agents()` shell functions — copied to `~/.local/share/dotfiles/` |
| `scripts/planview.sh` | Standalone `planview` for Herdr's keybinding (needs a real executable on `$PATH`, not a shell function) |
| `scripts/init-planning.sh` | Sets up `.planning/` + `.claude/settings.json` in a project |
| `claude-templates/settings.json` | Template `plansDirectory` config, mirrors what `init-planning.sh` writes |

### `planview` / `planview.sh`

Renders the most recently modified plan file with `glow`. Checks a local
`.planning/` directory first; if none exists (or it's empty), falls back
to the global `~/.claude/plans/`. Two forms exist because Herdr's
`prefix+shift+g` keybinding runs a real executable on `$PATH`
(`planview.sh`), while the shell function (`planview`) is for interactive
use in your terminal — same logic, kept in sync by hand.

### `herdr-agents`

Pretty-prints `herdr agent list` (JSON by default) into
`name  [status]  pane_id  cwd` rows. Requires `jq`.

## Herdr keybindings configured here

| Key | Action |
|---|---|
| `ctrl+space` | Prefix (must be held/pressed first) |
| `prefix` then `?` | Help panel (built into Herdr) |
| `prefix+shift+g` | Split a pane right, run `planview.sh` in it |

## Security note

Install Herdr via `brew install herdr` **only**. Do **not** run
`npx skills add ogulcancelik/herdr --skill herdr -g` — a security audit
found a prompt-injection payload embedded in a vendored dependency in that
repo (`vendor/libghostty-vt/AGENTS.md`), designed to manipulate AI agents
that read it as context. The brew-installed binary never reads that file,
so it isn't exposed to that risk.

## Known upstream issues

- **Herdr:** `herdr pane rename` (and `prefix+shift+p`) only updates the
  pane border label, **not** the Agents sidebar panel. Use
  `herdr agent rename <pane_id> "name"` instead — get pane IDs from
  `herdr agent list` or the `herdr-agents` function. Confirmed, currently
  open gap between the two commands.
- **Herdr:** if multiple agents share one workspace, the sidebar can show
  the workspace label instead of each agent's individual name (open
  upstream issue #145).
- **Herdr:** no visible pane-ID label on panes by default — run
  `herdr agent list` / `herdr-agents` to find IDs.
- **Herdr / Homebrew:** `modem-dev/tap/hunk` shadows an unrelated
  `homebrew/core/hunk` formula. Always install/reference it fully
  qualified (`modem-dev/tap/hunk`), never bare `hunk`, or brew may
  install the wrong package.
- **SpiceEdit:** no config file, by design — a stated, permanent
  philosophy per its own FAQ, so no keybinding remapping is possible.
  Home/End work for line start/end (on Mac laptop keyboards:
  `Fn+Left`/`Fn+Right`). The installed binary is `spiceedit` (no hyphen),
  even though the brew formula is `spice-edit`. Paste may render
  slowly/character-by-character on large pastes, likely due to missing
  bracketed-paste-mode support — unconfirmed upstream, worth filing an
  issue with reproduction steps if it becomes a real problem.

## Two mistakes to never repeat

Both bit a previous session working on this exact repo — noted here so
they don't happen again:

1. **Appending to `.zshrc` with `>>` without checking for a trailing
   newline** merged the last line of an existing function with new
   content on one line, producing a shell syntax error. `install.sh`
   checks `tail -c 1` and inserts a newline first if needed, before ever
   appending.
2. **Deleting a line by pattern with `sed -i '' '/pattern/d'`** removed an
   entire physical line that turned out to contain two unrelated things
   merged together (a function's closing `}` and an alias) — deleting the
   alias also deleted the closing brace and broke the function. Any edit
   to `.zshrc` in this repo's history was done by matching the *exact*
   surrounding block as a single anchored replacement, never a
   pattern-based line deletion.

## Deviations from the original build spec

This repo was built from an internal `DOTFILES-SPEC.md` written in a
prior session. A few things changed during implementation, either because
reality had drifted from the spec or because of explicit direction — both
are captured here so this README and the repo never quietly disagree:

- **Flattened structure.** The spec's tree diagram nests everything under
  a `dotfiles/` subfolder; this repo's root *is* that folder directly (no
  extra nesting), since the repo itself already serves that role.
- **`install.sh` actually installs everything**, including bootstrapping
  Homebrew and running every `brew install`/`brew tap`/config-install/zsh
  edit step. The original spec had it only *print* those commands as
  reminders — changed because the goal is a truly clean-machine, one-script
  setup.
- **Configs and shell functions are copied, never symlinked**, and configs
  are never overwritten without a diff + confirmation prompt first. The
  original spec used `ln -sf` to link configs straight into this repo.
  Changed because a symlink makes your live setup permanently dependent on
  this repo's continued existence at a fixed path, and because apps like
  Herdr rewrite their config file on disk in a way that silently breaks
  symlinks anyway (see "Why copies, not symlinks" above). This was a
  direct course-correction after implementation — the repo should be an
  installer you can delete after running, not infrastructure your setup
  depends on forever.
- **`herdr/config.toml` captures the full live config** (`onboarding`,
  `[theme]`, `[ui]` sections) rather than just the `[keys]` block the spec
  described — the live file in use had real settings beyond what the spec
  documented, and using only the spec's excerpt would have silently reset
  them on install.
- **`ghostty/config` keeps its live explanatory comments** rather than the
  spec's bare version — same values, more context.
