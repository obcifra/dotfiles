#!/bin/sh
# Tests that every installed config loads without errors or output.
# Usage: tests/test-configs.sh

# The bash -c script is single-quoted on purpose: it expands when run.
# shellcheck disable=SC2016

set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
# shellcheck source=tests/lib.sh
. "${ROOT}/tests/lib.sh"

check "configs install" install_home

check "bash login shell loads silently" \
  silent in_home bash -l -c true
check "bash interactive rc loads silently" \
  silent in_home bash -c '. "${HOME}/.bashrc"'

if installed zsh; then
  check "zsh interactive shell loads silently" \
    silent in_home zsh -i -c true
fi

if installed tmux; then
  # tmux exits 0 even when the config has errors; it only prints them.
  check "tmux config loads silently" \
    silent in_home tmux -L "dotfiles-test-$$" -f /dev/null \
      new-session -d \; source-file "${PREFIX}/.tmux.conf" \; kill-server
fi

if installed vim; then
  # In silent Ex mode vim prints nothing; errors show only in its status.
  # -s skips the vimrc unless it is named with -u.
  check "vim config loads without errors" \
    silent in_home vim -N -u "${PREFIX}/.vimrc" -i NONE -es '+qa!'
fi

if installed git; then
  check "git config parses" \
    runs in_home git config --global --list
fi

if installed gpg; then
  check "gpg config parses" \
    runs in_home env GNUPGHOME="${PREFIX}/.gnupg" gpg --gpgconf-test
fi

finish
