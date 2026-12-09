#!/usr/bin/env bash
# Runs a playbook with ansible-playbook (optionally as a dry run), or lints it.
# Works under bash 3.2 (macOS default) and zsh; does not depend on GNU getopt.

# Captured at top level: inside a function, $0 is the function name in zsh.
SCRIPT_NAME="${0##*/}"
# Resolve symlinks (e.g. ~/.local/bin/play) to find the sibling playbook/
# directory, which holds ansible.cfg, .ansible-lint and the playbooks.
PLAYBOOK_DIR="$(cd -- "$(dirname -- "$(realpath -- "$0")")/../playbook" && pwd)"

usage() {
    cat <<EOF
Usage: ${SCRIPT_NAME} [-c|--check] [-t|--tmp] [-e|--extra-vars VAR=VAL] <playbook-file.yml>
       ${SCRIPT_NAME} -l|--lint <playbook-file.yml | all>
       ${SCRIPT_NAME} -b|--bootstrap
       ${SCRIPT_NAME} -h|--help

Runs the given Ansible playbook using uvx ansible-playbook. uvx is taken from
~/.local/bootstrap if present, otherwise from PATH. A playbook file that does
not exist relative to the current directory is looked up in:
  ${PLAYBOOK_DIR}

  -b, --bootstrap   Download a pinned, checksum-verified uv/uvx into
                    ~/.local/bootstrap. playbook-getpython.yml installs uv
                    permanently and removes the bootstrap.

  -c, --check       Dry run: pass --check to ansible-playbook (no changes made).
  -l, --lint        Run ansible-lint instead of the playbook. Use 'all' as the
                    file to lint every playbook-*.yml and tasks/*.yml.
  -t, --tmp         Set TMPDIR (default: \${HOME}/.local/tmp) and create it if needed.
  -e, --extra-vars  Extra variables (VAR=VAL); may be repeated.
EOF
}

set -euo pipefail

# Pinned bootstrap uv (keep in sync with playbook-getpython.yml)
BOOTSTRAP_UV_VERSION="0.13.9"
BOOTSTRAP_UV_SHA256="a7fbaff2b9a271d85c1bdb540941090fd1ce011797b4abeb48e4dcd39c2471d5"
BOOTSTRAP_DIR="${HOME}/.local/bootstrap"

bootstrap_uv() {
    local arch asset
    arch="$(uname -m)"
    if [ "$(uname -s)" != "Linux" ] || [ "$arch" != "x86_64" ]; then
        echo "Error: bootstrap supports Linux x86_64 only (found $(uname -s) $arch)." >&2
        return 1
    fi

    if [ -x "${BOOTSTRAP_DIR}/uv" ] &&
        [ "$("${BOOTSTRAP_DIR}/uv" --version 2>/dev/null | cut -d' ' -f2)" = "$BOOTSTRAP_UV_VERSION" ]; then
        echo "uv ${BOOTSTRAP_UV_VERSION} already bootstrapped in ${BOOTSTRAP_DIR}"
        return 0
    fi

    asset="uv-x86_64-unknown-linux-gnu.tar.gz"
    # Global (not local) so the EXIT trap can still see it under set -u.
    # EXIT rather than RETURN: zsh has no RETURN trap.
    tmp="$(mktemp -d)"
    # shellcheck disable=SC2064
    trap "rm -rf -- '$tmp'" EXIT

    curl --fail --silent --show-error --location \
        --output "${tmp}/${asset}" \
        "https://github.com/astral-sh/uv/releases/download/${BOOTSTRAP_UV_VERSION}/${asset}"
    echo "${BOOTSTRAP_UV_SHA256}  ${tmp}/${asset}" | sha256sum --check --quiet -

    mkdir -p -- "${tmp}/extract"
    tar -xzf "${tmp}/${asset}" -C "${tmp}/extract" --strip-components=1

    mkdir -p -- "$BOOTSTRAP_DIR"
    chmod 0700 -- "$BOOTSTRAP_DIR"
    install -m 0755 -- "${tmp}/extract/uv" "${tmp}/extract/uvx" "$BOOTSTRAP_DIR/"
    echo "Bootstrapped uv ${BOOTSTRAP_UV_VERSION} into ${BOOTSTRAP_DIR}"
}

# Prefer the bootstrap uvx; fall back to uvx on PATH.
find_uvx() {
    if [ -x "${BOOTSTRAP_DIR}/uvx" ]; then
        UVX="${BOOTSTRAP_DIR}/uvx"
    elif command -v uvx >/dev/null 2>&1; then
        UVX="$(command -v uvx)"
    else
        echo "Error: uvx not found. Run '${SCRIPT_NAME} --bootstrap' first." >&2
        exit 3
    fi
}

BOOTSTRAP_MODE=0
CHECK_MODE=0
LINT_MODE=0
USE_ALT_TMPDIR=0
EXTRA_VARS=()

# Hand-rolled option parsing. macOS ships BSD getopt, which has no long
# options, and getopt output differs between shells, so getopt is avoided.
# Options may appear before or after the playbook file, as with GNU getopt.
POSITIONAL=()
while [ "$#" -gt 0 ]; do
    case "$1" in
        -h|--help)
            usage
            exit 0
            ;;
        -b|--bootstrap)
            BOOTSTRAP_MODE=1
            shift
            ;;
        -c|--check)
            CHECK_MODE=1
            shift
            ;;
        -l|--lint)
            LINT_MODE=1
            shift
            ;;
        -t|--tmp)
            USE_ALT_TMPDIR=1
            shift
            ;;
        -e|--extra-vars)
            if [ "$#" -lt 2 ]; then
                echo "Error: $1 requires a VAR=VAL argument." >&2
                usage >&2
                exit 1
            fi
            EXTRA_VARS+=("-e" "$2")
            shift 2
            ;;
        --extra-vars=*)
            EXTRA_VARS+=("-e" "${1#*=}")
            shift
            ;;
        --)
            shift
            while [ "$#" -gt 0 ]; do
                POSITIONAL+=("$1")
                shift
            done
            ;;
        -*)
            echo "Unknown option: $1" >&2
            usage >&2
            exit 1
            ;;
        *)
            POSITIONAL+=("$1")
            shift
            ;;
    esac
done
# ${arr[@]+...} avoids "unbound variable" on empty arrays (bash < 4.4, set -u)
set -- ${POSITIONAL[@]+"${POSITIONAL[@]}"}

if [ "$BOOTSTRAP_MODE" -eq 1 ]; then
    if [ "$#" -ne 0 ] || [ "$LINT_MODE" -eq 1 ] || [ "$CHECK_MODE" -eq 1 ]; then
        echo "Error: --bootstrap takes no playbook and no other mode." >&2
        exit 1
    fi
elif [ "$#" -ne 1 ]; then
    usage >&2
    exit 1
fi

if [ "$LINT_MODE" -eq 1 ] && [ "$CHECK_MODE" -eq 1 ]; then
    echo "Error: --lint and --check are mutually exclusive." >&2
    exit 1
fi

PLAYBOOK_FILE="${1:-}"

if [ "$USE_ALT_TMPDIR" -eq 1 ]; then
    TMPDIR="${TMPDIR:-${HOME}/.local/tmp}"
    mkdir -p -- "$TMPDIR"
    export TMPDIR
fi

if [ "$BOOTSTRAP_MODE" -eq 1 ]; then
    bootstrap_uv
    exit
fi

find_uvx

if [ "$LINT_MODE" -eq 1 ]; then
    if [ "$PLAYBOOK_FILE" = "all" ]; then
        cd -- "$PLAYBOOK_DIR"
        # Glob with nullglob semantics, which differ between shells.
        if [ -n "${ZSH_VERSION:-}" ]; then
            setopt nullglob
        else
            shopt -s nullglob
        fi
        files=(playbook-*.yml tasks/*.yml)
        if [ "${#files[@]}" -eq 0 ]; then
            echo "Error: no playbooks found to lint." >&2
            exit 2
        fi
        exec "$UVX" ansible-lint "${files[@]}"
    fi
fi

# Fall back to playbook/ so `play playbook-getgo.yml` works from anywhere.
if [ ! -f "$PLAYBOOK_FILE" ] && [ -f "${PLAYBOOK_DIR}/${PLAYBOOK_FILE}" ]; then
    PLAYBOOK_FILE="${PLAYBOOK_DIR}/${PLAYBOOK_FILE}"
fi

if [ ! -f "$PLAYBOOK_FILE" ]; then
    echo "Error: File '$PLAYBOOK_FILE' not found here or in ${PLAYBOOK_DIR}." >&2
    exit 2
fi

# Resolve the file, then run from playbook/ so ansible.cfg and
# .ansible-lint apply regardless of the caller's working directory.
PLAYBOOK_FILE="$(realpath -- "$PLAYBOOK_FILE")"
cd -- "$PLAYBOOK_DIR"

if [ "$LINT_MODE" -eq 1 ]; then
    exec "$UVX" ansible-lint "$PLAYBOOK_FILE"
fi

ARGS=()
if [ "$CHECK_MODE" -eq 1 ]; then
    ARGS+=("--check")
fi

# ${arr[@]+...} avoids "unbound variable" on empty arrays (bash < 4.4, set -u)
exec "$UVX" --from ansible-core ansible-playbook \
    ${ARGS[@]+"${ARGS[@]}"} ${EXTRA_VARS[@]+"${EXTRA_VARS[@]}"} "$PLAYBOOK_FILE"
