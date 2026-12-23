#!/bin/sh
# Tests the arguments that setup.sh accepts. test.sh checks what it installs.
# Usage: tests/test-setup.sh

set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
# shellcheck source=tests/lib.sh
. "${ROOT}/tests/lib.sh"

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

finish
