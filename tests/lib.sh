# shellcheck shell=sh
# Helpers shared by test.sh and tests/*.sh. Source it, run checks, then call finish.
# Creates a scratch directory, SCRATCH, that is removed on exit.

FAILURES=0
SCRATCH="$(mktemp -d "${TMPDIR:-/tmp}/dotfiles-test.XXXXXX")" || exit 1
SCRATCH="$(cd "$SCRATCH" && pwd -P)"
trap 'rm -rf "$SCRATCH"' EXIT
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

finish() {
  if [ "$FAILURES" -ne 0 ]; then
    echo "test: ${FAILURES} check(s) failed"
    exit 1
  fi
  echo "test: all checks passed"
}
