#!/usr/bin/env bash
# Installs the dotfiles into a scratch prefix, checks that the links are right,
# that every installed config loads cleanly and that every linked command runs,
# then uninstalls and checks that backups are restored.
#
# Must run under bash 3.2 (the macOS default), so no bash 4+ features.
#
# Environment:
#   DOTFILES_TEST_REQUIRE  Space-separated programs that must be installed.
#                          A missing one fails the run instead of having its
#                          checks skipped, so CI coverage cannot shrink
#                          silently when a runner image changes.
#   DOTFILES_TEST_BOOTSTRAP  Set to 1 to test `play --bootstrap`, which
#                          downloads uv from GitHub, and then a dry run of a
#                          playbook, which downloads ansible-core from PyPI.

# The eval'd checks are single-quoted on purpose: they expand when run.
# shellcheck disable=SC2016

set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd)"
PREFIX=""
FAILURES=0
# Seconds a single check may run before it is killed (a hung command, such as
# an option parser that loops forever, must fail rather than stall CI).
CHECK_TIMEOUT=30

pass () { printf 'test: ok   %s\n' "$*"; }
fail () { printf 'test: FAIL %s\n' "$*"; FAILURES=$((FAILURES + 1)); }
skip () { printf 'test: skip %s\n' "$*"; }

# check DESCRIPTION COMMAND...: records whether COMMAND succeeds.
check () {
  local _desc="$1"
  shift
  if "$@"; then pass "${_desc}"; else fail "${_desc}"; fi
}

has () { command -v "$1" >/dev/null 2>&1; }

# installed PROGRAM: true if PROGRAM exists, otherwise reports a skip.
installed () {
  has "$1" && return 0
  skip "$1 is not installed"
  return 1
}

# Runs a command with a fresh, minimal environment whose HOME is the prefix,
# so the checks see only the installed dotfiles, never the caller's own. tmux
# gets a private server in the prefix, so the caller's sessions are untouched.
in_home () {
  env -i \
    HOME="${PREFIX}" \
    PATH="${PATH}" \
    USER="${USER:-$(id -un)}" \
    LOGNAME="${USER:-$(id -un)}" \
    SHELL="$(command -v bash)" \
    TERM="dumb" \
    TMPDIR="${PREFIX}/.tmp" \
    TMUX_TMPDIR="${PREFIX}/.tmp" \
    "$@"
}

# Runs a command, killing it after CHECK_TIMEOUT seconds. (`timeout` is not
# part of macOS, so this is done by hand.)
limited () {
  local _pid _watch _status
  "$@" &
  _pid=$!
  ( sleep "${CHECK_TIMEOUT}"; kill "${_pid}" ) >/dev/null 2>&1 &
  _watch=$!
  wait "${_pid}"
  _status=$?
  kill "${_watch}" >/dev/null 2>&1
  wait "${_watch}" 2>/dev/null
  return "${_status}"
}

# silent COMMAND...: succeeds if COMMAND exits 0 and prints nothing at all.
# Config files must load without a word: output from a shell rc file breaks
# scp and rsync, and tmux and vim report config errors only as output.
silent () {
  local _out _status
  _out="$(limited "$@" 2>&1 </dev/null)"
  _status=$?
  [ "${_status}" -eq 0 ] && [ -z "${_out}" ] && return 0
  printf '  exit status %d from: %s\n' "${_status}" "$*"
  [ -n "${_out}" ] && printf '%s\n' "${_out}" | sed 's/^/  | /'
  return 1
}

# succeeds COMMAND...: succeeds if COMMAND exits 0, showing its output if not.
# For commands that report progress on stderr (uv does).
succeeds () {
  local _out _status
  _out="$(limited "$@" 2>&1 </dev/null)"
  _status=$?
  [ "${_status}" -eq 0 ] && return 0
  printf '  exit status %d from: %s\n' "${_status}" "$*"
  [ -n "${_out}" ] && printf '%s\n' "${_out}" | tail -n 20 | sed 's/^/  | /'
  return 1
}

# runs COMMAND...: succeeds if COMMAND exits 0 without writing to stderr.
runs () {
  local _err _status
  _err="$(limited "$@" 2>&1 >/dev/null </dev/null)"
  _status=$?
  [ "${_status}" -eq 0 ] && [ -z "${_err}" ] && return 0
  printf '  exit status %d from: %s\n' "${_status}" "$*"
  [ -n "${_err}" ] && printf '%s\n' "${_err}" | sed 's/^/  | /'
  return 1
}

setup () {
  # Under /tmp, not $TMPDIR: macOS's $TMPDIR is long, and the tmux and
  # ssh-agent sockets created in the prefix must fit the 104-byte limit.
  PREFIX="$(mktemp -d /tmp/test_dotfiles.XXXXXX)"
  # Resolve symlinks (macOS: /var -> /private/var) so -ef and paths compare.
  PREFIX="$(cd "${PREFIX}" && pwd -P)"
  mkdir -p "${PREFIX}/.tmp"
  echo "test: Using prefix ${PREFIX}"
  echo "test: Creating files that must be backed up"
  echo "existing .bashrc"    > "${PREFIX}/.bashrc"
  echo "existing .zshrc"     > "${PREFIX}/.zshrc"
  echo "existing .vimrc"     > "${PREFIX}/.vimrc"
  echo "existing .gitconfig" > "${PREFIX}/.gitconfig"
  ln -s "/dev/null" "${PREFIX}/.inputrc"
  mkdir -p "${PREFIX}/.claude/skills/synced"
  echo "existing CLAUDE.md"  > "${PREFIX}/.claude/CLAUDE.md"
}

teardown () {
  if [ -n "${PREFIX}" ] && [ -d "${PREFIX}" ]; then
    # The bashrc starts an ssh-agent on a socket inside the prefix; stop it.
    pkill -f "${PREFIX}/" >/dev/null 2>&1 || true
    echo "test: Removing ${PREFIX}"
    rm -rf "${PREFIX}"
  fi
}

test_required () {
  local _program
  for _program in ${DOTFILES_TEST_REQUIRE:-}; do
    check "required program ${_program} is installed" has "${_program}"
  done
}

test_install () {
  echo "test: Executing ${ROOT}/setup.sh ${PREFIX}"
  check "setup.sh install exits 0" "${ROOT}/setup.sh" "${PREFIX}"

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

# Every installed config must load without errors or output.
test_configs () {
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
}

# Every linked command must start and print its help on this system. They run
# from PATH via their "#!/usr/bin/env bash" line, as a user would run them.
test_commands () {
  local _command
  for _command in play new-session devcontainer \
      gpg-encrypt gpg-decrypt gpg-sign; do
    check "${_command} -h runs" \
      runs in_home "${PREFIX}/.local/bin/${_command}" -h
  done

  if installed jq; then
    check "devcontainer ls lists every config" devcontainer_lists
  fi
  if installed tmux && installed vim; then
    check "new-session builds a workspace" new_session_builds_workspace
  fi
}

# devcontainer ls finds configs in .devcontainer/*/, paths with spaces too.
devcontainer_lists () {
  local _project="${PREFIX}/project" _out _expected
  mkdir -p "${_project}/.devcontainer/one two" "${_project}/.devcontainer/three"
  echo '{"name": "alpha", "image": "a"}' \
    > "${_project}/.devcontainer/one two/devcontainer.json"
  echo '{"image": "b"}' > "${_project}/.devcontainer/three/devcontainer.json"

  _out="$(cd "${_project}" &&
    limited in_home "${PREFIX}/.local/bin/devcontainer" ls 2>&1)"
  _expected="alpha
three"
  [ "${_out}" = "${_expected}" ] && return 0
  printf '  expected:\n%s\n  got:\n%s\n' "${_expected}" "${_out}" | sed 's/^/  | /'
  return 1
}

# new-session, run from inside a tmux session, adds a window with editor,
# agent and shell panes, and the editor keeps running.
new_session_builds_workspace () {
  local _socket _panes _status=0
  mkdir -p "${PREFIX}/project"
  in_home tmux new-session -d -s base -x 120 -y 40 || return 1
  _socket="$(in_home tmux display-message -p '#{socket_path}')"

  runs in_home env TMUX="${_socket},0,0" \
    "${PREFIX}/.local/bin/new-session" --ade "${PREFIX}/project" || _status=1
  # Give the editor time to start, or to fail (remain-on-exit keeps the pane).
  sleep 2
  _panes="$(in_home tmux list-panes -t 'base:{end}' \
    -F '#{pane_title}:#{?pane_dead,dead,live}' | sort | tr '\n' ' ')"
  in_home tmux kill-server >/dev/null 2>&1

  [ "${_status}" -eq 0 ] || return 1
  [ "${_panes}" = "agent:live editor:live shell:live " ] && return 0
  printf '  | expected panes: agent:live editor:live shell:live\n'
  printf '  | got panes:      %s\n' "${_panes}"
  return 1
}

# play --bootstrap installs the pinned uv on a supported platform, and play
# can then run a playbook with it. Elsewhere it must refuse cleanly.
test_bootstrap () {
  if [ "${DOTFILES_TEST_BOOTSTRAP:-0}" != 1 ]; then
    skip "play --bootstrap (set DOTFILES_TEST_BOOTSTRAP=1; needs network)"
    return
  fi
  case "$(uname -s)/$(uname -m)" in
    Linux/x86_64|Darwin/x86_64) ;;
    *)
      check "play --bootstrap refuses $(uname -s) $(uname -m)" bootstrap_refuses
      return
      ;;
  esac

  # Downloads take longer than an ordinary check.
  local CHECK_TIMEOUT=300
  local _version _dir="${PREFIX}/.local/bootstrap"
  _version="$(sed -n 's/^BOOTSTRAP_UV_VERSION="\(.*\)"$/\1/p' "${ROOT}/tools/play.sh")"

  check "required program curl is installed" has curl
  check "play --bootstrap installs uv" \
    runs in_home "${PREFIX}/.local/bin/play" --bootstrap
  check "bootstrapped uv and uvx are ${_version}" eval '
    [ "$("${_dir}/uv" --version | cut -d" " -f2)" = "${_version}" ] &&
    [ "$("${_dir}/uvx" --version | cut -d" " -f2)" = "${_version}" ]'
  check "bootstrap directory is private" eval '
    [ "$(ls -ld "${_dir}" | cut -c1-10)" = "drwx------" ]'
  check "play --bootstrap again keeps the existing uv" eval '
    limited in_home "${PREFIX}/.local/bin/play" --bootstrap 2>&1 |
      grep -q "already bootstrapped"'
  # Proves play finds the bootstrapped uvx and ansible-playbook runs with it.
  # nopuppet needs no downloads of its own, and --check changes nothing.
  check "play -c runs a playbook with the bootstrapped uvx" \
    succeeds in_home "${PREFIX}/.local/bin/play" -c playbook-nopuppet.yml
}

# play --bootstrap on an unsupported platform exits non-zero with an error
# naming the platform, and installs nothing.
bootstrap_refuses () {
  local _out
  if _out="$(limited in_home "${PREFIX}/.local/bin/play" --bootstrap 2>&1)"; then
    printf '  | exited 0 on an unsupported platform\n'
    return 1
  fi
  printf '%s\n' "${_out}" | grep -q "supports Linux and Darwin x86_64 only" &&
    [ ! -e "${PREFIX}/.local/bootstrap" ] && return 0
  printf '%s\n' "${_out}" | sed 's/^/  | /'
  return 1
}

test_uninstall () {
  echo "test: Executing ${ROOT}/setup.sh -u ${PREFIX}"
  check "setup.sh uninstall exits 0" "${ROOT}/setup.sh" -u "${PREFIX}"

  local _link _left=""
  for _link in .bash_profile .bashrc .inputrc .gitconfig .tmux.conf .vimrc \
      .vim .zshrc .muttrc .gnupg/gpg.conf .agents .pi/agent/agents \
      .pi/agent/AGENTS.md .claude/CLAUDE.md .claude/skills \
      .local/bin/play .local/bin/new-session .local/bin/devcontainer \
      .local/bin/gpg-encrypt .local/bin/gpg-decrypt .local/bin/gpg-sign; do
    [ -L "${PREFIX}/${_link}" ] && _left="${_left} ${_link}"
  done
  check "uninstall removes every link${_left:+ (left:${_left})}" \
    [ -z "${_left}" ]

  check "uninstall restores backups" eval '
    [ -s "${PREFIX}/.bashrc" ] &&
    [ -s "${PREFIX}/.zshrc" ] &&
    [ -s "${PREFIX}/.vimrc" ] &&
    [ -s "${PREFIX}/.gitconfig" ] &&
    [ -s "${PREFIX}/.claude/CLAUDE.md" ] &&
    [ -d "${PREFIX}/.claude/skills/synced" ]'
}

trap teardown EXIT
setup
test_required
test_install
test_configs
test_commands
test_bootstrap
test_uninstall

if [ "${FAILURES}" -ne 0 ]; then
  echo "test: ${FAILURES} check(s) failed"
  exit 1
fi
echo "test: all checks passed"
