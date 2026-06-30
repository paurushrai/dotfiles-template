#!/usr/bin/env bash
# Single entry point to stand up a fresh macOS machine from zero. Idempotent —
# safe to re-run any time.
#
#   gh repo clone YOURUSER/my-dotfiles ~/dotfiles   # or wherever you keep it
#   bash ~/dotfiles/bootstrap.sh
#
# Order is deliberate; each step assumes the previous one ran:
#   0. Homebrew         package manager
#   1. brew bundle      CLI deps from .Brewfile (gitleaks, gh, git, jq, tree…)
#   2. Claude Code CLI  the harness (native installer — not a brew package)
#   3. install.sh       symlinks (gitconfig, zsh, .claude, Brewfile) + launchd agents
#   4. signing-keys.sh  SSH commit-signing keys — ONLY if commit.gpgsign is enabled
#   5. ai-stack.sh      Claude plugins + MCP servers (user-scoped) — if claude present
#   6. verify           assert the pieces that silently rot if a step half-failed
#
# Credentials never migrate by design — `gh auth login` and `claude login` are
# manual, called out at the end.
set -uo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

step() { printf '\n\033[1;34m==> %s\033[0m\n' "$1"; }
warn() { printf '\033[1;33mWARN %s\033[0m\n' "$1"; }

step "0/6  Homebrew"
if command -v brew >/dev/null 2>&1; then
  echo "ok     already installed"
else
  NONINTERACTIVE=1 /bin/bash -c \
    "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi
eval "$(/opt/homebrew/bin/brew shellenv 2>/dev/null || true)"

step "1/6  Homebrew packages (.Brewfile)"
# Use the repo file directly: install.sh (step 3) is what symlinks ~/.Brewfile,
# so --global isn't valid yet on a fresh machine.
brew bundle --file="$DOTFILES_DIR/.Brewfile" || warn "brew bundle reported failures — review above"

step "2/6  Claude Code CLI"
if command -v claude >/dev/null 2>&1; then
  echo "ok     $(claude --version)"
else
  curl -fsSL https://claude.ai/install.sh | bash
  command -v claude >/dev/null 2>&1 \
    && echo "ok     $(claude --version)" \
    || warn "claude not on PATH yet — restart your shell, then re-run steps 5"
fi

step "3/6  Symlinks + launchd agents (install.sh)"
bash "$DOTFILES_DIR/install.sh"

step "4/6  SSH commit-signing keys (signing-keys.sh)"
# Only relevant if you opted into signing in .gitconfig — otherwise skip cleanly.
if [[ "$(git config --get commit.gpgsign 2>/dev/null)" == "true" ]]; then
  bash "$DOTFILES_DIR/install/signing-keys.sh"
else
  echo "skip   commit signing not enabled in .gitconfig (uncomment to use)"
fi

step "5/6  Claude AI stack — plugins + MCP servers (ai-stack.sh)"
if command -v claude >/dev/null 2>&1; then
  bash "$DOTFILES_DIR/install/ai-stack.sh"
else
  warn "skipped ai-stack.sh — claude CLI not available this shell"
fi

step "6/6  Verify"
fail=0
check() { # check <label> <test-cmd...>
  local label="$1"; shift
  if "$@" >/dev/null 2>&1; then echo "ok     $label"; else warn "$label"; fail=1; fi
}
check "gitleaks on PATH (secret gate dep)" command -v gitleaks
check "~/.gitconfig linked"                test -L "$HOME/.gitconfig"
check "~/.zshrc linked"                    test -L "$HOME/.zshrc"
check "sync agent loaded"                  launchctl list com.dotfiles-sync
check "push agent loaded"                  launchctl list com.dotfiles-push

printf '\n'
if [[ "$fail" -eq 0 ]]; then
  echo "Bootstrap complete. Manual, by-design steps that don't migrate:"
else
  warn "Bootstrap finished with warnings above — resolve, then re-run (idempotent)."
fi
cat <<'NEXT'
  - edit .gitconfig / .gitconfig-work with your real name + emails
  - gh auth login                          (push credentials)
  - claude login                           (Claude Code + claude.ai connectors)
  - git push -u origin main                (first push; sets the upstream push.sh needs)
NEXT
