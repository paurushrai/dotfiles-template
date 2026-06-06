export PATH="$HOME/.local/bin:$PATH"

# Manual dotfiles sync (the launchd agent does this automatically on brew
# changes + daily; this is the on-demand version)
alias dotsync='bash "$(dirname "$(readlink ~/.zshrc)")/sync.sh"'

# Machine-local config & secrets (NOT in the dotfiles repo — keep it that way)
[[ -f "$HOME/.zshrc.local" ]] && source "$HOME/.zshrc.local"
