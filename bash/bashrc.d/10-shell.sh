# shellcheck shell=bash
# History, shell options and environment.

# ignoreboth: skip duplicates and commands starting with a space (use it for secrets).
HISTCONTROL=ignoreboth
HISTSIZE=100000
HISTFILESIZE=200000
HISTTIMEFORMAT='%F %T '
shopt -s histappend

shopt -s checkwinsize autocd cdspell checkjobs
unset MAILCHECK

for EDITOR in vim vi; do
	command -v "$EDITOR" >/dev/null && break
done
export EDITOR VISUAL=$EDITOR

# Already loaded by the stock files for most users, but not for root on Debian.
if [[ -z ${BASH_COMPLETION_VERSINFO-} && -r /usr/share/bash-completion/bash_completion ]]; then
	# shellcheck source=/dev/null
	. /usr/share/bash-completion/bash_completion
fi

# Log out idle sessions left open on a serial console (VMs, cloud consoles).
# TMOUT may already be set, possibly readonly, by the system policy: leave it alone.
if [[ -z ${TMOUT-} && $(tty) =~ ^/dev/tty(S|AMA)[0-9]+$ ]]; then
	TMOUT=600
fi
