#!/bin/sh
# Write an ASCII-armored detached signature for FILE to ./FILE.<epoch>.sig.
set -eu

usage() {
  cat <<EOF2
Usage: ${0##*/} FILE

Write a detached, ASCII-armored signature for FILE to ./FILE.<epoch>.sig.
EOF2
}

usage_error() {
  printf '%s: %s\n' "${0##*/}" "$*" >&2
  usage >&2
  exit 2
}

case "${1:-}" in
  -h|--help) usage; exit 0 ;;
  --) shift ;;
  -?*) usage_error "unrecognized option: $1" ;;
esac
if [ "$#" -ne 1 ] || [ -z "$1" ]; then
  usage_error "expected exactly one FILE"
fi

output="${PWD}/${1##*/}.$(date +%s).sig"
gpg --detach-sig --armor --output "${output}" -- "$1"
printf '%s => %s\n' "$1" "${output}"
