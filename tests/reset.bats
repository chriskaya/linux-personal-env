#!/usr/bin/env bats

setup() {
	repo=$(cd "$BATS_TEST_DIRNAME/.." && pwd -P)
	export HOME="$BATS_TEST_TMPDIR/home"
	unset XDG_CONFIG_HOME GIT_CONFIG_GLOBAL
	mkdir -p "$HOME"
}

@test "restores the bash files and keeps a backup" {
	echo 'shell_ps1_advanced () { :; }' >"$HOME/.bashrc"
	"$repo/install.sh"
	"$repo/reset.sh"
	cmp "$HOME/.bashrc" /etc/skel/.bashrc
	grep -q shell_ps1_advanced "$HOME"/.bashrc.bak.*
}

@test "keeps the user's git settings, and leaves no empty file" {
	printf '[user]\n\tname = me\n' >"$HOME/.gitconfig"
	cp "$HOME/.gitconfig" "$BATS_TEST_TMPDIR"
	"$repo/install.sh"
	"$repo/reset.sh"
	cmp "$HOME/.gitconfig" "$BATS_TEST_TMPDIR/.gitconfig"
	[ ! -e "$HOME/.vimrc" ]
	[ ! -e "$HOME/.tmux.conf" ]
}

@test "reset is idempotent" {
	"$repo/reset.sh"
	run "$repo/reset.sh"
	[ "$status" -eq 0 ]
	[[ $output == *unchanged* && $output != *updated* ]]
}

@test "--system needs root" {
	((EUID != 0)) || skip "running as root"
	run "$repo/reset.sh" --system
	[ "$status" -eq 1 ]
}

@test "--system restores the files in /etc" {
	[ "${LPE_TEST_SYSTEM-}" = 1 ] || skip "rewrites /etc: only for throwaway containers"
	bashrc=/etc/bash.bashrc
	[ -e "$bashrc" ] || bashrc=/etc/bashrc
	cp "$bashrc" "$BATS_TEST_TMPDIR/bashrc"
	cp /etc/profile "$BATS_TEST_TMPDIR/profile"
	echo 'shell_ps1_advanced () { :; }' | tee "$bashrc" >/etc/profile
	echo 'shell_user_info () { :; }' >/etc/profile.d/bash_user_info.sh

	"$repo/reset.sh" --system

	cmp "$bashrc" "$BATS_TEST_TMPDIR/bashrc"
	cmp /etc/profile "$BATS_TEST_TMPDIR/profile"
	[ ! -e /etc/profile.d/bash_user_info.sh ]
	[ "$(stat -c %a "$bashrc")" = 644 ]
}
