#!/bin/sh
# Tests that every command follows the same command-line conventions: help on
# stdout with status 0, usage errors on stderr with status 2, and messages that
# start with the program's name. Also tests that the helpers copied into
# each command have not drifted apart.
# Usage: tests/test-cli.sh

set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
# shellcheck source=tests/lib.sh
. "${ROOT}/tests/lib.sh"

TOOLS="${ROOT}/tools"
TEMPLATE="${ROOT}/agents/skills/scripting-shell/assets/template.sh"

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

# definition FUNCTION FILE: prints the definition of FUNCTION in FILE, if any.
definition() {
  sed -n "/^$1() {/,/^}/p" "$2"
}

# Commands carry their own copies of these helpers, so that each one is
# self-contained. The skill template holds the reference copy.
test_helper_copies() {
  for helper in die usage_error need; do
    reference="$(definition "$helper" "$TEMPLATE")"
    check "template defines ${helper}" [ -n "$reference" ]
    for script in "${ROOT}/setup.sh" "$TOOLS"/*.sh; do
      copy="$(definition "$helper" "$script")"
      [ -n "$copy" ] || continue
      check "${script##*/}: ${helper} matches the template" \
        equal "$reference" "$copy"
    done
  done
}

test_conventions
test_usage_errors
test_helper_copies
finish
