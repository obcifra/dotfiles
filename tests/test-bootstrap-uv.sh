#!/bin/sh
# Tests tools/bootstrap-uv.sh.
# Usage: tests/test-bootstrap-uv.sh
#
# A fake uname selects each platform, so any host can check every platform's
# download. When posing as macOS, PATH holds only MACOS_BIN: the commands that
# the bootstrap needs and a Mac has, which reject what BSD versions reject.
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

# Records the URL and "downloads" ARCHIVE.
make_command "${SCRATCH}/curl/curl" <<'CURL'
#!/bin/sh
while [ "$#" -gt 0 ]; do
  case "$1" in
    --output) cat "$ARCHIVE" >"$2"; shift ;;
    https://*) echo "$1" >"$CURL_LOG" ;;
  esac
  shift
done
CURL

# The script under test, and what the fake curl downloads. By default that
# matches no pinned hash; test_install replaces both.
script="$SCRIPT"
archive="${SCRATCH}/not-uv"
echo "not uv" >"$archive"

# Fills MACOS_BIN. A command missing from it, such as sha256sum, which older
# macOS releases lack, is one the bootstrap must not depend on.
MACOS_BIN="${SCRATCH}/macos"
make_macos() {
  mkdir -p "$MACOS_BIN"
  for command in curl tar gzip; do
    ln -s "$(command -v "$command")" "${MACOS_BIN}/${command}"
  done

  # BSD versions of these have no long options.
  for command in cat chmod cut install mkdir mktemp rm; do
    make_command "${MACOS_BIN}/${command}" <<BSD
#!/bin/sh
for arg in "\$@"; do
  case "${command} \$arg" in
    "chmod --") echo "chmod: --: No such file or directory" >&2; exit 1 ;;
    *" --"?*) echo "${command}: illegal option -- -" >&2; exit 1 ;;
  esac
done
exec "$(command -v "$command")" "\$@"
BSD
  done

  if has sha256sum; then
    make_command "${MACOS_BIN}/shasum" <<SHASUM
#!/bin/sh
[ "\$1 \$2" = "-a 256" ] || { echo "shasum: expected -a 256" >&2; exit 1; }
shift 2
exec "$(command -v sha256sum)" "\$@"
SHASUM
  else
    ln -s "$(command -v shasum)" "${MACOS_BIN}/shasum"
  fi
}

# run_as OS MACHINE [PATH-PREFIX]: runs the bootstrap in home while posing as
# the given platform. Sets out and status.
run_as() {
  system_path="$PATH"
  [ "$1" = Darwin ] && system_path="$MACOS_BIN"
  out="$(env HOME="$home" FAKE_OS="$1" FAKE_MACHINE="$2" \
    CURL_LOG="${SCRATCH}/url" ARCHIVE="$archive" \
    PATH="${3:-}${SCRATCH}/uname:${system_path}" "$script" 2>&1)"
  status=$?
}

# bootstrap_as OS MACHINE [PATH-PREFIX]: like run_as, in a new, empty home,
# which it sets.
bootstrap_as() {
  home="${SCRATCH}/home-$1-$2"
  rm -rf "$home"
  mkdir -p "$home"
  run_as "$@"
}

says() { contains "$out" "$1"; }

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

# The same ARM machine is "arm64" to macOS and "aarch64" to Linux, so each
# name is supported on one system only.
test_unsupported() {
  while read -r os machine; do
    bootstrap_as "$os" "$machine" "${SCRATCH}/curl:"
    check "unsupported ${os} ${machine}: exits 1" [ "$status" -eq 1 ]
    check "unsupported ${os} ${machine}: is named" says "found ${os} ${machine}"
    check "unsupported ${os} ${machine}: downloads nothing" \
      [ ! -e "${SCRATCH}/url" ]
  done <<PLATFORMS
Linux riscv64
Linux arm64
Darwin aarch64
Darwin i386
FreeBSD x86_64
PLATFORMS
}

# Installs a stand-in release on every platform, offline. A copy of the script
# pins the stand-in's hash, so that its checksum is verified as usual.
test_install() {
  release="${SCRATCH}/release"
  make_command "${release}/uv" <<UV
#!/bin/sh
echo "uv ${VERSION} (stand-in)"
UV
  make_command "${release}/uvx" </dev/null
  archive="${SCRATCH}/release.tar.gz"
  tar -czf "$archive" -C "$SCRATCH" release
  hash="$(PATH="${MACOS_BIN}:${PATH}" shasum -a 256 "$archive" | cut -d' ' -f1)"
  script="${SCRATCH}/bootstrap-uv.sh"
  sed "s/SHA256=\"[0-9a-f]*\"/SHA256=\"${hash}\"/" "$SCRIPT" >"$script"
  chmod +x "$script"

  while read -r os machine _; do
    bootstrap_as "$os" "$machine" "${SCRATCH}/curl:"
    check_installed "${os} ${machine}: stand-in"
    rm -f "${SCRATCH}/url"
    run_as "$os" "$machine" "${SCRATCH}/curl:"
    check "${os} ${machine}: a second run keeps uv" says "already bootstrapped"
    check "${os} ${machine}: a second run downloads nothing" \
      [ ! -e "${SCRATCH}/url" ]
  done <<PLATFORMS
$PLATFORMS
PLATFORMS

  script="$SCRIPT"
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

# check_installed DESCRIPTION: checks the result of bootstrap_as.
check_installed() {
  check "$1: downloads and installs" equal 0 "$status"
  [ "$status" -eq 0 ] || printf '%s\n' "$out"
  dir="${home}/.local/bootstrap"
  check "$1: uv is executable" [ -x "${dir}/uv" ]
  check "$1: uvx is executable" [ -x "${dir}/uvx" ]
  check "$1: directory is private" equal "drwx------" \
    "$(find "$dir" -prune -exec ls -ld {} + | cut -c1-10)"
}

test_downloads() {
  while read -r os machine _; do
    bootstrap_as "$os" "$machine"
    check_installed "${os} ${machine}"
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

make_macos
test_options
test_pins
test_selection
test_unsupported
test_install
test_installed
if [ "${BOOTSTRAP_TEST_NETWORK:-0}" = 1 ]; then
  test_downloads
  test_native
else
  skip "downloads (set BOOTSTRAP_TEST_NETWORK=1)"
fi
finish
