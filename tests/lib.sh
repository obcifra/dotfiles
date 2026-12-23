# shellcheck shell=sh
# Helpers shared by tests/*.sh. Source it, run checks, then call finish.
# Creates a scratch directory, SCRATCH, that is removed on exit.

FAILURES=0
SCRATCH="$(mktemp -d "${TMPDIR:-/tmp}/dotfiles-test.XXXXXX")" || exit 1
SCRATCH="$(cd "$SCRATCH" && pwd -P)"
trap 'rm -rf "$SCRATCH"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# check DESCRIPTION COMMAND...: records whether COMMAND succeeds.
check() {
    desc="$1"
    shift
    if "$@"; then
        printf 'test: ok   %s\n' "$desc"
    else
        printf 'test: FAIL %s\n' "$desc"
        FAILURES=$((FAILURES + 1))
    fi
}

# equal EXPECTED ACTUAL: succeeds if both are the same, else shows them.
equal() {
    [ "$1" = "$2" ] && return 0
    printf 'expected:\n%s\ngot:\n%s\n' "$1" "$2" | sed 's/^/  | /'
    return 1
}

# Creates executable $1 from standard input.
make_command() {
    mkdir -p "$(dirname "$1")"
    cat >"$1"
    chmod +x "$1"
}

finish() {
    if [ "$FAILURES" -ne 0 ]; then
        echo "test: ${FAILURES} check(s) failed"
        exit 1
    fi
    echo "test: all checks passed"
}
