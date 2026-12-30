#!/usr/bin/env bats
# shellcheck disable=SC2016 # expanded by the tested shell
# The prompt is rendered by a real interactive bash, outside of the user's own config.

setup() {
	repo=$(cd "$BATS_TEST_DIRNAME/.." && pwd -P)
	export HOME="$BATS_TEST_TMPDIR/home" TERM=xterm-256color
	unset PROMPT_COMMAND TMOUT
	work="$BATS_TEST_TMPDIR/work"
	mkdir -p "$HOME" "$work"
	cd "$work" || return 1
}

# Run stdin in an interactive shell. The prompts are written to stderr, merged in $output.
shell() {
	run timeout 30 bash --noprofile --rcfile "${rcfile:-$repo/bash/bashrc}" -i 2>&1
}

# Drop colors and readline markers from $output.
plain() {
	sed -e 's/\x1b\[[0-9;?]*[a-zA-Z]//g' -e 's/[\x01\x02]//g' <<<"$output"
}

@test "loads without error" {
	shell <<<'echo "loaded:${#PROMPT_COMMAND[@]}"'
	[ "$status" -eq 0 ]
	[[ $output == *loaded:1* ]]
	[[ $output != *"command not found"* && $output != *"syntax error"* ]]
}

@test "does nothing in a non-interactive shell" {
	run bash -c '. "$1/bash/bashrc"; echo "[${HISTCONTROL-}]"' _ "$repo"
	[ "$output" = "[]" ]
}

@test "directory names are never executed" {
	mkdir "x';fi;touch PWNED;if false;then echo '" '$(touch PWNED)' '`touch PWNED`' \
		'";touch PWNED;"' '${x[$(touch PWNED)]}' "l'ete"
	shell <<<'for d in *; do dirs+=("$PWD/$d"); done
cd "${dirs[0]}"
cd "${dirs[1]}"
cd "${dirs[2]}"
cd "${dirs[3]}"
cd "${dirs[4]}"
cd "${dirs[5]}"
echo "visited:${#dirs[@]}"'
	[[ $output == *visited:6* ]]
	[ -z "$(find "$BATS_TEST_TMPDIR" -name PWNED)" ]
	[[ $output != *"syntax error"* ]]
	[[ $(plain) == *"l'ete"* ]]
}

@test "control characters in directory names are not sent to the terminal" {
	mkdir $'a\e]0;TITLE\ab'
	cd a* || return 1
	shell <<<'true'
	[[ $(plain) == *'a?]0;TITLE?b'* ]]
	[[ $output != *$'\e]0;'* ]]
}

@test "branch names are never executed" {
	git init -q -b '$(touch${IFS}PWNED)' .
	shell <<<'true'
	[[ $(plain) == *'[$(touch${IFS}PWNED)]'* ]]
	[ -z "$(find "$BATS_TEST_TMPDIR" -name PWNED)" ]
}

@test "shows the exit code and preserves it" {
	shell <<<'(exit 42)
echo "rc=$?"'
	[[ $(plain) == *"42 "*"@"* ]]
	[[ $output == *rc=42* ]]
}

@test "shows running and stopped jobs" {
	# There is no terminal here: job control must be enabled by hand.
	shell <<<'set -m
sleep 20 &
kill -STOP $!; sleep 0.2
sleep 20 &
true
kill -KILL %1 %2'
	[[ $(plain) == *"1:1 "*"@"* ]]
}

@test "shows the short commit when HEAD is detached" {
	git init -q .
	git -c user.name=t -c user.email=t@example.org -c commit.gpgsign=false \
		commit -q --allow-empty -m test
	git checkout -q --detach
	shell <<<'true'
	[[ $(plain) == *"[$(git rev-parse --short HEAD)]"* ]]
}

@test "keeps existing PROMPT_COMMAND hooks, and is added once" {
	rcfile="$BATS_TEST_TMPDIR/rc"
	printf '%s\n' "PROMPT_COMMAND='hooked=yes'" ". $repo/bash/bashrc" ". $repo/bash/bashrc" >"$rcfile"
	shell <<<'echo "hook:$hooked count:${#PROMPT_COMMAND[@]}"'
	[[ $output == *"hook:yes count:2"* ]]
}

@test "commands starting with a space stay out of the history" {
	shell <<<'echo visible
 echo topsecret'
	grep -q visible "$HOME/.bash_history"
	run grep topsecret "$HOME/.bash_history"
	[ "$status" -eq 1 ]
}

@test "uncmt keeps indented lines" {
	shell <<<'printf "# a\n\n  # b\nkey:\n  sub: 1\n" | uncmt | tr "\n" "|"'
	[[ $output == *"key:|  sub: 1|"* ]]
	[[ $output != *"# b|"* ]]
}
