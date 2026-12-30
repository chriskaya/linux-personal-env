# shellcheck shell=bash
# Prompt: [exit code] [running:stopped jobs] user@host:path [git branch] $
#
# SECURITY: PS1 must never contain a command substitution, nor any value taken from the
# environment (path, branch...). Bash expands PS1 *after* replacing \w, so a directory name
# would be parsed as code. Use \w as is, and reference other values by variable name.

# Set __lpe_disk to the disk usage (%) of the current directory. Refreshed when the
# directory changes or every 30s, and killed after 0.5s so a dead mount cannot hang us.
__lpe_disk_usage() {
	[[ $PWD == "${__lpe_disk_pwd-}" ]] && ((SECONDS < __lpe_disk_expiry)) && return
	__lpe_disk_pwd=$PWD
	__lpe_disk_expiry=$((SECONDS + 30))
	__lpe_disk=$(timeout -s KILL 0.5 df --output=pcent . 2>/dev/null)
	__lpe_disk=${__lpe_disk//[!0-9]/}
	__lpe_disk=${__lpe_disk:-0}
}

__lpe_prompt() {
	local rc=$? running stopped colon='' path='\[\e[36m\]'
	local reset='\[\e[0m\]' red='\[\e[31m\]' green='\[\e[32m\]' yellow='\[\e[33m\]'

	history -a

	PS1=$reset
	((rc == 0)) || PS1+="$red$rc$reset "

	running=$(jobs -rp) stopped=$(jobs -sp)
	if [[ -n $running$stopped ]]; then
		running=${running:+$(wc -l <<<"$running")} stopped=${stopped:+$(wc -l <<<"$stopped")}
		PS1+="$green$running$reset:$yellow$stopped$reset "
	fi

	__lpe_disk_usage
	if ((__lpe_disk > 95)); then
		colon=$red
	elif ((__lpe_disk > 90)); then
		colon=$yellow
	fi
	[[ -w . ]] || path=$yellow
	PS1+="$__lpe_user$__lpe_host$colon:$reset$path"
	# Do not send control characters (terminal escape sequences) found in directory names.
	__lpe_path=${PWD//[[:cntrl:]]/?}
	# shellcheck disable=SC2016 # expanded by the prompt, see SECURITY above
	if [[ $__lpe_path == "$PWD" ]]; then PS1+='\w'; else PS1+='${__lpe_path}'; fi
	PS1+=$reset

	# Branch name, or short commit when HEAD is detached. Empty outside a repository.
	__lpe_git=$(git symbolic-ref --short -q HEAD 2>/dev/null || git rev-parse --short HEAD 2>/dev/null)
	# shellcheck disable=SC2016 # expanded by the prompt, see SECURITY above
	[[ -z $__lpe_git ]] || PS1+=" $yellow"'[${__lpe_git}]'"$reset"

	PS1+='\$ '
	return "$rc"
}

if [[ ${TERM-} != dumb ]]; then
	# User: red for root, yellow for system accounts.
	if ((EUID == 0)); then
		__lpe_user='\[\e[31m\]\u\[\e[0m\]'
	elif ((EUID < 1000)); then
		__lpe_user='\[\e[33m\]\u\[\e[0m\]'
	else
		__lpe_user='\u'
	fi

	# Host: red on a serial console.
	if [[ $(tty) =~ ^/dev/tty(S|AMA)[0-9]+$ ]]; then
		__lpe_host='\[\e[31m\]@\h\[\e[0m\]'
	else
		__lpe_host='\[\e[32m\]@\h\[\e[0m\]'
	fi

	# Run first to read $?, and keep the hooks set by others (Fedora, VTE, direnv...).
	if [[ " ${PROMPT_COMMAND[*]-} " != *" __lpe_prompt "* ]]; then
		PROMPT_COMMAND=(__lpe_prompt "${PROMPT_COMMAND[@]}")
	fi
fi
