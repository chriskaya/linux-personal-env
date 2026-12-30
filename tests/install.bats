#!/usr/bin/env bats

setup() {
	repo=$(cd "$BATS_TEST_DIRNAME/.." && pwd -P)
	export HOME="$BATS_TEST_TMPDIR/home"
	unset XDG_CONFIG_HOME GIT_CONFIG_GLOBAL
	mkdir -p "$HOME"
}

backups() { find "$HOME" -name '*.bak.*' | wc -l; }

@test "is idempotent" {
	echo 'alias mine=true' >"$HOME/.bashrc"
	"$repo/install.sh"
	cp -r "$HOME" "$BATS_TEST_TMPDIR/first"
	run "$repo/install.sh"
	[ "$status" -eq 0 ]
	[[ $output != *updated* ]]
	diff -r "$BATS_TEST_TMPDIR/first" "$HOME"
	[ "$(backups)" -eq 1 ]
}

@test "uninstall restores the original content" {
	printf '%s\n' '# my\path' 'alias mine=true' >"$HOME/.bashrc"
	printf '[user]\n\tname = me\n' >"$HOME/.gitconfig"
	cp "$HOME/.bashrc" "$HOME/.gitconfig" "$BATS_TEST_TMPDIR"
	"$repo/install.sh"
	"$repo/install.sh" --uninstall
	cmp "$HOME/.bashrc" "$BATS_TEST_TMPDIR/.bashrc"
	cmp "$HOME/.gitconfig" "$BATS_TEST_TMPDIR/.gitconfig"
}

@test "uninstall removes the files it created, not those already empty" {
	"$repo/install.sh"
	"$repo/install.sh" --uninstall
	[ ! -e "$HOME/.vimrc" ]
	touch "$HOME/.vimrc"
	"$repo/install.sh" --uninstall
	[ -e "$HOME/.vimrc" ]
}

@test "updates the block in place, keeping mode and symlink" {
	printf '%s\n' before '# >>> linux-personal-env >>>' old '# <<< linux-personal-env <<<' after \
		>"$HOME/real"
	chmod 600 "$HOME/real"
	ln -s real "$HOME/.bashrc"
	"$repo/install.sh"
	[ -L "$HOME/.bashrc" ]
	[ "$(stat -c %a "$HOME/real")" = 600 ]
	[ "$(head -n 1 "$HOME/real")" = before ]
	[ "$(tail -n 1 "$HOME/real")" = after ]
	run grep -x old "$HOME/real"
	[ "$status" -eq 1 ]
}

@test "refuses to touch a damaged block" {
	printf '%s\n' '# >>> linux-personal-env >>>' 'alias mine=true' >"$HOME/.bashrc"
	cp "$HOME/.bashrc" "$BATS_TEST_TMPDIR"
	run "$repo/install.sh"
	[ "$status" -eq 1 ]
	cmp "$HOME/.bashrc" "$BATS_TEST_TMPDIR/.bashrc"
}

@test "user git settings take precedence" {
	printf '[init]\n\tdefaultBranch = trunk\n' >"$HOME/.gitconfig"
	"$repo/install.sh"
	cd "$HOME"
	[ "$(git config init.defaultBranch)" = trunk ]
	[ "$(git config pull.ff)" = only ]
	git init -q repo && cd repo
	git -c user.name=t -c user.email=t@example.org commit -q --allow-empty -m test
	git st && git l && git br
}

@test "uses the alternative config locations" {
	mkdir -p "$HOME/.vim" "$HOME/.config/tmux"
	touch "$HOME/.vim/vimrc" "$HOME/.config/tmux/tmux.conf"
	"$repo/install.sh"
	[ ! -e "$HOME/.vimrc" ] && [ ! -e "$HOME/.tmux.conf" ]
	grep -q linux-personal-env "$HOME/.vim/vimrc" "$HOME/.config/tmux/tmux.conf"
}

@test "warns about the old config" {
	echo 'shell_ps1_advanced () { :; }' >"$HOME/.bashrc"
	run "$repo/install.sh"
	[[ $output == *"old linux-personal-env config"* ]]
}

@test "vim loads the installed config" {
	command -v vim >/dev/null || skip "vim is not installed"
	"$repo/install.sh"
	run timeout 20 vim -u "$HOME/.vimrc" -es -c 'verbose set mouse?' -c 'redir! > /dev/stdout' \
		-c 'echo g:colors_name' -c 'qa!'
	[[ $output == *desert* ]]
	[[ $output != *E[0-9]* ]]
}

@test "tmux loads the installed config" {
	command -v tmux >/dev/null || skip "tmux is not installed"
	"$repo/install.sh"
	export TMUX_TMPDIR="$BATS_TEST_TMPDIR"
	run tmux -L test -f "$HOME/.tmux.conf" start-server \; show -g history-limit \; kill-server
	[ "$status" -eq 0 ]
	[[ $output == *"history-limit 50000"* ]]
}
