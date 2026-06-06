# dotfiles-template

A macOS dotfiles setup that **maintains itself**: one real copy of every config file (symlinked, never copied), and a native launchd agent that auto-commits and pushes every change — including your Homebrew package list — within seconds of it happening.

No cron. No third-party watchers. No "remember to sync." Just git, symlinks, and the OS.

```
brew install jq
# ... 8 seconds later, with zero shell involvement:
# ✓ commit "chore: auto-sync .Brewfile" pushed to your repo
# 🔔 notification: "Committed & pushed: .Brewfile"
```

## How it works

**1. One file, two addresses.** Real files live in this repo; `$HOME` holds symlinks. Writes go *through* the symlink — run `git config --global`, and the repo file changes instantly. There is nothing to sync because there's never a second copy.

**2. The OS watches for changes.** A launchd agent uses `WatchPaths` to fire on filesystem events:
- `/opt/homebrew/Cellar` changes (any install/uninstall, from any shell or script) → `.Brewfile` re-dumped, committed, pushed — in seconds
- Any tracked dotfile edited → committed within a minute
- Daily noon run as a catch-all, and `ThrottleInterval` batches rapid changes into one commit

**3. It tells you what it did.** Native macOS notification naming the changed files, only when something was actually committed. (Set System Settings → Notifications → Script Editor → **Alerts** to make them stay until dismissed.)

## Quick start

```sh
# 1. Use this template (button above), make YOUR repo PRIVATE — see warning below
gh repo create my-dotfiles --private --template YOURUSER/dotfiles-template --clone
cd my-dotfiles

# 2. Make it yours
#    - .gitconfig: your name + personal email
#    - .gitconfig-work: your work email; adjust the includeIf path in .gitconfig
#    - .Brewfile: will be auto-replaced by your real package list on first sync

# 3. Link everything + start the agent
./install.sh

# 4. Pin your username in the remote (protects against multi-account keychain collisions)
git remote set-url origin https://YOURUSER@github.com/YOURUSER/my-dotfiles.git
```

`install.sh` is idempotent — safe to re-run any time. Existing files are backed up to `~/.dotfiles-backup-<timestamp>/` before being replaced with symlinks. `SKIP_AGENT=1 ./install.sh` skips the background agent.

## ⚠️ Make your copy PRIVATE

The agent **pushes automatically, with no human review**. On a public repo, one mistake — a token pasted into `.zshrc` instead of `.zshrc.local` — is published and scraped by bots within seconds. Keep your real dotfiles private; secrets belong in `~/.zshrc.local`, which is gitignored and sourced if present.

## What's in the box

| File | Purpose |
|---|---|
| `install.sh` | Symlinks everything, generates + bootstraps the launchd agent. Idempotent |
| `sync.sh` | The engine: dump Brewfile → commit drift → push → notify |
| `launchd/com.dotfiles-sync.plist.template` | The agent definition; `install.sh` fills in your paths |
| `.gitconfig` | Identity placeholders + battle-tested defaults (rebase pulls, auto-remote, rerere, zdiff3…) |
| `.gitconfig-work` | Work email, auto-applied to repos under your work directory via `includeIf` |
| `.zshrc` / `.zprofile` | Minimal shell setup + `dotsync` alias + `~/.zshrc.local` secrets hook |
| `.gitignore_global` | `.DS_Store`, never again |
| `.Brewfile` | Seed package list — replaced by your real one on first sync |

## Design decisions (the why)

- **Individual `WatchPaths` entries, never the repo root** — commits mutate `.git/`; watching the root makes the agent trigger itself in a loop. Trade-off: brand-new files in deep subdirectories wait for the daily run.
- **Plist is generated and copied, not symlinked** — launchd is unreliable with symlinked job definitions on modern macOS, and can't expand `$HOME` itself.
- **The script sets its own PATH** — launchd jobs get a minimal environment; "works in my terminal, not in launchd" is almost always a PATH problem.
- **Silent on no-ops** — a notification that fires constantly is one you've learned to ignore.
- **Credentials are never backed up** — the recovery plan for a secret is logging in again (`gh auth login`). Ten seconds, by design.
- **Username pinned in the remote URL** — macOS keychain keys credentials per host by default, so a second GitHub account can silently overwrite your push auth. With `https://YOU@github.com/…`, credentials are keyed per host **and** user.

## Managing the agent

```sh
launchctl list | grep dotfiles-sync                      # is it running?
tail -f ~/Library/Logs/dotfiles-sync.log                 # what happened?
launchctl bootout gui/$(id -u)/com.dotfiles-sync         # uninstall
dotsync                                                   # manual sync, any time
```

## Adding a new dotfile

```sh
mv ~/.foo /path/to/repo/.foo && ln -s /path/to/repo/.foo ~/.foo
```

Then add `.foo` to the `FILES` array in `install.sh` and a `WatchPaths` entry in the plist template, and re-run `./install.sh`.

---

MIT — use it, fork it, break it, improve it.
