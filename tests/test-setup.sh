#!/bin/sh
# Tests setup.sh: the arguments it accepts, the links it installs, that every
# linked command starts, and that uninstalling restores backups.
# test-configs.sh checks that the installed configs load.
# Usage: tests/test-setup.sh

# The eval'd checks are single-quoted on purpose: they expand when run.
# shellcheck disable=SC2016

set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
# shellcheck source=tests/lib.sh
. "${ROOT}/tests/lib.sh"

SETUP="${ROOT}/setup.sh"

test_arguments() {
  fails "setup without a prefix" 2 "expected exactly one <prefix>" "$SETUP"
  fails "setup with two prefixes" 2 "expected exactly one <prefix>" \
    "$SETUP" "$SCRATCH" "$SCRATCH"
  fails "setup with a missing prefix" 1 "not a directory: /nope" "$SETUP" /nope

  prefix="${SCRATCH}/arguments"
  for uninstall in -u --uninstall; do
    mkdir -p "$prefix"
    run "$SETUP" "$prefix"
    check "setup installs" [ -L "${prefix}/.bashrc" ]
    # After the prefix, where a dropped option would install instead.
    run "$SETUP" "$prefix" "$uninstall"
    check "setup <prefix> ${uninstall}: exits 0" equal 0 "$status"
    check "setup <prefix> ${uninstall}: uninstalls" [ ! -L "${prefix}/.bashrc" ]
  done
}

# Creates files that setup.sh must back up.
create_existing() {
  mkdir -p "$PREFIX"
  echo "test: Using prefix ${PREFIX}"
  echo "test: Creating files that must be backed up"
  echo "existing .bashrc"    >"${PREFIX}/.bashrc"
  echo "existing .zshrc"     >"${PREFIX}/.zshrc"
  echo "existing .vimrc"     >"${PREFIX}/.vimrc"
  echo "existing .gitconfig" >"${PREFIX}/.gitconfig"
  ln -s "/dev/null" "${PREFIX}/.inputrc"
  mkdir -p "${PREFIX}/.claude/skills/synced"
  echo "existing CLAUDE.md"  >"${PREFIX}/.claude/CLAUDE.md"
}

test_install() {
  echo "test: Executing ${ROOT}/setup.sh ${PREFIX}"
  check "setup.sh install exits 0" "$SETUP" "$PREFIX"

  check "bash links" eval '
    [ "${ROOT}/bash/common.bash_profile" -ef "${PREFIX}/.bash_profile" ] &&
    [ "${ROOT}/bash/common.bashrc" -ef "${PREFIX}/.bashrc" ] &&
    [ "${ROOT}/other/common.inputrc" -ef "${PREFIX}/.inputrc" ] &&
    [ -s "${PREFIX}/.bashrc.old" ]'

  check "command links" eval '
    [ "${ROOT}/tools/play.sh" -ef "${PREFIX}/.local/bin/play" ] &&
    [ "${ROOT}/tools/new-session.sh" -ef "${PREFIX}/.local/bin/new-session" ] &&
    [ "${ROOT}/tools/devcontainer.sh" -ef "${PREFIX}/.local/bin/devcontainer" ] &&
    [ "${ROOT}/tools/gpg-encrypt.sh" -ef "${PREFIX}/.local/bin/gpg-encrypt" ] &&
    [ "${ROOT}/tools/gpg-decrypt.sh" -ef "${PREFIX}/.local/bin/gpg-decrypt" ] &&
    [ "${ROOT}/tools/gpg-sign.sh" -ef "${PREFIX}/.local/bin/gpg-sign" ]'

  check "agents links" eval '
    [ "${ROOT}/agents" -ef "${PREFIX}/.agents" ] &&
    [ "${ROOT}/agents/agents" -ef "${PREFIX}/.pi/agent/agents" ] &&
    [ "${ROOT}/agents/AGENTS.md" -ef "${PREFIX}/.pi/agent/AGENTS.md" ] &&
    [ "${ROOT}/agents/AGENTS.md" -ef "${PREFIX}/.claude/CLAUDE.md" ] &&
    [ -s "${PREFIX}/.claude/CLAUDE.md.old" ]'

  check "claude skills link" eval '
    [ "${ROOT}/agents/skills" -ef "${PREFIX}/.claude/skills" ] &&
    [ -d "${PREFIX}/.claude/skills.old/synced" ]'

  if installed git; then
    check "git links" eval '
      [ "${ROOT}/git/common.gitconfig" -ef "${PREFIX}/.gitconfig" ] &&
      [ -s "${PREFIX}/.gitconfig.old" ]'
  fi

  if installed tmux; then
    check "tmux links" \
      [ "${ROOT}/tmux/common.tmux.conf" -ef "${PREFIX}/.tmux.conf" ]
  fi

  if installed vim; then
    check "vim links" eval '
      [ "${ROOT}/vim/common.vimrc" -ef "${PREFIX}/.vimrc" ] &&
      [ "${ROOT}/vim/common.vim" -ef "${PREFIX}/.vim" ] &&
      [ -f "${PREFIX}/.vim/autoload/plug.vim" ] &&
      [ -s "${PREFIX}/.vimrc.old" ]'
  fi

  if installed nvim; then
    check "neovim init.vim" [ -f "${PREFIX}/.config/nvim/init.vim" ]
  fi

  if installed zsh; then
    check "zsh links" eval '
      [ "${ROOT}/zsh/common.zshrc" -ef "${PREFIX}/.zshrc" ] &&
      [ -s "${PREFIX}/.zshrc.old" ]'
  fi

  if installed gpg; then
    check "gpg links" eval '
      [ "${ROOT}/gpg/gpg.conf" -ef "${PREFIX}/.gnupg/gpg.conf" ]'
  fi
}

# Every linked command must start and print its help on this system. They run
# via their "#!" line, as a user would run them.
test_commands() {
  for command in play new-session devcontainer \
      gpg-encrypt gpg-decrypt gpg-sign; do
    check "${command} -h runs" \
      runs in_home "${PREFIX}/.local/bin/${command}" -h
  done
}

test_uninstall() {
  echo "test: Executing ${ROOT}/setup.sh -u ${PREFIX}"
  check "setup.sh uninstall exits 0" "$SETUP" -u "$PREFIX"

  left=""
  for link in .bash_profile .bashrc .inputrc .gitconfig .tmux.conf .vimrc \
      .vim .zshrc .muttrc .gnupg/gpg.conf .agents .pi/agent/agents \
      .pi/agent/AGENTS.md .claude/CLAUDE.md .claude/skills \
      .local/bin/play .local/bin/new-session .local/bin/devcontainer \
      .local/bin/gpg-encrypt .local/bin/gpg-decrypt .local/bin/gpg-sign; do
    [ -L "${PREFIX}/${link}" ] && left="${left} ${link}"
  done
  check "uninstall removes every link${left:+ (left:${left})}" \
    [ -z "$left" ]

  check "uninstall restores backups" eval '
    [ -s "${PREFIX}/.bashrc" ] &&
    [ -s "${PREFIX}/.zshrc" ] &&
    [ -s "${PREFIX}/.vimrc" ] &&
    [ -s "${PREFIX}/.gitconfig" ] &&
    [ -s "${PREFIX}/.claude/CLAUDE.md" ] &&
    [ -d "${PREFIX}/.claude/skills/synced" ]'
}

test_arguments
create_existing
test_install
test_commands
test_uninstall
finish
