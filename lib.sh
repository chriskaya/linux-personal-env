# shellcheck shell=bash
# Shared by install.sh and reset.sh.

# write_file <file> <source>: give <file> the content of <source>, after a backup.
# Written in place to keep the mode, the owner and symlinks.
write_file() {
	local file=$1 source=$2 backup
	# No cmp: it is missing from minimal Fedora images. The "x" keeps trailing newlines.
	if [[ -e $file && $(cat -- "$file" && echo x) == "$(cat -- "$source" && echo x)" ]]; then
		echo "unchanged  $file"
		return 0
	fi
	if [[ -s $file ]]; then
		backup=$(mktemp "$file.bak.$(date +%Y%m%d%H%M%S).XXXX")
		cp -p -- "$file" "$backup"
		echo "backup     $backup"
	fi
	cat -- "$source" >"$file"
	echo "updated    $file"
}
