#!/usr/bin/env zsh
# Kept in parity with bash/common.bashrc, except for the SSH agent block.

# Functions {{{
# pathremove DIR [VARIABLE]: removes DIR from a colon-separated path variable
# (default PATH).
pathremove () {
  local PATHVARIABLE=${2:-PATH}
  local -a DIRS
  DIRS=("${(@s/:/)${(P)PATHVARIABLE}}")
  DIRS=("${(@)DIRS:#$1}")
  export "${PATHVARIABLE}=${(j/:/)DIRS}"
}
# }}}

# Colors {{{
if [ -x "/usr/bin/dircolors" ]; then
  test -r "${HOME}/.dircolors" && eval "$(dircolors -b "${HOME}/.dircolors")"
  alias ls='ls --color=auto'
  alias grep='grep --color=auto'
else
  # BSD ls (macOS), which has no dircolors
  alias ls='ls -G'
fi
# }}}

# System Path {{{
# Machine-specific settings; may use pathremove.
if [ -f "${HOME}/.zshrc_local" ]; then
  source "${HOME}/.zshrc_local"
fi

# Ordered, highest precedence first: tools side-loaded by playbook/ (run via
# tools/play.sh), then rustup/cargo, then whatever PATH already holds.
# Empty and duplicate entries are dropped, keeping the first occurrence.
typeset -U path
path=("${HOME}/.local/bin" "${HOME}/.cargo/bin" ${path:#})
export PATH
# }}}

# Node {{{
# node/npm/npx are installed by playbook-getnodejs.yml into ~/.local/bin.
export NODE_OPTIONS="--use-system-ca"
# }}}

# GPG Tools {{{
# Necessary for TTY-based PIN entry
GPG_TTY="$(tty)"
export GPG_TTY
# }}}
