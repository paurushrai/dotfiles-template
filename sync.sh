#!/usr/bin/env bash
# Auto-sync dotfiles: snapshot Homebrew packages, scan for secrets, commit drift.
# Invoked by launchd (com.dotfiles-sync) on Cellar changes + daily, or manually
# via the `dotsync` alias.
#
# Commit-only by design — pushing is a separate, decoupled step (push.sh, hourly).
# A secret committed locally is recoverable (amend/reset before it leaves the disk);
# one pushed to a remote is not. The gap between the two is your review window.
set -uo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin"

notify() {
  # Tip: System Settings → Notifications → Script Editor → "Alerts"
  # makes these stay on screen until dismissed.
  osascript -e "display notification \"$1\" with title \"dotfiles sync\"" 2>/dev/null || true
}

# Keep the Brewfile true without anyone remembering to dump it
brew bundle dump --global --force --quiet 2>/dev/null

cd "$REPO" || exit 1
git add -A
git diff --cached --quiet && exit 0   # nothing changed → exit silently

# Secret gate — fail CLOSED. This repo auto-commits unattended, so never commit
# unscanned. gitleaks v8: `git --staged` scans the staged diff.
if ! command -v gitleaks >/dev/null 2>&1; then
  notify "gitleaks missing — sync PAUSED (fail-closed). Run: brew install gitleaks"
  exit 1
fi
if ! gitleaks git --staged --redact --no-banner >/dev/null 2>&1; then
  notify "SECRET DETECTED — sync ABORTED, nothing committed. Inspect: git diff --cached"
  exit 1
fi

CHANGED="$(git diff --cached --name-only | tr '\n' ' ' | sed 's/ $//')"
git commit -q -m "chore: auto-sync ${CHANGED} ($(date '+%Y-%m-%d %H:%M'))"

# Commit only — push.sh ships these on its hourly cadence, after a second
# (egress) secret scan. This keeps unreviewed changes from reaching the remote
# within seconds. Trade-off: unpushed commits live only on this disk until then.
AHEAD="$(git rev-list --count '@{u}..HEAD' 2>/dev/null || echo '?')"
notify "Committed: $CHANGED — ${AHEAD} commit(s) unpushed (push.sh ships them hourly)."
