#!/usr/bin/env bash
# Hook this repository into the current user's dotfiles. No root access needed.
#
# Only a marked block is written to each file; the rest is left untouched. Every changed
# file is backed up first. Safe to run again, for instance after moving the repository.
set -euo pipefail

usage() {
	cat <<EOF
Usage: ${0##*/} [--uninstall]

Adds (or removes) a block loading this repository in:
  ~/.bashrc  ~/.gitconfig  ~/.vimrc  ~/.tmux.conf
EOF
}

# filter_block <set|strip> <comment leader> <top|bottom> <line>
# Copy stdin to stdout with our block updated in place or added (set), or removed (strip).
# Fail if the markers are unbalanced or duplicated.
filter_block() {
	local action=$1 leader=$2 position=$3 line=$4
	# Values go through the environment: awk -v would interpret backslashes.
	ACTION=$action POSITION=$position LINE=$line \
		BEGIN_MARK="$leader >>> linux-personal-env >>>" \
		END_MARK="$leader <<< linux-personal-env <<<" \
		awk '
		BEGIN {
			start = ENVIRON["BEGIN_MARK"]; stop = ENVIRON["END_MARK"]
			block = start "\n" ENVIRON["LINE"] "\n" stop "\n"
			set = ENVIRON["ACTION"] == "set"
		}
		$0 == start { if (inside || found) bad = 1; inside = found = 1; if (set) out = out block; next }
		$0 == stop { if (!inside) bad = 1; inside = 0; next }
		!inside { out = out $0 "\n" }
		END {
			if (bad || inside) exit 1
			if (set && !found) out = ENVIRON["POSITION"] == "top" ? block out : out block
			printf "%s", out
		}'
}

# apply <file> <comment leader> <top|bottom> <line>
apply() {
	local file=$1 leader=$2 position=$3 line=$4 new emptied=''
	[[ -e $file || $action == set ]] || return 0

	new=$(mktemp "$tmp/XXXXXX")
	if ! filter_block "$action" "$leader" "$position" "$line" \
		< <([[ ! -e $file ]] || cat -- "$file") >"$new"; then
		echo "error: $file: damaged linux-personal-env block, fix it by hand" >&2
		status=1
		return 0
	fi

	# An empty ~/.vimrc is not the same as none: do not leave one behind.
	[[ $action != strip || ! -s $file || -s $new || -L $file ]] || emptied=1
	write_file "$file" "$new"
	if [[ -n $emptied ]]; then
		rm -- "$file"
		echo "removed    $file (empty)"
	fi
}

# first_existing <default> <alternative>: the alternative if it is the one in use.
first_existing() {
	if [[ ! -e $1 && -e $2 ]]; then echo "$2"; else echo "$1"; fi
}

action="set"
case ${1-} in
'') ;;
--uninstall) action="strip" ;;
-h | --help)
	usage
	exit 0
	;;
*)
	usage >&2
	exit 2
	;;
esac

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
# The path is written to four files with different quoting rules: keep it simple.
if [[ $repo =~ [^A-Za-z0-9/._+@-] ]]; then
	echo "error: unsupported character in the repository path: $repo" >&2
	exit 1
fi

# shellcheck source=lib.sh
. "$repo/lib.sh"

status=0
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT

xdg=${XDG_CONFIG_HOME:-$HOME/.config}
# Bash: last, to override the distribution defaults. Others: first, so that user settings win.
apply "$HOME/.bashrc" '#' bottom "[ ! -r $repo/bash/bashrc ] || . $repo/bash/bashrc"
apply "$HOME/.gitconfig" '#' top "[include] path = $repo/git/config"
apply "$(first_existing "$HOME/.vimrc" "$HOME/.vim/vimrc")" '"' top "source $repo/vim/vimrc"
apply "$(first_existing "$HOME/.tmux.conf" "$xdg/tmux/tmux.conf")" '#' top "source-file $repo/tmux/tmux.conf"

if [[ $action == set ]]; then
	# Versions before the rewrite were copied over these files.
	for file in "$HOME/.bashrc" /etc/bash.bashrc; do
		if grep -qs shell_ps1_advanced "$file"; then
			fix="$repo/reset.sh"
			[[ $file != /etc/* ]] || fix="sudo $fix --system"
			echo "warning: $file contains the old linux-personal-env config, whose prompt runs" >&2
			echo "         code from directory names. Restore the default with: $fix" >&2
		fi
	done
fi
exit "$status"
