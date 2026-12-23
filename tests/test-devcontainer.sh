#!/bin/sh
# Tests tools/devcontainer.sh: usage errors and listing configs.
# Usage: tests/test-devcontainer.sh

set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
# shellcheck source=tests/lib.sh
. "${ROOT}/tests/lib.sh"

SCRIPT="${ROOT}/tools/devcontainer.sh"

# devcontainer ls finds configs in .devcontainer/*/, paths with spaces too.
devcontainer_lists() (
  project="${SCRATCH}/project"
  mkdir -p "${project}/.devcontainer/one two" "${project}/.devcontainer/three"
  echo '{"name": "alpha", "image": "a"}' \
    >"${project}/.devcontainer/one two/devcontainer.json"
  echo '{"image": "b"}' >"${project}/.devcontainer/three/devcontainer.json"

  out="$(cd "$project" &&
    limited in_home "$SCRIPT" ls 2>&1)"
  expected="alpha
three"
  equal "$expected" "$out"
)

fails "devcontainer without a command" 2 "" "$SCRIPT"
fails "devcontainer unknown command" 2 "unknown command: nope" \
  "$SCRIPT" nope
fails "devcontainer ls with an argument" 2 "ls does not accept" \
  "$SCRIPT" ls extra
fails "devcontainer up without a name" 2 "up requires" \
  "$SCRIPT" up

if installed jq; then
  check "devcontainer ls lists every config" devcontainer_lists
fi

finish
