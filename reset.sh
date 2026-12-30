#!/usr/bin/env bash
# Restore the shell startup files shipped by the distribution.
# Every changed file is backed up first.
set -euo pipefail

usage() {
	cat <<EOF
Usage: ${0##*/} [--system]

Without option, for the current user:
  - restore ~/.bashrc, and ~/.profile or ~/.bash_profile
  - remove the linux-personal-env block from the git, vim and tmux files

With --system (as root), only in /etc:
  - restore /etc/profile, and /etc/bash.bashrc or /etc/bashrc
  - disable the /etc/profile.d scripts of old linux-personal-env versions
EOF
}

die() {
	echo "error: $*" >&2
	exit 1
}

# fetch_package <package>: download and verify a package, and set $archive.
fetch_package() {
	mkdir "$tmp/package"
	if [[ $family == debian ]]; then
		# apt checks the package against the signed index.
		(cd "$tmp/package" && apt-get download -q "$1") ||
			die "cannot download $1, try: apt-get update"
	else
		dnf download -q --destdir "$tmp/package" "$1" || die "cannot download $1"
		# "dnf download" does not check signatures, and rpmkeys accepts unsigned packages.
		LC_ALL=C rpmkeys --checksig "$tmp/package"/*.rpm | grep -q 'signatures OK$' ||
			die "$1: missing or invalid signature"
	fi
	archive=$(echo "$tmp/package"/*)
}

# restore <file> <pristine copy>
restore() {
	[[ -s $2 ]] || die "$1: no default version found"
	[[ -e $1 ]] || install -m 644 /dev/null "$1"
	write_file "$1" "$2"
}

reset_user() {
	local defaults=/etc/skel prefix='' name
	# The defaults of root are not those of the other users.
	if [[ $HOME == /root ]]; then
		if [[ -d /usr/share/rootfiles ]]; then
			defaults=/usr/share/rootfiles
		elif [[ -e /usr/share/base-files/dot.bashrc ]]; then
			defaults=/usr/share/base-files prefix=dot
		fi
	fi
	[[ -s $defaults/$prefix.bashrc ]] || die "no default .bashrc in $defaults"
	for name in .bashrc .profile .bash_profile; do
		[[ ! -e $defaults/$prefix$name ]] || restore "$HOME/$name" "$defaults/$prefix$name"
	done
	"$repo/install.sh" --uninstall
}

reset_system() {
	local bashrc file
	((EUID == 0)) || die "--system must be run as root"

	# Get both files before changing anything.
	if [[ $family == debian ]]; then
		bashrc=/etc/bash.bashrc
		fetch_package bash
		dpkg-deb --fsys-tarfile "$archive" | tar -xO ".$bashrc" >"$tmp/bashrc"
		cp /usr/share/base-files/profile "$tmp/profile"
	else
		bashrc=/etc/bashrc
		fetch_package setup
		rpm2archive - <"$archive" >"$tmp/setup.tgz"
		tar -xzOf "$tmp/setup.tgz" ".$bashrc" >"$tmp/bashrc"
		tar -xzOf "$tmp/setup.tgz" ./etc/profile >"$tmp/profile"
	fi
	[[ -s $tmp/bashrc && -s $tmp/profile ]] || die "no default version found"

	restore "$bashrc" "$tmp/bashrc"
	restore /etc/profile "$tmp/profile"

	for file in /etc/profile.d/bash_user_info.sh /etc/profile.d/bash_serial_login.sh; do
		if grep -Eqs '^shell_(user_info|serial_login) \(\)' "$file"; then
			# Only *.sh files are loaded.
			mv -- "$file" "$file.disabled"
			echo "disabled   $file.disabled"
		fi
	done
}

mode=user
case ${1-} in
'') ;;
--system) mode=system ;;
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
# shellcheck source=lib.sh
. "$repo/lib.sh"

# shellcheck source=/dev/null
case " $(. /etc/os-release && echo "$ID ${ID_LIKE-}") " in
*' debian '*) family=debian ;;
*' fedora '*) family=fedora ;;
*) die "unsupported distribution" ;;
esac

tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT

"reset_$mode"
echo "Done. Open a new session to use the default configuration."
