#!/bin/sh
# Tests tools/bootstrap-uv.sh.
# Usage: tests/test-bootstrap-uv.sh
#
# A fake uname selects each platform, so any host can check every platform's
# download. The commands that unpack and install it are the host's own, so
# running this on Linux and macOS covers GNU and BSD tools.
#
# Environment:
#   BOOTSTRAP_TEST_NETWORK=1  Also download every pinned release, run the one
#                             for this host, and dry-run the Python playbook.

set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
# shellcheck source=tests/lib.sh
. "${ROOT}/tests/lib.sh"

# System directories only, so a uvx installed by the user is not found.
PATH="/usr/bin:/bin:/usr/sbin:/sbin"

SCRIPT="${ROOT}/tools/bootstrap-uv.sh"
PLAYBOOK="${ROOT}/playbook/playbook-getpython.yml"
VERSION="$(sed -n 's/^UV_VERSION="\(.*\)"$/\1/p' "$SCRIPT")"

# "OS machine release-target" for every supported platform.
PLATFORMS="Linux x86_64 x86_64-unknown-linux-gnu
Linux aarch64 aarch64-unknown-linux-gnu
Darwin x86_64 x86_64-apple-darwin
Darwin arm64 aarch64-apple-darwin"

make_command "${SCRATCH}/uname/uname" <<'UNAME'
#!/bin/sh
case "$1" in
    -s) echo "$FAKE_OS" ;;
    -m) echo "$FAKE_MACHINE" ;;
esac
UNAME

# Records the URL and "downloads" a file that cannot match any pinned hash.
make_command "${SCRATCH}/curl/curl" <<'CURL'
#!/bin/sh
while [ "$#" -gt 0 ]; do
    case "$1" in
        --output) echo "not uv" >"$2"; shift ;;
        https://*) echo "$1" >"$CURL_LOG" ;;
    esac
    shift
done
CURL

# bootstrap_as OS MACHINE [PATH-PREFIX]: bootstraps a new, empty HOME while
# posing as the given platform. Sets home, out and status.
bootstrap_as() {
    home="${SCRATCH}/home-$1-$2"
    rm -rf "$home"
    mkdir -p "$home"
    out="$(env HOME="$home" FAKE_OS="$1" FAKE_MACHINE="$2" \
        CURL_LOG="${SCRATCH}/url" \
        PATH="${3:-}${SCRATCH}/uname:${PATH}" "$SCRIPT" 2>&1)"
    status=$?
}

says() {
    case "$out" in *"$1"*) return 0 ;; esac
    equal "$1" "$out"
}

# Prints "asset hash" lines for the uv releases pinned in file $1.
pins() {
    grep -oE 'uv-[a-z0-9_-]+\.tar\.gz|[0-9a-f]{64}' "$1" | paste - - | sort
}

test_selection() {
    while read -r os machine target; do
        bootstrap_as "$os" "$machine" "${SCRATCH}/curl:"
        check "${os} ${machine}: requests its release" equal \
            "https://github.com/astral-sh/uv/releases/download/${VERSION}/uv-${target}.tar.gz" \
            "$(cat "${SCRATCH}/url")"
        check "${os} ${machine}: rejects a bad checksum" [ "$status" -eq 1 ]
        check "${os} ${machine}: explains the bad checksum" says "checksum mismatch"
        check "${os} ${machine}: installs nothing" [ ! -e "${home}/.local" ]
        rm -f "${SCRATCH}/url"
    done <<PLATFORMS
$PLATFORMS
PLATFORMS
}

test_unsupported() {
    bootstrap_as Linux riscv64 "${SCRATCH}/curl:"
    check "unsupported platform: exits 1" [ "$status" -eq 1 ]
    check "unsupported platform: is named" says "Linux riscv64"
    check "unsupported platform: downloads nothing" [ ! -e "${SCRATCH}/url" ]
}

# An installed uvx, on PATH or where playbook-getpython.yml links it, makes the
# bootstrap unnecessary.
test_installed() {
    for dir in "${SCRATCH}/elsewhere" "${SCRATCH}/installed/.local/bin"; do
        make_command "${dir}/uvx" </dev/null
        home="${SCRATCH}/installed"
        prefix=""
        [ "$dir" = "${home}/.local/bin" ] || prefix="${dir}:"
        mkdir -p "$home"
        out="$(env HOME="$home" CURL_LOG="${SCRATCH}/url" \
            PATH="${prefix}${SCRATCH}/curl:${PATH}" "$SCRIPT" 2>&1)"
        check "installed uvx: exits 0" equal 0 "$?"
        check "installed uvx: is named" says "already installed: ${dir}/uvx"
        check "installed uvx: downloads nothing" [ ! -e "${SCRATCH}/url" ]
        check "installed uvx: creates no bootstrap" [ ! -e "${home}/.local/bootstrap" ]
        rm -f "${SCRATCH}/url"
    done
}

test_options() {
    out="$("$SCRIPT" --help 2>&1)"
    check "--help exits 0" [ "$?" -eq 0 ]
    check "--help prints usage" says "Usage: bootstrap-uv.sh"
    out="$("$SCRIPT" --nope 2>&1)"
    check "unknown option exits 2" [ "$?" -eq 2 ]
}

test_pins() {
    check "pins four platforms" [ "$(pins "$SCRIPT" | wc -l)" -eq 4 ]
    check "pins match playbook-getpython.yml" equal \
        "$(pins "$SCRIPT")" "$(pins "$PLAYBOOK")"
    check "version matches playbook-getpython.yml" equal "$VERSION" \
        "$(sed -n 's/^ *package_version: "\(.*\)"$/\1/p' "$PLAYBOOK")"
}

test_downloads() {
    while read -r os machine _; do
        bootstrap_as "$os" "$machine"
        check "${os} ${machine}: downloads and installs" equal 0 "$status"
        [ "$status" -eq 0 ] || printf '%s\n' "$out"
        dir="${home}/.local/bootstrap"
        check "${os} ${machine}: uv is executable" [ -x "${dir}/uv" ]
        check "${os} ${machine}: uvx is executable" [ -x "${dir}/uvx" ]
        check "${os} ${machine}: directory is private" equal "drwx------" \
            "$(find "$dir" -prune -exec ls -ld {} + | cut -c1-10)"
        rm -rf "$home"
    done <<PLATFORMS
$PLATFORMS
PLATFORMS
}

# Uses the real uname: the installed uv must run on this host.
test_native() {
    home="${SCRATCH}/native"
    mkdir -p "$home"
    out="$(env HOME="$home" "${ROOT}/tools/play.sh" --bootstrap 2>&1)"
    check "native: play --bootstrap succeeds" equal 0 "$?"
    out="$("${home}/.local/bootstrap/uv" --version 2>&1)"
    check "native: uv runs" says "uv ${VERSION}"
    out="$(env HOME="$home" PATH="${SCRATCH}/curl:${PATH}" "$SCRIPT" 2>&1)"
    check "native: a second run keeps uv" says "already bootstrapped"

    out="$(env HOME="$home" "${ROOT}/tools/play.sh" -c playbook-getpython.yml 2>&1)"
    status=$?
    check "native: playbook-getpython.yml dry run" equal 0 "$status"
    [ "$status" -eq 0 ] || printf '%s\n' "$out"
}

test_options
test_pins
test_selection
test_unsupported
test_installed
if [ "${BOOTSTRAP_TEST_NETWORK:-0}" = 1 ]; then
    test_downloads
    test_native
else
    echo "test: skip downloads (set BOOTSTRAP_TEST_NETWORK=1)"
fi
finish
