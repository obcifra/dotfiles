#!/bin/sh
# Downloads a pinned, checksum-verified uv/uvx into ~/.local/bootstrap.
# Usually run as `play --bootstrap`. Supports Linux and macOS on x86_64 and ARM.
set -eu

PROG="${0##*/}"
BOOTSTRAP_DIR="${HOME}/.local/bootstrap"

# Keep the version and the hashes in select_release in sync with
# playbook/playbook-getpython.yml; tests/test-bootstrap-uv.sh checks that they match.
UV_VERSION="0.13.9"

usage() {
    cat <<USAGE
Usage: ${PROG} [-h|--help]

Downloads uv ${UV_VERSION} for this platform, verifies its checksum, and
installs uv and uvx into ${BOOTSTRAP_DIR}. Does nothing if that version is
already there, or if uvx is already installed (on PATH or in ~/.local/bin).
USAGE
}

die() {
    printf '%s: %s\n' "$PROG" "$*" >&2
    exit 1
}

# Sets ASSET and SHA256 for the current platform.
select_release() {
    platform="$(uname -s) $(uname -m)"
    case "$platform" in
        "Linux x86_64")
            ASSET="uv-x86_64-unknown-linux-gnu.tar.gz"
            SHA256="a7fbaff2b9a271d85c1bdb540941090fd1ce011797b4abeb48e4dcd39c2471d5"
            ;;
        "Linux aarch64")
            ASSET="uv-aarch64-unknown-linux-gnu.tar.gz"
            SHA256="0797542018e541a9288855df555c8077eed06f7a47d206362030480e8ecc9f3d"
            ;;
        "Darwin x86_64")
            ASSET="uv-x86_64-apple-darwin.tar.gz"
            SHA256="617a3211261b0fc739562f0071aa34e9739797c510208ede8e2977c30903d041"
            ;;
        "Darwin arm64")
            ASSET="uv-aarch64-apple-darwin.tar.gz"
            SHA256="5aeca67f2283f75235de40d0bd9c0a5bbc5fce23b6d48b3bf9fa1b2db08382ca"
            ;;
        *) die "unsupported platform (found ${platform})" ;;
    esac
}

# Prints the path of a uvx installed outside the bootstrap, if there is one.
# playbook-getpython.yml links it into ~/.local/bin, which may not be on PATH
# yet. Keep in sync with find_uvx in play.sh, which must find the same uvx.
installed_uvx() {
    command -v uvx && return
    [ -x "${HOME}/.local/bin/uvx" ] && printf '%s\n' "${HOME}/.local/bin/uvx"
}

is_current() {
    [ -x "${BOOTSTRAP_DIR}/uvx" ] &&
        [ "$("${BOOTSTRAP_DIR}/uv" --version 2>/dev/null | cut -d' ' -f2)" = "$UV_VERSION" ]
}

# Prints the sha256 of file $1. Not every macOS release has sha256sum.
sha256_of() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$1" | cut -d' ' -f1
    else
        shasum -a 256 "$1" | cut -d' ' -f1
    fi
}

# Downloads ASSET into directory $1 and verifies it.
download() {
    curl --fail --silent --show-error --location --output "$1/${ASSET}" \
        "https://github.com/astral-sh/uv/releases/download/${UV_VERSION}/${ASSET}"
    actual="$(sha256_of "$1/${ASSET}")"
    [ "$actual" = "$SHA256" ] ||
        die "checksum mismatch for ${ASSET} (expected ${SHA256}, got ${actual})"
}

# Unpacks ASSET in directory $1 and installs uv and uvx. Paths are absolute,
# so no "--" is needed; macOS chmod would treat it as a file name.
install_uv() {
    tar -xzf "$1/${ASSET}" -C "$1" --strip-components=1
    mkdir -p "$BOOTSTRAP_DIR"
    chmod 0700 "$BOOTSTRAP_DIR"
    install -m 0755 "$1/uv" "$1/uvx" "$BOOTSTRAP_DIR/"
}

main() {
    case "${1:-}" in
        "") ;;
        -h|--help) usage; exit 0 ;;
        *)
            printf '%s: unexpected argument: %s\n' "$PROG" "$1" >&2
            usage >&2
            exit 2
            ;;
    esac

    if uvx="$(installed_uvx)"; then
        echo "uvx is already installed: ${uvx}; no bootstrap needed"
        return
    fi

    select_release
    if is_current; then
        echo "uv ${UV_VERSION} already bootstrapped in ${BOOTSTRAP_DIR}"
        return
    fi

    tmp="$(mktemp -d "${TMPDIR:-/tmp}/bootstrap-uv.XXXXXX")"
    trap 'rm -rf "$tmp"' EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM

    download "$tmp"
    install_uv "$tmp"
    echo "Bootstrapped uv ${UV_VERSION} into ${BOOTSTRAP_DIR}"
}

main "$@"
