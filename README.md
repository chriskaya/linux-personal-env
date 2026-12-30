# linux-personal-env

Small shell environment for Debian, Ubuntu and Fedora: bash, git, vim and tmux settings, plus a
list of base packages. It adds to the distribution defaults instead of replacing them.

## Install

Requires bash 5.1 or later (Debian 11, Ubuntu 22.04, any supported Fedora).

```bash
git clone https://github.com/chriskaya/linux-personal-env.git ~/.local/share/linux-personal-env
```

```bash
~/.local/share/linux-personal-env/install.sh
```

The installer needs no root access. It adds a marked block loading this repository to
`~/.bashrc`, `~/.gitconfig`, `~/.vimrc` and `~/.tmux.conf`, after backing up each file it changes
(`<file>.bak.<date>.<random>`). Running it again is safe. To update, run `git pull` in the clone.
To remove the blocks, run `install.sh --uninstall`.

Settings are per user: to configure root, clone and install as root. Do not make root load files
from a clone that another user can write to.

### Reset to the distribution defaults

`reset.sh` goes further than `--uninstall`: it also discards your own changes to the bash startup
files (`~/.bashrc`, and `~/.profile` or `~/.bash_profile`), restoring the versions shipped by the
distribution. In the git, vim and tmux files it only removes the block of this repository, so your
git identity is kept. Every changed file is backed up first.

```bash
~/.local/share/linux-personal-env/reset.sh
```

Older versions of this repository were installed over the files in `/etc`. To restore
`/etc/profile` and `/etc/bash.bashrc` (`/etc/bashrc` on Fedora), from the distribution's signed
packages if needed:

```bash
sudo ~/.local/share/linux-personal-env/reset.sh --system
```

### Packages

Debian and Ubuntu:

```bash
xargs sudo apt-get install -y < ~/.local/share/linux-personal-env/packages/debian.txt
```

Fedora:

```bash
xargs sudo dnf install -y < ~/.local/share/linux-personal-env/packages/fedora.txt
```

## Content

| Path | Content |
|---|---|
| `bash/bashrc.d/10-shell.sh` | History, shell options, editor, completion, 10 min timeout on serial consoles |
| `bash/bashrc.d/20-aliases.sh` | Colors, `ls` aliases, `uncmt` (config file without comments), `monip` (public IP) |
| `bash/bashrc.d/30-prompt.sh` | Prompt |
| `git/config` | Defaults and aliases. No identity: keep yours in `~/.gitconfig` |
| `vim/vimrc`, `tmux/tmux.conf` | Minimal settings |
| `openwrt/personal-env.sh` | Aliases and prompt for OpenWrt, to copy to `/etc/profile.d/` |

Your own settings take precedence: add them after the block in each file.

A command starting with a space is not saved in the history. Use it for commands with secrets.

### Prompt

```
130 1:1 user@host:~/src/project [main]$
```

* `130`: exit code of the last command, if not zero
* `1:1`: running and stopped jobs, if any
* `user`: red for root, yellow for a system account
* `@host`: green, red on a serial console
* `:`: yellow when the file system is more than 90% full, red above 95%
* path: cyan, yellow if the directory is not writable
* `[main]`: git branch, or commit when `HEAD` is detached

## Development

```bash
shellcheck *.sh bash/bashrc bash/bashrc.d/*.sh openwrt/*.sh tests/*.bats
```

```bash
shfmt -d *.sh bash openwrt
```

```bash
bats tests
```

The test of `reset.sh --system` rewrites files in `/etc`. It is skipped unless `LPE_TEST_SYSTEM=1`
is set: only do that in a throwaway container.

CI runs the tests on Debian 12 and 13, Ubuntu 24.04 and 26.04, and the latest Fedora.

## License

[GNU General Public License, version 2](LICENSE).
