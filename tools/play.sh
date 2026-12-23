#!/bin/sh
# Runs a playbook with ansible-playbook (optionally as a dry run), or lints it.
# POSIX sh, so it runs unchanged on Linux and macOS.
set -eu
unset CDPATH # It would make cd search elsewhere and print the result.

PROG="${0##*/}"
BOOTSTRAP_DIR="${HOME}/.local/bootstrap"

# Prints the absolute path of $1, following symlinks. Neither realpath nor
# readlink -f exists on every supported macOS. The body is a subshell, so its
# variables and directory changes stay local.
resolve_path() (
    path="$1"
    while [ -L "$path" ]; do
        cd -P -- "$(dirname -- "$path")"
        path="$(readlink -- "${path##*/}")"
    done
    cd -P -- "$(dirname -- "$path")"
    printf '%s/%s\n' "$(pwd -P)" "${path##*/}"
)

# Resolve symlinks (e.g. ~/.local/bin/play) to find bootstrap-uv.sh next to
# this script, and the sibling playbook/ directory, which holds ansible.cfg,
# .ansible-lint and the playbooks.
SCRIPT_PATH="$(resolve_path "$0")"
TOOLS_DIR="${SCRIPT_PATH%/*}"
PLAYBOOK_DIR="${TOOLS_DIR%/*}/playbook"

usage() {
    cat <<USAGE
Usage: ${PROG} [-c|--check] [-t|--tmp] [-e|--extra-vars VAR=VAL] <playbook-file.yml>
       ${PROG} -l|--lint <playbook-file.yml | all>
       ${PROG} -b|--bootstrap
       ${PROG} -h|--help

Runs the given Ansible playbook using uvx ansible-playbook. uvx is taken from
~/.local/bootstrap if present, otherwise from PATH or ~/.local/bin. A playbook
file that does not exist relative to the current directory is looked up in:
  ${PLAYBOOK_DIR}

  -b, --bootstrap   Download a pinned, checksum-verified uv/uvx into
                    ~/.local/bootstrap, unless uvx is already installed.
                    playbook-getpython.yml installs uv permanently and
                    removes the bootstrap.

  -c, --check       Dry run: pass --check to ansible-playbook (no changes made).
  -l, --lint        Run ansible-lint instead of the playbook. Use 'all' as the
                    file to lint every playbook-*.yml and tasks/*.yml.
  -t, --tmp         Set TMPDIR (default: \${HOME}/.local/tmp) and create it if needed.
  -e, --extra-vars  Extra variables (VAR=VAL); may be repeated.
USAGE
}

die() {
    printf '%s: %s\n' "$PROG" "$*" >&2
    exit 1
}

usage_error() {
    printf '%s: %s\n' "$PROG" "$*" >&2
    usage >&2
    exit 2
}

# Prints the uvx to use: the bootstrap copy, else the one on PATH, else the one
# playbook-getpython.yml installs, in case ~/.local/bin is not on PATH yet.
find_uvx() {
    if [ -x "${BOOTSTRAP_DIR}/uvx" ]; then
        printf '%s\n' "${BOOTSTRAP_DIR}/uvx"
    elif command -v uvx; then
        return
    elif [ -x "${HOME}/.local/bin/uvx" ]; then
        printf '%s\n' "${HOME}/.local/bin/uvx"
    else
        die "uvx not found; run '${PROG} --bootstrap' first"
    fi
}

# Prints the absolute path of playbook $1. Falls back to playbook/ so that
# `play playbook-getgolang.yml` works from anywhere.
find_playbook() {
    if [ -f "$1" ]; then
        resolve_path "$1"
    elif [ -f "${PLAYBOOK_DIR}/$1" ]; then
        resolve_path "${PLAYBOOK_DIR}/$1"
    else
        die "file '$1' not found here or in ${PLAYBOOK_DIR}"
    fi
}

lint_all() {
    cd -- "$PLAYBOOK_DIR"
    exec "$uvx" ansible-lint playbook-*.yml tasks/*.yml
}

main() {
    bootstrap=0 check=0 lint=0 alt_tmp=0
    playbook="" playbooks=0 options=1

    # Options may appear before or after the playbook. Each original argument
    # is shifted off the front; -e options are appended to the back. After
    # `remaining` arguments, "$@" holds only the -e options.
    remaining=$#
    while [ "$remaining" -gt 0 ]; do
        arg="$1"
        shift
        remaining=$((remaining - 1))
        if [ "$options" -eq 1 ]; then
            case "$arg" in
                -h|--help) usage; exit 0 ;;
                -b|--bootstrap) bootstrap=1; continue ;;
                -c|--check) check=1; continue ;;
                -l|--lint) lint=1; continue ;;
                -t|--tmp) alt_tmp=1; continue ;;
                -e|--extra-vars)
                    [ "$remaining" -gt 0 ] ||
                        usage_error "${arg} requires a VAR=VAL argument"
                    set -- "$@" -e "$1"
                    shift
                    remaining=$((remaining - 1))
                    continue
                    ;;
                --extra-vars=*) set -- "$@" -e "${arg#*=}"; continue ;;
                --) options=0; continue ;;
                -*) usage_error "unrecognized option: ${arg}" ;;
            esac
        fi
        playbook="$arg"
        playbooks=$((playbooks + 1))
    done

    if [ "$bootstrap" -eq 1 ]; then
        [ "$((playbooks + lint + check))" -eq 0 ] ||
            usage_error "--bootstrap takes no playbook and no other mode"
    elif [ "$playbooks" -ne 1 ]; then
        usage_error "expected exactly one playbook"
    fi
    [ "$((lint + check))" -lt 2 ] ||
        usage_error "--lint and --check are mutually exclusive"

    if [ "$alt_tmp" -eq 1 ]; then
        TMPDIR="${TMPDIR:-${HOME}/.local/tmp}"
        mkdir -p -- "$TMPDIR"
        export TMPDIR
    fi

    [ "$bootstrap" -eq 0 ] || exec "${TOOLS_DIR}/bootstrap-uv.sh"

    uvx="$(find_uvx)"
    if [ "$lint" -eq 1 ] && [ "$playbook" = "all" ]; then
        lint_all
    fi

    # Run from playbook/ so ansible.cfg and .ansible-lint apply regardless of
    # the caller's working directory.
    playbook="$(find_playbook "$playbook")"
    cd -- "$PLAYBOOK_DIR"
    [ "$lint" -eq 0 ] || exec "$uvx" ansible-lint "$playbook"

    [ "$check" -eq 0 ] || set -- --check "$@"
    exec "$uvx" --from ansible-core ansible-playbook "$@" "$playbook"
}

main "$@"
