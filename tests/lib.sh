# shellcheck shell=sh
# Helpers shared by tests/test-*.sh. Set ROOT, source it, run checks, then call
# finish. Creates a scratch directory, SCRATCH, that is removed on exit. Every
# test has its own, so tests can run alone, in any order or at the same time.
#
# Functions with a ( ) body run in a subshell, so their variables stay local.
# Those that call check cannot, since it counts failures in FAILURES.

FAILURES=0
# Seconds a single check may run before it is killed (a hung command, such as
# an option parser that loops forever, must fail rather than stall CI).
CHECK_TIMEOUT=30
# Under /tmp, not the caller's $TMPDIR: macOS's is long, and the tmux and
# ssh-agent sockets created in PREFIX must fit the 104-byte limit.
SCRATCH="$(mktemp -d /tmp/dotfiles-test.XXXXXX)" || exit 1
SCRATCH="$(cd "$SCRATCH" && pwd -P)"
# The home directory used by in_home and install_home.
PREFIX="${SCRATCH}/home"

cleanup() {
  # The bashrc starts an ssh-agent on a socket inside the prefix; stop it.
  pkill -f "${SCRATCH}/" >/dev/null 2>&1
  rm -rf "$SCRATCH"
}
trap cleanup EXIT
# dash skips the EXIT trap when a signal kills it, so exit explicitly.
trap 'exit 130' INT
trap 'exit 143' TERM

# check DESCRIPTION COMMAND...: records whether COMMAND succeeds.
check() {
  desc="$1"
  shift
  if "$@"; then
    printf 'test: ok   %s\n' "$desc"
  else
    printf 'test: FAIL %s\n' "$desc"
    FAILURES=$((FAILURES + 1))
  fi
}

# equal EXPECTED ACTUAL: succeeds if both are the same, else shows them.
equal() {
  [ "$1" = "$2" ] && return 0
  printf 'expected:\n%s\ngot:\n%s\n' "$1" "$2" | sed 's/^/  | /'
  return 1
}

# contains TEXT PART: succeeds if PART occurs in TEXT, else shows both.
contains() {
  case "$1" in *"$2"*) return 0 ;; esac
  equal "$2" "$1"
}

# skip REASON: reports checks that do not run.
skip() { printf 'test: skip %s\n' "$*"; }

# Creates executable $1 from standard input.
make_command() {
  mkdir -p "$(dirname "$1")"
  cat >"$1"
  chmod +x "$1"
}

# Runs a command in the scratch directory. Sets out, err and status.
run() {
  out="$(cd "$SCRATCH" && "$@" 2>"${SCRATCH}/stderr" </dev/null)"
  status=$?
  err="$(cat "${SCRATCH}/stderr")"
}

# fails DESCRIPTION STATUS MESSAGE COMMAND...: checks that COMMAND exits with
# STATUS, prints "program: MESSAGE" on stderr and nothing on stdout.
fails() {
  name="$1" expected="$2" message="$3"
  shift 3
  run "$@"
  check "${name}: exits ${expected}" equal "$expected" "$status"
  check "${name}: explains" contains "$err" "${1##*/}: ${message}"
  check "${name}: prints nothing on stdout" equal "" "$out"
}

has() { command -v "$1" >/dev/null 2>&1; }

# installed PROGRAM: true if PROGRAM exists, otherwise reports a skip.
installed() {
  has "$1" && return 0
  skip "$1 is not installed"
  return 1
}

# Runs a command with a fresh, minimal environment whose HOME is the prefix,
# so the checks see only the installed dotfiles, never the caller's own. tmux
# gets a private server in the prefix, so the caller's sessions are untouched.
in_home() {
  mkdir -p "${PREFIX}/.tmp"
  env -i \
    HOME="$PREFIX" \
    PATH="$PATH" \
    USER="${USER:-$(id -un)}" \
    LOGNAME="${USER:-$(id -un)}" \
    SHELL="$(command -v bash)" \
    TERM="dumb" \
    TMPDIR="${PREFIX}/.tmp" \
    TMUX_TMPDIR="${PREFIX}/.tmp" \
    "$@"
}

# Runs a command, killing it after CHECK_TIMEOUT seconds. (`timeout` is not
# part of macOS, so this is done by hand.) If COMMAND is a function, dash keeps
# a shell waiting around the program it runs, so that shell's child is killed too.
limited() (
  "$@" &
  pid=$!
  ( sleep "$CHECK_TIMEOUT"; pkill -P "$pid"; kill "$pid" ) \
    >/dev/null 2>&1 &
  watch=$!
  wait "$pid"
  status=$?
  kill "$watch" >/dev/null 2>&1
  wait "$watch" 2>/dev/null
  return "$status"
)

# silent COMMAND...: succeeds if COMMAND exits 0 and prints nothing at all.
# Config files must load without a word: output from a shell rc file breaks
# scp and rsync, and tmux and vim report config errors only as output.
silent() (
  output="$(limited "$@" 2>&1 </dev/null)"
  status=$?
  [ "$status" -eq 0 ] && [ -z "$output" ] && return 0
  printf '  exit status %d from: %s\n' "$status" "$*"
  [ -n "$output" ] && printf '%s\n' "$output" | sed 's/^/  | /'
  return 1
)

# runs COMMAND...: succeeds if COMMAND exits 0 without writing to stderr.
runs() (
  err="$(limited "$@" 2>&1 >/dev/null </dev/null)"
  status=$?
  [ "$status" -eq 0 ] && [ -z "$err" ] && return 0
  printf '  exit status %d from: %s\n' "$status" "$*"
  [ -n "$err" ] && printf '%s\n' "$err" | sed 's/^/  | /'
  return 1
)

# Installs the dotfiles into PREFIX, for tests that need them in place.
install_home() {
  mkdir -p "$PREFIX"
  "${ROOT}/setup.sh" "$PREFIX" >/dev/null
}

finish() {
  if [ "$FAILURES" -ne 0 ]; then
    echo "test: ${FAILURES} check(s) failed"
    exit 1
  fi
  echo "test: all checks passed"
}
