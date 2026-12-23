#!/bin/sh
# Initialize a persistent tmux workspace.
# POSIX sh, so it runs unchanged on Linux and macOS. Functions with a ( ) body
# run in a subshell, so their variables stay local.
set -eu

readonly PROGRAM_NAME="${0##*/}"
readonly VERSION="2.1.0"

usage() {
    cat <<EOF
Usage: ${PROGRAM_NAME} [OPTIONS] [DIRECTORY]

Initialize a tmux workspace for DIRECTORY (default: current directory).

Arguments:
  DIRECTORY              Existing target directory (default: current directory)

Options:
      --ade              Use editor, agent, and shell panes (default)
      --ide              Use editor and shell panes
  -h, --help             Display this help and exit
  -v, --version          Display version information and exit
EOF
}

die() {
    printf '%s: %s\n' "${PROGRAM_NAME}" "$*" >&2
    exit 1
}

usage_error() {
    printf '%s: %s\n' "${PROGRAM_NAME}" "$*" >&2
    usage >&2
    exit 2
}

require_command() {
    command -v "$1" >/dev/null 2>&1 || die "required command not found: $1"
}

vim_command() {
    if command -v nvim >/dev/null 2>&1; then
        printf '%s\n' nvim
    else
        printf '%s\n' vim
    fi
}

window_name_for_directory() (
    target_directory=$1

    # Display the final component at the filesystem root, otherwise retain the
    # directory and its immediate parent.
    if [ "${target_directory}" = / ]; then
        printf '/\n'
        return
    fi

    parent_directory=${target_directory%/*}
    if [ -z "${parent_directory}" ] || [ "${parent_directory}" = / ]; then
        printf '%s\n' "${target_directory##*/}"
    else
        printf '%s/%s\n' "${parent_directory##*/}" "${target_directory##*/}"
    fi
)

# configure_window WINDOW DIRECTORY MODE EDITOR
configure_window() (
    window_target=$1
    target_directory=$2
    workspace_mode=$3
    editor_command=$4

    # Start with a shell so remain-on-exit can be enabled before the editor
    # command is run; an editor that exits immediately must still leave a pane.
    editor_pane=$(tmux display-message -p -t "${window_target}" '#{pane_id}')
    tmux set-option -w -t "${window_target}" remain-on-exit on
    tmux set-option -w -t "${window_target}" pane-border-status top
    tmux set-option -w -t "${window_target}" pane-border-format ' #{pane_title} '

    # Split vertically first so the shell spans the bottom 20% of the window.
    shell_pane=$(tmux split-window -d -v -l 20% -P -F '#{pane_id}' \
        -t "${editor_pane}" -c "${target_directory}")

    tmux select-pane -t "${editor_pane}" -T editor
    tmux select-pane -t "${shell_pane}" -T shell
    if [ "${workspace_mode}" = ade ]; then
        # The remaining top area is split 60/40 between editor and agent.
        agent_pane=$(tmux split-window -d -h -l 40% -P -F '#{pane_id}' \
            -t "${editor_pane}" -c "${target_directory}")
        tmux select-pane -t "${agent_pane}" -T agent
    fi
    tmux respawn-pane -k -t "${editor_pane}" -c "${target_directory}" \
        "${editor_command}" "${target_directory}"

    # The targets are relative to the active window, so these prefix bindings
    # work for every workspace window created by this script.
    if [ "${workspace_mode}" = ade ]; then
        tmux bind-key -T prefix a select-pane -t '{top-right}'
    fi
    tmux bind-key -T prefix e select-pane -t '{top-left}'
    tmux bind-key -T prefix s select-pane -t '{bottom-left}'
)

main() {
    selected_mode="" workspace_mode=ade
    target_input=. directories=0 options=1
    inside_tmux=false

    require_command basename
    require_command tmux

    # Hand-rolled parsing: macOS ships BSD getopt, which has no long options.
    # Options may appear before or after the directory.
    for arg in "$@"; do
        if [ "${options}" -eq 1 ]; then
            case "${arg}" in
                --ade|--ide)
                    workspace_mode=${arg#--}
                    if [ -n "${selected_mode}" ] && [ "${selected_mode}" != "${workspace_mode}" ]; then
                        usage_error "--ade and --ide are mutually exclusive"
                    fi
                    selected_mode=${workspace_mode}
                    continue
                    ;;
                -h|--help)
                    usage
                    exit 0
                    ;;
                -v|--version)
                    printf '%s %s\n' "${PROGRAM_NAME}" "${VERSION}"
                    exit 0
                    ;;
                --)
                    options=0
                    continue
                    ;;
                -?*)
                    usage_error "unrecognized option: ${arg}"
                    ;;
            esac
        fi
        # An empty argument means the default, as if it were not given.
        target_input=${arg:-.}
        directories=$((directories + 1))
    done
    [ "${directories}" -le 1 ] || usage_error "expected at most one DIRECTORY"
    [ -d "${target_input}" ] || die "not a directory: ${target_input}"
    target_directory=$(cd "${target_input}" && pwd -P)
    window_name=$(window_name_for_directory "${target_directory}")

    editor_command=$(vim_command)
    require_command "${editor_command}"

    if [ -n "${TMUX:-}" ]; then
        inside_tmux=true
    fi

    if tmux has-session 2>/dev/null; then
        # A running tmux server always gets a fresh workspace window.  Outside
        # tmux, attach to an existing session after making that window active.
        if [ "${inside_tmux}" = true ]; then
            session_name=$(tmux display-message -p '#{session_name}')
        else
            session_name=$(tmux list-sessions -F '#{session_name}' | head -n 1)
        fi
        window_target=$(tmux new-window -d -P -F '#{window_id}' -t "${session_name}" \
            -n "${window_name}" -c "${target_directory}")
    else
        session_name=$(basename "${target_directory}")
        window_target=$(tmux new-session -d -P -F '#{window_id}' -s "${session_name}" \
            -n "${window_name}" -c "${target_directory}")
    fi

    configure_window "${window_target}" "${target_directory}" "${workspace_mode}" \
        "${editor_command}"

    tmux select-window -t "${window_target}"
    if [ "${inside_tmux}" = false ]; then
        tmux attach-session -t "${session_name}"
    fi
}

main "$@"
