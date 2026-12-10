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
  export "${PATHVARIABLE}=${NEWPATH}"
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

# Ordered, highest precedence first: tools side-loaded by playbook/ (run via
# tools/play.sh), then rustup/cargo, then whatever PATH already holds.
PATH="${HOME}/.local/bin:${HOME}/.cargo/bin:${PATH}"
# Drop empty and duplicate entries, keeping the first occurrence. This keeps
# the order stable when PATH is inherited (nested shells, tmux).
PATH="$(printf '%s' "${PATH}" | awk -v RS=: -v ORS=: 'length && !seen[$0]++')"
PATH="${PATH%:}"
export PATH
# }}}

# SSH {{{
if command -v ssh-agent >/dev/null 2>&1; then
  # Set a universal socket path for all terminal sessions
  export SSH_AUTH_SOCK="$HOME/.ssh/ssh-agent.socket"

  # If the agent isn't running, start it using our fixed socket path
  if ! pgrep -u "$(id -u)" -x ssh-agent > /dev/null; then
    # A fresh account has no ~/.ssh, and the agent cannot create its socket.
    mkdir -p "$HOME/.ssh" && chmod 700 "$HOME/.ssh"
    rm -f "$SSH_AUTH_SOCK"  # Clean up any stale leftover socket files
    eval "$(ssh-agent -s -a "$SSH_AUTH_SOCK")" > /dev/null

    # (Filters out public keys, configs, and known_hosts)
    find "$HOME/.ssh" -maxdepth 1 -type f ! -name "*.pub" ! -name "config" ! -name "known_hosts" ! -name "authorized_keys" -exec ssh-add {} + 2>/dev/null
  fi
fi
# }}}

# Node {{{
# node/npm/npx are installed by playbook-getnodejs.yml into ~/.local/bin.
export NODE_OPTIONS="--use-system-ca"
# }}}

# texlive {{{
if [[ -d "$HOME/.local/texlive" ]]; then
  export TEXLIVE_ROOT="$HOME/.local/texlive/2023/bin/x86_64-linux/"
  export PATH="$TEXLIVE_ROOT:$PATH"
fi
# }}}

# GPG Tools {{{
# Necessary for TTY-based PIN entry
GPG_TTY="$(tty)"
export GPG_TTY
# }}}
