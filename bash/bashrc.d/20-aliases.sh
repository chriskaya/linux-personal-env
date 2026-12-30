# shellcheck shell=bash
# Colors, aliases and small helpers.

[[ -n ${LS_COLORS-} ]] || eval "$(dircolors -b)"

alias ls='ls --color=auto'
alias grep='grep --color=auto'
alias diff='diff --color=auto'
alias ip='ip -color=auto'

alias l='ls -lAFh'
alias la='ls -lAh'
alias ll='ls -lh'
alias ltr='ls -lAhtr'

alias ..='cd ..'
alias ...='cd ../..'
alias ....='cd ../../..'

alias h='history'
alias j='jobs -l'

# Drop aliases of the same name first: they would be expanded in the definitions below.
unalias man uncmt monip 2>/dev/null

# Colored man pages. MANROFFOPT=-c is needed by groff >= 1.23.
man() {
	MANROFFOPT=-c \
		LESS_TERMCAP_md=$'\e[1;31m' LESS_TERMCAP_me=$'\e[0m' \
		LESS_TERMCAP_us=$'\e[1;32m' LESS_TERMCAP_ue=$'\e[0m' \
		LESS_TERMCAP_so=$'\e[1;44;33m' LESS_TERMCAP_se=$'\e[0m' \
		command man "$@"
}

# Print a config file without blank lines and # comments.
uncmt() { command grep -Ehv '^[[:blank:]]*(#|$)' "$@"; }

# Print the public IP address.
monip() { curl -fsS --max-time 5 https://icanhazip.com; }
