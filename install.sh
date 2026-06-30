#!/usr/bin/env bash
# Symlink dotfiles from this repo into $HOME and install the launchd agents.
# Idempotent: existing correct symlinks are skipped; real files are backed up first.
#
# Usage:
#   ./install.sh              # symlinks + sync/push launchd agents
#   SKIP_AGENT=1 ./install.sh # symlinks only (no background agents)
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKUP_DIR="$HOME/.dotfiles-backup-$(date +%Y%m%d-%H%M%S)"

FILES=(
  .gitconfig
  .gitconfig-work
  .gitignore_global
  .zshrc
  .zprofile
  .Brewfile
  .claude/CLAUDE.md
  .claude/settings.json
  .claude/skills
)

for f in "${FILES[@]}"; do
  src="$DOTFILES_DIR/$f"
  dst="$HOME/$f"

  if [[ ! -e "$src" ]]; then
    echo "skip   $f (not in repo)"
    continue
  fi

  # Never symlink an empty skills dir over an existing ~/.claude/skills.
  if [[ "$f" == ".claude/skills" && -d "$src" && -z "$(ls -A "$src" 2>/dev/null)" ]]; then
    echo "skip   $f (empty — add skills to version them)"
    continue
  fi

  if [[ -L "$dst" && "$(readlink "$dst")" == "$src" ]]; then
    echo "ok     $f (already linked)"
    continue
  fi

  if [[ -e "$dst" || -L "$dst" ]]; then
    mkdir -p "$BACKUP_DIR/$(dirname "$f")"
    mv "$dst" "$BACKUP_DIR/$f"
    echo "backup $f -> $BACKUP_DIR/"
  fi

  mkdir -p "$(dirname "$dst")"
  ln -s "$src" "$dst"
  echo "link   $f"
done

# Install + start the launchd agents (sync = commit, push = ship).
# Each plist is GENERATED from its template (launchd can't expand $HOME) and
# COPIED into place — launchd is unreliable with symlinked plists on modern macOS.
if [[ "${SKIP_AGENT:-0}" != "1" ]]; then
  mkdir -p "$HOME/Library/LaunchAgents" "$HOME/Library/Logs"
  for tmpl in "$DOTFILES_DIR"/launchd/*.plist.template; do
    [[ -e "$tmpl" ]] || continue
    label="$(basename "$tmpl" .plist.template)"
    plist_dst="$HOME/Library/LaunchAgents/$label.plist"
    sed -e "s|__DOTFILES_DIR__|$DOTFILES_DIR|g" \
        -e "s|__HOME__|$HOME|g" \
        "$tmpl" > "$plist_dst"
    launchctl bootout "gui/$(id -u)/$label" 2>/dev/null || true
    launchctl bootstrap "gui/$(id -u)" "$plist_dst"
    echo "agent  $label"
  done
else
  echo "agent  skipped (SKIP_AGENT=1)"
fi

echo "Done. Restart your shell. Edit .gitconfig with YOUR name/email before first commit."
