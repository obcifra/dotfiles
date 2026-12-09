#!/usr/bin/env bash

# Functions {{{
pathremove () {
  local IFS=':'
  local NEWPATH
  local DIR
  local PATHVARIABLE=${2:-PATH}
  for DIR in ${!PATHVARIABLE} ; do
    if [ "$DIR" != "$1" ] ; then
      NEWPATH=${NEWPATH:+$NEWPATH:}$DIR
    fi
  done
  export $PATHVARIABLE="$NEWPATH"
}
# }}}

# Global /etc/bashrc {{{
if [ -f "/etc/bashrc" ]; then
  source "/etc/bashrc"
fi

# Not a puppet
pathremove "/opt/puppetlabs/puppet/bin"
pathremove "/opt/puppetlabs/bin"
# }}}

# Bash Colors {{{
if [ -x "/usr/bin/dircolors" ]; then
  test -r "${HOME}/.dircolors" && eval "$(dircolors -b "${HOME}/.dircolors")"
  alias ls='ls --color=auto'
  alias grep='grep --color=auto'
fi
# }}}

# System Path {{{
if [ -f "${HOME}/.bashrc_local" ]; then
  source "${HOME}/.bashrc_local"
fi

# Side-loaded tools (see playbook/, run via tools/play.sh) take precedence over system packages.
if [[ ":${PATH}:" != *":${HOME}/.local/bin:"* ]]; then
  PATH="${HOME}/.local/bin:${PATH}"
  export PATH
fi
# }}}

# SSH {{{
# Set a universal socket path for all terminal sessions
export SSH_AUTH_SOCK="$HOME/.ssh/ssh-agent.socket"

# If the agent isn't running, start it using our fixed socket path
if ! pgrep -u "$USER" -x ssh-agent > /dev/null; then
    rm -f "$SSH_AUTH_SOCK"  # Clean up any stale leftover socket files
    eval $(ssh-agent -s -a "$SSH_AUTH_SOCK") > /dev/null

    # (Filters out public keys, configs, and known_hosts)
    find "$HOME/.ssh" -maxdepth 1 -type f ! -name "*.pub" ! -name "config" ! -name "known_hosts" ! -name "authorized_keys" -exec ssh-add {} + 2>/dev/null
fi
# }}}

# Cargo {{{
if [[ -f "$HOME/.cargo/env" ]]; then
  source "$HOME/.cargo/env"
fi
# }}}

# Node {{{
if [[ -d "$HOME/.nvm" ]]; then
  export NVM_DIR="$HOME/.nvm"
  export NODE_OPTIONS="--use-system-ca"
  source "$NVM_DIR/nvm.sh"
  # Bash completion
  source "$NVM_DIR/bash_completion"
fi
# }}}

# texlive {{{
if [[ -d "$HOME/.local/texlive" ]]; then
  export TEXLIVE_ROOT="$HOME/.local/texlive/2023/bin/x86_64-linux/"
  export PATH="$TEXLIVE_ROOT:$PATH"
fi
# }}}

# GPG Tools {{{
# Necessary for TTY-based PIN entry
export GPG_TTY=$(tty)
# }}}
