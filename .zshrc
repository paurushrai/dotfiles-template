export PATH="$HOME/.local/bin:$PATH"

# oh-my-zsh (guarded so a fresh machine works before it's installed)
if [[ -d "$HOME/.oh-my-zsh" ]]; then
  export ZSH="$HOME/.oh-my-zsh"
  ZSH_THEME="robbyrussell"
  plugins=(git)
  source "$ZSH/oh-my-zsh.sh"
fi

# Manual dotfiles sync (the launchd agent does this automatically on brew
# changes + daily; this is the on-demand version). Commit only — push.sh ships.
alias dotsync='bash "$(dirname "$(readlink ~/.zshrc)")/sync.sh"'

# Machine-local config & secrets (NOT in the dotfiles repo — keep it that way)
[[ -f "$HOME/.zshrc.local" ]] && source "$HOME/.zshrc.local"
