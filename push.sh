#!/usr/bin/env bash
# Push committed dotfiles to origin, hourly via launchd (com.dotfiles-push).
# Decoupled from sync.sh (commit-only) so a ~1h review window sits between local
# commit and remote push — unreviewed changes don't ship on their own in seconds.
#
# The secret gate runs HERE too — push is the actual egress point. Only the
# unpushed commit range is scanned (cheap), and the push aborts fail-closed on
# any hit. This also covers commits made outside sync.sh (e.g. manual commits)
# that skipped the commit-time gate.
#
# No-op when there's nothing to push. Offline-safe: commits wait for the next hour.
#
# First push must be manual to set the upstream: `git push -u origin main`.
# Until an upstream exists, @{u} is undefined and this script no-ops.
set -uo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin"

notify() {
  osascript -e "display notification \"$1\" with title \"dotfiles push\"" 2>/dev/null || true
}

cd "$REPO" || exit 1

AHEAD="$(git rev-list --count '@{u}..HEAD' 2>/dev/null || echo 0)"
[ "${AHEAD:-0}" -gt 0 ] 2>/dev/null || exit 0   # nothing to push (or no upstream) — done

# Egress secret gate — fail CLOSED. Scan only the commits about to leave this machine.
if ! command -v gitleaks >/dev/null 2>&1; then
  notify "gitleaks missing — push BLOCKED (fail-closed). Run: brew install gitleaks"
  exit 1
fi
if ! gitleaks git --log-opts='@{u}..HEAD' --redact --no-banner >/dev/null 2>&1; then
  notify "SECRET in unpushed commits — push ABORTED. Inspect: git log @{u}..HEAD -p"
  exit 1
fi

if git push -q 2>/dev/null; then
  notify "Pushed ${AHEAD} commit(s) to origin."
else
  notify "Push failed (offline?) — ${AHEAD} commit(s) pending, retry next hour."
fi
