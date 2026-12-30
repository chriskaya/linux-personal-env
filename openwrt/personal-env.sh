#!/bin/sh
# OpenWrt (busybox ash): copy to /etc/profile.d/, which the stock /etc/profile loads.

alias ls='ls --color=auto'
alias l='ls -lA'
alias la='ls -lAh'
alias ll='ls -lh'
alias ltr='ls -lAhtr'

export PS1='\[\033[31m\]\u\[\033[32m\]@\h\[\033[0m\]:\[\033[36m\]\w\[\033[0m\]\$ '
