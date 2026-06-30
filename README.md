# dotfiles-template

A macOS dotfiles setup that **maintains itself** — and refuses to leak. One real
copy of every config file (symlinked, never copied); a native launchd agent that
auto-commits every change, including your Homebrew list, within seconds; and a
**fail-closed secret scanner** gating both the commit and the push.

No cron. No third-party watchers. No "remember to sync." Just git, symlinks,
gitleaks, and the OS.

```
brew install jq
# ... seconds later, with zero shell involvement:
# ✓ commit "chore: auto-sync .Brewfile" — scanned clean, committed locally
# 🔔 "Committed: .Brewfile — 1 commit unpushed (push.sh ships it hourly)"
```

## How it works

**1. One file, two addresses.** Real files live in this repo; `$HOME` holds
symlinks. Writes go *through* the symlink — run `git config --global`, and the
repo file changes instantly. Nothing to sync, because there's never a second copy.

**2. The OS watches for changes.** A launchd agent (`com.dotfiles-sync`) uses
`WatchPaths` to fire on filesystem events:
- `/opt/homebrew/Cellar` changes (any install/uninstall, any shell) → `.Brewfile`
  re-dumped and committed in seconds
- Any tracked dotfile edited → committed within a minute
- Daily noon catch-all; `ThrottleInterval` batches rapid changes into one commit

**3. Secrets are gated, twice, fail-closed.** Before any commit, `gitleaks`
scans the staged diff; before any push, it scans the outgoing commit range. If
gitleaks is missing or finds anything, the operation **aborts** — never the
other way around. A secret committed locally is recoverable; one pushed to a
remote is not.

**4. Commit and push are decoupled.** `sync.sh` only **commits** (locally).
A separate hourly agent (`com.dotfiles-push`) **pushes** — putting a review
window between "saved" and "published" so unreviewed changes don't ship on their
own within seconds.

**5. It tells you what it did.** Native macOS notifications, only when something
actually happened. (System Settings → Notifications → Script Editor → **Alerts**
makes them stay until dismissed.)

## Quick start

```sh
# 1. Use this template (button above). Make YOUR repo PRIVATE — see warning below.
gh repo create my-dotfiles --private --template YOURUSER/dotfiles-template --clone
cd my-dotfiles

# 2. Make it yours
#    - .gitconfig:       your name + personal email
#    - .gitconfig-work:  your work email; adjust the includeIf path in .gitconfig
#    - .claude/CLAUDE.md: replace the skeleton with your own conventions
#    - .Brewfile:        auto-replaced by your real package list on first sync

# 3. Either run the full machine bootstrap…
./bootstrap.sh            # Homebrew → packages → Claude CLI → symlinks → agents → verify
#    …or just link + start the agents on an already-set-up machine:
./install.sh

# 4. First push sets the upstream that push.sh needs
git remote set-url origin https://YOURUSER@github.com/YOURUSER/my-dotfiles.git
git push -u origin main
```

`install.sh` is idempotent. Existing files are backed up to
`~/.dotfiles-backup-<timestamp>/` before being replaced with symlinks.
`SKIP_AGENT=1 ./install.sh` skips the background agents.

## ⚠️ Make your copy PRIVATE

The agents commit and (hourly) push **with no human review**. The gitleaks gate
is a safety net, not a guarantee — keep your real dotfiles private. Secrets
belong in `~/.zshrc.local`, which is gitignored and sourced if present.

## What's in the box

| File | Purpose |
|---|---|
| `bootstrap.sh` | Zero-to-ready: Homebrew → `.Brewfile` → Claude CLI → `install.sh` → signing keys → AI stack → verify |
| `install.sh` | Symlinks everything, generates + bootstraps both launchd agents. Idempotent |
| `sync.sh` | Commit engine: dump Brewfile → **gitleaks scan** → commit drift → notify (no push) |
| `push.sh` | Push engine (hourly): **gitleaks scan outgoing commits** → push → notify |
| `launchd/com.dotfiles-sync.plist.template` | The commit agent; `install.sh` fills in your paths |
| `launchd/com.dotfiles-push.plist.template` | The hourly push agent |
| `install/signing-keys.sh` | Generates SSH commit-signing keys locally (optional; reads emails from git config) |
| `install/ai-stack.sh` | Reinstalls your Claude Code plugins + MCP servers (user scope). Trim to taste |
| `.gitconfig` | Identity placeholders + battle-tested defaults + aliases; optional signing (commented) |
| `.gitconfig-work` | Work email, auto-applied to repos under your work dir via `includeIf` |
| `.zshrc` / `.zprofile` | Minimal shell + guarded oh-my-zsh + `dotsync` alias + `~/.zshrc.local` secrets hook |
| `.claude/CLAUDE.md` | Generic skeleton for your global Claude Code instructions (replace it) |
| `.claude/settings.json` | Theme + enabled plugins + marketplaces (no secrets) |
| `.claude/skills/` | Drop skills here to version them; symlinked only when non-empty |
| `.gitignore_global` | `.DS_Store`, swap files, machine-local `settings.local.json` |
| `.Brewfile` | Seed package list (keeps `gitleaks`) — replaced by your real one on first sync |

## Design decisions (the why)

- **Secret gate is fail-closed** — missing scanner or any hit *stops* the
  operation. The recoverable failure (a paused sync) is always preferred over the
  unrecoverable one (a pushed secret).
- **Commit ≠ push** — two agents, ~1h apart. The gap is a review window for *all*
  unreviewed change, not just secrets. Trade-off: off-machine durability is delayed
  until the push lands.
- **Individual `WatchPaths`, never the repo root** — commits mutate `.git/`;
  watching the root makes the agent trigger itself in a loop. Trade-off: brand-new
  files in deep subdirectories wait for the daily run.
- **Plists are generated and copied, not symlinked** — launchd is unreliable with
  symlinked job definitions on modern macOS, and can't expand `$HOME` itself.
- **Scripts set their own PATH** — launchd jobs get a minimal environment;
  "works in my terminal, not in launchd" is almost always a PATH problem.
- **The AI stack is a script, not committed config** — `~/.claude.json` and project
  `.mcp.json` hold tokens and are never versioned. Re-running `ai-stack.sh` rebuilds
  the whole stack on a fresh machine.
- **Credentials are never backed up** — recovery is logging in again
  (`gh auth login`, `claude login`). Seconds, by design.
- **Username pinned in the remote URL** — macOS keychain keys credentials per host
  by default, so a second GitHub account can silently overwrite your push auth.
  With `https://YOU@github.com/…`, credentials are keyed per host **and** user.

## Managing the agents

```sh
launchctl list | grep dotfiles                              # are they running?
tail -f ~/Library/Logs/dotfiles-sync.log                    # commit activity
tail -f ~/Library/Logs/dotfiles-push.log                    # push activity
launchctl bootout gui/$(id -u)/com.dotfiles-sync            # uninstall commit agent
launchctl bootout gui/$(id -u)/com.dotfiles-push            # uninstall push agent
dotsync                                                     # manual commit, any time
git push                                                    # manual push, any time
```

## Adding a new dotfile

```sh
mv ~/.foo /path/to/repo/.foo && ln -s /path/to/repo/.foo ~/.foo
```

Then add `.foo` to the `FILES` array in `install.sh` and a `WatchPaths` entry in
`launchd/com.dotfiles-sync.plist.template`, and re-run `./install.sh`.

---

MIT — use it, fork it, break it, improve it.
