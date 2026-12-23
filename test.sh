#!/bin/sh
# Runs the tests in tests/, each a standalone script, and lists those that fail.
# Usage: ./test.sh [NAME...]    NAME selects tests/test-NAME.sh; default: all.
#
# Environment:
#   DOTFILES_TEST_REQUIRE  Space-separated programs that must be installed.
#                          A missing one fails the run instead of having its
#                          checks skipped, so CI coverage cannot shrink
#                          silently when a runner image changes.

set -u
TESTS="$(cd "$(dirname "$0")" && pwd -P)/tests"
failed=""

for program in ${DOTFILES_TEST_REQUIRE:-}; do
  command -v "$program" >/dev/null 2>&1 && continue
  echo "test: FAIL required program ${program} is not installed"
  failed="${failed} ${program}"
done

if [ "$#" -eq 0 ]; then
  for file in "$TESTS"/test-*.sh; do
    name="${file##*/test-}"
    set -- "$@" "${name%.sh}"
  done
fi

for name in "$@"; do
  echo "test: === ${name}"
  "${TESTS}/test-${name}.sh" || failed="${failed} ${name}"
done

if [ -n "$failed" ]; then
  echo "test: FAILED:${failed}"
  exit 1
fi
echo "test: all tests passed"
