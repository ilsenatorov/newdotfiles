# Nested shells re-run the prepends below.
typeset -U path PATH

ZSH="${ZSH:-$HOME/.oh-my-zsh}"
export ZSH
# starship, at the bottom, replaces any oh-my-zsh theme.
ZSH_THEME=""

plugins=(git
	sudo
	zsh-autosuggestions
	zsh-syntax-highlighting)

# Before oh-my-zsh.sh, which runs compinit itself.
fpath+=~/.zfunc

source $ZSH/oh-my-zsh.sh
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}'

export EDITOR=nvim
export VISUAL=nvim
# Same as sync-setup.sh's environment.d file, which ssh shells don't read.
export GIT_OPTIONAL_LOCKS=0
alias vim=nvim
# TERM is left alone: kitty sets its own, and xterm-256color would lose true colour and undercurl.
export BROWSER=/usr/bin/brave

HISTFILE=~/.zsh_history
HISTSIZE=50000
SAVEHIST=50000
setopt HIST_IGNORE_ALL_DUPS HIST_REDUCE_BLANKS HIST_VERIFY SHARE_HISTORY \
	EXTENDED_HISTORY HIST_IGNORE_SPACE

# `--cmd cd`: plain cd learns to jump on a partial match.
command -v zoxide >/dev/null && eval "$(zoxide init zsh --cmd cd)"

# Parsed in pure zsh, so no jq process per shell; base.json has one "name": "#hex" pair per line.
typeset -A _base
for _l in "${(@f)$(<$HOME/dotfiles/matugen/base.json)}"; do
	[[ $_l =~ '"([a-z_]+)": "(#[0-9A-Fa-f]+)"' ]] && _base[$match[1]]=$match[2]
done
export FZF_DEFAULT_OPTS="--color=bg+:$_base[bg_alt],bg:-1,spinner:$_base[cyan] \
--color=hl:$_base[red],fg:$_base[fg],header:$_base[red],info:$_base[yellow] \
--color=pointer:$_base[cyan],marker:$_base[green],fg+:$_base[fg_bright] \
--color=prompt:$_base[yellow],hl+:$_base[red],border:$_base[border] \
--border=rounded --height=40% --layout=reverse"
unset _base _l
if command -v fd >/dev/null; then
	export FZF_DEFAULT_COMMAND="fd --type f --hidden --exclude .git"
	export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
fi
# Ships in /usr/share/fzf on Arch; not sourced by the fzf package itself.
[ -r /usr/share/fzf/key-bindings.zsh ] && source /usr/share/fzf/key-bindings.zsh
[ -r /usr/share/fzf/completion.zsh ] && source /usr/share/fzf/completion.zsh

if command -v eza >/dev/null; then
	alias ls='eza --icons --group-directories-first'
	alias ll='eza --icons --group-directories-first -l --git'
	alias la='eza --icons --group-directories-first -la --git'
	alias lt='eza --icons --group-directories-first --tree'
fi
if command -v bat >/dev/null; then
	alias cat='bat --paging=never'
	export BAT_THEME=ansi
	export MANPAGER="sh -c 'col -bx | bat -l man -p'"
fi

alias ranger='ranger -r ~/dotfiles/ranger'
alias r='ranger -r ~/dotfiles/ranger --choosedir=$HOME/.rangerdir; LASTDIR=`cat $HOME/.rangerdir`; cd "$LASTDIR"'

export STARSHIP_CONFIG="$HOME/.config/starship/starship.toml"
eval "$(starship init zsh)"

# starship has no enable_transience for zsh, so redraw each submitted prompt with its `transient` profile.
_STARSHIP_PROMPT=$PROMPT
_STARSHIP_RPROMPT=$RPROMPT
# Single-quoted: promptsubst re-runs it at redraw, so ❯ still shows the right exit status.
_STARSHIP_TRANSIENT_PROMPT='$('/usr/bin/starship' prompt --profile transient --status="${STARSHIP_CMD_STATUS:-0}" --keymap="${KEYMAP:-}")'

zle -A accept-line _starship_orig_accept_line
_starship_transient_accept_line() {
	# Clears zsh-autosuggestions' grey text, which would otherwise stay on the redrawn line.
	POSTDISPLAY=""
	PROMPT=$_STARSHIP_TRANSIENT_PROMPT RPROMPT=""
	zle .reset-prompt
	PROMPT=$_STARSHIP_PROMPT RPROMPT=$_STARSHIP_RPROMPT
	zle _starship_orig_accept_line
}
zle -N accept-line _starship_transient_accept_line

# Before the local tail, so that can prepend something that wins.
export PATH="$HOME/.local/bin:$PATH"

# Per-machine tail, outside the repo; install.sh seeds it once.
[ -r "$HOME/.zshrc.local" ] && . "$HOME/.zshrc.local"

# Reattach to the same tmux session. By Tailscale IP: the server firewall drops mosh on the LAN address.
alias hs='mosh ilya@$(tailscale ip -4 homeserver) -- tmux new -A -s main'

# One board per connection: tmux panes inherit SSH_TTY, hence the $TMUX check.
alias motd="$HOME/dotfiles/motd.sh"
if [[ -o login && -n $SSH_TTY && -z $TMUX && -x $HOME/dotfiles/motd.sh ]]; then
	"$HOME/dotfiles/motd.sh"
fi

[ -x ~/miniconda3/bin/conda ] && eval "$(~/miniconda3/bin/conda shell.zsh hook)"
