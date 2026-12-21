# Created by newuser for 5.9

# Add snap to the PATH
export PATH=$PATH:$HOME/.local/bin:/snap/bin
export VISUAL=nvim
export EDITOR="$VISUAL"
export CDPATH=".:..:$HOME"
export OPENAI_API_KEY=dummy

# Set the directory for the zinit plugin manager
ZINIT_HOME="${XDG_DATA_HOME:-$HOME/.local/share}/zinit/zinit.git"

# Download and install zinit
if [ ! -d "$ZINIT_HOME" ]; then
    mkdir -p "$(dirname "$ZINIT_HOME")"
    git clone https://github.com/zdharma-continuum/zinit.git "$ZINIT_HOME"
fi

# Source zinit
source "$ZINIT_HOME/zinit.zsh"
source ~/.zsh/catppuccin_mocha-zsh-syntax-highlighting.zsh

zinit ice depth=1;

# Add in zsh-syntax-highlighting
zinit light zsh-users/zsh-syntax-highlighting

# Add in zsh-autosuggestions
zinit light zsh-users/zsh-autosuggestions

# Add in zsh-completions
zinit light zsh-users/zsh-completions

# Load autocomplete
autoload -U compinit && compinit

# oh-my-posh
eval "$(oh-my-posh init zsh --config $HOME/.config/ohmyposh/pure.omp.json)"

# add .bash_aliases
if [ -f ~/.bash_aliases ]; then
    source ~/.bash_aliases
fi

# local secrets (untracked)
if [ -f ~/.zshrc.local ]; then
    source ~/.zshrc.local
fi

setopt APPEND_HISTORY
setopt SHARE_HISTORY
HISTFILE=$HOME/.zhistory
SAVEHIST=1000
HISTSIZE=999
setopt HIST_EXPIRE_DUPS_FIRST
setopt EXTENDED_HISTORY
# Up/Down: move within multiline buffer; at the edge, search history
bindkey '\e[A' up-line-or-search
bindkey '\e[B' down-line-or-search

# Home/End keys (covers \e[H, \eOH, \e[1~, \e[7~ variants per terminal)
bindkey '\e[H' beginning-of-line
bindkey '\e[1~' beginning-of-line
bindkey '\eOH' beginning-of-line
bindkey '\e[7~' beginning-of-line
bindkey '\e[F' end-of-line
bindkey '\e[4~' end-of-line
bindkey '\eOF' end-of-line
bindkey '\e[8~' end-of-line

# Ctrl+R fuzzy history search via fzf (Ctrl+T files, Alt+C cd)
if command -v fzf >/dev/null; then
    source <(fzf --zsh)
else
    # stock zsh binds ^R to redisplay; keep basic history search as fallback
    bindkey '^R' history-incremental-search-backward
fi

# opencode
export PATH=/home/z/.opencode/bin:$PATH
