#!/usr/bin/env bash
# Generate the SSH commit-signing keys referenced by .gitconfig / .gitconfig-work
# and rebuild ~/.ssh/allowed_signers. Idempotent — safe to re-run.
#
# WHY this lives in setup, not as committed key material:
#   If you enable signing, .gitconfig sets commit.gpgsign=true and points
#   user.signingkey at these files. On a fresh machine the private keys don't
#   exist (they MUST never be committed), so every `git commit` would fail with
#   "could not read signing key". We regenerate keys locally; the public halves
#   are printed for re-registration on GitHub.
#
# Emails are READ from your git config (never hardcoded here). Edit .gitconfig
# and .gitconfig-work with your real emails before running this.
#
# After it runs, register the printed PUBLIC keys as *Signing Keys* (not auth
# keys) on the matching GitHub accounts.
set -uo pipefail

SSH_DIR="$HOME/.ssh"
PERSONAL_KEY="$SSH_DIR/id_ed25519_signing"
WORK_KEY="$SSH_DIR/id_ed25519_signing_work"
ALLOWED="$SSH_DIR/allowed_signers"

PERSONAL_EMAIL="$(git config --get user.email 2>/dev/null || true)"
WORK_EMAIL="$(git config -f "$HOME/.gitconfig-work" --get user.email 2>/dev/null || true)"

placeholder() { [[ -z "$1" || "$1" == you@*-email.com ]]; }
if placeholder "$PERSONAL_EMAIL"; then
  echo "ERROR  personal email is unset/placeholder — edit .gitconfig first." >&2
  exit 1
fi

mkdir -p "$SSH_DIR" && chmod 700 "$SSH_DIR"

# gen_key <path> <email-comment>; creates an unencrypted ed25519 key if absent.
gen_key() {
  local path="$1" email="$2"
  if [[ -f "$path" ]]; then
    echo "ok     $(basename "$path") already present"
  else
    ssh-keygen -t ed25519 -f "$path" -C "$email git signing" -N "" -q
    echo "new    generated $(basename "$path") — register its public key (below)"
  fi
}

gen_key "$PERSONAL_KEY" "$PERSONAL_EMAIL"

# Rebuild allowed_signers so local `git log --show-signature` validates.
# Public-key-only file; kept out of the repo to avoid absolute-path coupling.
{
  printf '%s namespaces="git" %s\n' "$PERSONAL_EMAIL" "$(awk '{print $1" "$2}' "$PERSONAL_KEY.pub")"
} > "$ALLOWED"

if ! placeholder "$WORK_EMAIL"; then
  gen_key "$WORK_KEY" "$WORK_EMAIL"
  printf '%s namespaces="git" %s\n' "$WORK_EMAIL" "$(awk '{print $1" "$2}' "$WORK_KEY.pub")" >> "$ALLOWED"
fi
echo "ok     rebuilt $ALLOWED"

printf '\nPublic signing keys — add each as a *Signing Key* on its GitHub account:\n'
printf '  [personal] %s\n' "$(cat "$PERSONAL_KEY.pub")"
[[ -f "$WORK_KEY.pub" ]] && printf '  [work]     %s\n' "$(cat "$WORK_KEY.pub")"
