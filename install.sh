#!/usr/bin/env bash
# Symlink dotfiles from this repo into $HOME and install the auto-sync agent.
# Idempotent: existing correct symlinks are skipped; real files are backed up first.
#
# Usage:
#   ./install.sh              # symlinks + auto-sync launchd agent
#   SKIP_AGENT=1 ./install.sh # symlinks only (no background agent)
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
)

for f in "${FILES[@]}"; do
  src="$DOTFILES_DIR/$f"
  dst="$HOME/$f"

  if [[ ! -e "$src" ]]; then
    echo "skip   $f (not in repo)"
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

# Install + start the auto-sync launchd agent.
# The plist is GENERATED from the template (launchd can't expand $HOME) and
# COPIED into place — launchd is unreliable with symlinked plists on modern macOS.
if [[ "${SKIP_AGENT:-0}" != "1" ]]; then
  LABEL="com.dotfiles-sync"
  PLIST_DST="$HOME/Library/LaunchAgents/$LABEL.plist"
  mkdir -p "$HOME/Library/LaunchAgents" "$HOME/Library/Logs"
  sed -e "s|__DOTFILES_DIR__|$DOTFILES_DIR|g" \
      -e "s|__HOME__|$HOME|g" \
      "$DOTFILES_DIR/launchd/$LABEL.plist.template" > "$PLIST_DST"
  launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
  launchctl bootstrap "gui/$(id -u)" "$PLIST_DST"
  echo "agent  $LABEL (auto-commits brew/dotfile changes)"
else
  echo "agent  skipped (SKIP_AGENT=1)"
fi

echo "Done. Restart your shell. Edit .gitconfig with YOUR name/email before first commit."
