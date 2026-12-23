#!/bin/sh
# Tests that every command follows the same command-line conventions: help on
# stdout with status 0, usage errors on stderr with status 2, and messages that
# start with the program's name. Also tests setup.sh and gpg-* argument handling.
# Usage: tests/test-cli.sh
#
# A fake gpg prints the arguments it receives, so no key is needed.

set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
# shellcheck source=tests/lib.sh
. "${ROOT}/tests/lib.sh"

TOOLS="${ROOT}/tools"

make_command "${SCRATCH}/bin/gpg" <<'GPG'
#!/bin/sh
for arg in "$@"; do echo "[$arg]"; done
GPG
PATH="${SCRATCH}/bin:${PATH}"

# Runs a command in the scratch directory. Sets out, err and status.
run() {
  out="$(cd "$SCRATCH" && "$@" 2>"${SCRATCH}/stderr" </dev/null)"
  status=$?
  err="$(cat "${SCRATCH}/stderr")"
}

# contains TEXT PART: succeeds if PART occurs in TEXT, else shows both.
contains() {
  case "$1" in *"$2"*) return 0 ;; esac
  equal "$2" "$1"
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

test_conventions() {
  for script in "${ROOT}/setup.sh" "${TOOLS}/play.sh" \
      "${TOOLS}/bootstrap-uv.sh" "${TOOLS}/devcontainer.sh" \
      "${TOOLS}/new-session.sh" "${TOOLS}/gpg-encrypt.sh" \
      "${TOOLS}/gpg-decrypt.sh" "${TOOLS}/gpg-sign.sh"; do
    prog="${script##*/}"
    for option in -h --help; do
      run "$script" "$option"
      check "${prog} ${option}: exits 0" equal 0 "$status"
      check "${prog} ${option}: prints usage" contains "$out" "Usage:"
      check "${prog} ${option}: is quiet on stderr" equal "" "$err"
    done
    fails "${prog} --nope" 2 "" "$script" --nope
    check "${prog} --nope: names the option" contains "$err" "--nope"
    check "${prog} --nope: prints usage" contains "$err" "Usage:"
  done
}

test_usage_errors() {
  fails "devcontainer without a command" 2 "" "${TOOLS}/devcontainer.sh"
  fails "devcontainer unknown command" 2 "unknown command: nope" \
    "${TOOLS}/devcontainer.sh" nope
  fails "devcontainer ls with an argument" 2 "ls does not accept" \
    "${TOOLS}/devcontainer.sh" ls extra
  fails "devcontainer up without a name" 2 "up requires" \
    "${TOOLS}/devcontainer.sh" up
  fails "new-session --ade --ide" 2 "--ade and --ide are mutually" \
    "${TOOLS}/new-session.sh" --ade --ide
  fails "new-session with two directories" 2 "" \
    "${TOOLS}/new-session.sh" / /
  fails "new-session with a missing directory" 1 "not a directory: /nope" \
    "${TOOLS}/new-session.sh" /nope --ide
}

test_setup() {
  setup="${ROOT}/setup.sh"
  fails "setup without a prefix" 2 "expected exactly one <prefix>" "$setup"
  fails "setup with two prefixes" 2 "expected exactly one <prefix>" \
    "$setup" "$SCRATCH" "$SCRATCH"
  fails "setup with a missing prefix" 1 "not a directory: /nope" "$setup" /nope

  prefix="${SCRATCH}/prefix"
  for uninstall in -u --uninstall; do
    mkdir -p "$prefix"
    run "$setup" "$prefix"
    check "setup installs" [ -L "${prefix}/.bashrc" ]
    # After the prefix, where a dropped option would install instead.
    run "$setup" "$prefix" "$uninstall"
    check "setup <prefix> ${uninstall}: exits 0" equal 0 "$status"
    check "setup <prefix> ${uninstall}: uninstalls" [ ! -L "${prefix}/.bashrc" ]
  done
}

test_gpg() {
  for action in encrypt decrypt sign; do
    script="${TOOLS}/gpg-${action}.sh"
    fails "gpg-${action} without a file" 2 "expected exactly one FILE" "$script"
    fails "gpg-${action} with an empty name" 2 "expected exactly one FILE" \
      "$script" ""
    fails "gpg-${action} with two files" 2 "expected exactly one FILE" \
      "$script" a.1.enc b.1.enc

    run "$script" "a b.1.enc"
    check "gpg-${action}: exits 0" equal 0 "$status"
    check "gpg-${action}: passes the file after --" contains "$out" "[--]
[a b.1.enc]"
    run "$script" -- -x.1.enc
    check "gpg-${action} -- -x: passes the file after --" contains "$out" "[--]
[-x.1.enc]"
  done

  fails "gpg-decrypt with another name" 2 "not a FILE.<epoch>.enc name: a.txt" \
    "${TOOLS}/gpg-decrypt.sh" a.txt
  run "${TOOLS}/gpg-decrypt.sh" "dir/a b.txt.123.enc"
  check "gpg-decrypt: restores the name" contains "$out" "[--output]
[dir/a b.txt]"
  run "${TOOLS}/gpg-encrypt.sh" "dir/a.txt"
  check "gpg-encrypt: writes to the current directory" contains "$out" \
    "[${SCRATCH}/a.txt."
}

test_conventions
test_usage_errors
test_setup
test_gpg
finish
