#!/bin/sh
# Tests that every command follows the same command-line conventions: help on
# stdout with status 0, usage errors on stderr with status 2, and messages that
# start with the program's name. Also tests that the helpers copied into
# each command have not drifted apart. Checks specific to one command belong in
# its own test.
# Usage: tests/test-cli.sh

set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
# shellcheck source=tests/lib.sh
. "${ROOT}/tests/lib.sh"

TOOLS="${ROOT}/tools"
TEMPLATE="${ROOT}/agents/skills/scripting-shell/assets/template.sh"

test_conventions() {
  for script in "${ROOT}/setup.sh" "$TOOLS"/*.sh; do
    [ -x "$script" ] || continue # Sourced, not a command (common.sh).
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
test_helper_copies
finish
