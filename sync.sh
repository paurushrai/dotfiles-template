#!/usr/bin/env bash
# Auto-sync dotfiles: snapshot Homebrew packages, commit any drift, push.
# Invoked by launchd (com.dotfiles-sync) on Cellar changes + daily, or manually
# via the `dotsync` alias.
set -uo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin"

# Keep the Brewfile true without anyone remembering to dump it
brew bundle dump --global --force --quiet 2>/dev/null

cd "$REPO" || exit 1
git add -A
git diff --cached --quiet && exit 0   # nothing changed → exit silently

CHANGED="$(git diff --cached --name-only | tr '\n' ' ' | sed 's/ $//')"
git commit -q -m "chore: auto-sync ${CHANGED} ($(date '+%Y-%m-%d %H:%M'))"

notify() {
  # Tip: System Settings → Notifications → Script Editor → "Alerts"
  # makes these stay on screen until dismissed.
  osascript -e "display notification \"$1\" with title \"dotfiles sync\"" 2>/dev/null || true
}

if git push -q 2>/dev/null; then
  notify "Committed & pushed: $CHANGED"
else
  notify "Committed locally: $CHANGED — push failed (offline?), retrying next sync"
fi
