#!/bin/sh
# Tests tools/new-session.sh: usage errors and the workspace it builds, with
# the installed tmux, vim and shell configs.
# Usage: tests/test-new-session.sh

set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
# shellcheck source=tests/lib.sh
. "${ROOT}/tests/lib.sh"

SCRIPT="${ROOT}/tools/new-session.sh"

# new-session, run from inside a tmux session, adds a window with editor,
# agent and shell panes, and the editor keeps running.
new_session_builds_workspace() (
  status=0
  mkdir -p "${SCRATCH}/project"
  in_home tmux new-session -d -s base -x 120 -y 40 || return 1
  socket="$(in_home tmux display-message -p '#{socket_path}')"

  runs in_home env TMUX="${socket},0,0" \
    "$SCRIPT" --ade "${SCRATCH}/project" || status=1
  # Give the editor time to start, or to fail (remain-on-exit keeps the pane).
  sleep 2
  panes="$(in_home tmux list-panes -t 'base:{end}' \
    -F '#{pane_title}:#{?pane_dead,dead,live}' | sort | tr '\n' ' ')"
  in_home tmux kill-server >/dev/null 2>&1

  [ "$status" -eq 0 ] || return 1
  equal "agent:live editor:live shell:live " "$panes"
)

fails "new-session --ade --ide" 2 "--ade and --ide are mutually" \
  "$SCRIPT" --ade --ide
fails "new-session with two directories" 2 "" \
  "$SCRIPT" / /
fails "new-session with a missing directory" 1 "not a directory: /nope" \
  "$SCRIPT" /nope --ide

if installed tmux && installed vim; then
  check "configs install" install_home
  check "new-session builds a workspace" new_session_builds_workspace
fi

finish
