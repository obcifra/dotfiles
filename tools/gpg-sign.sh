#!/usr/bin/env bash
# Write an ASCII-armored detached signature for FILE to ./FILE.<epoch>.sig.
set -euo pipefail

usage() {
  cat <<EOF2
Usage: ${0##*/} FILE

Write a detached, ASCII-armored signature for FILE to ./FILE.<epoch>.sig.
EOF2
}

case "${1:-}" in
  -h|--help) usage; exit 0 ;;
  '') usage >&2; exit 1 ;;
esac

output="${PWD}/${1##*/}.$(date +%s).sig"
gpg --detach-sig --armor --output "${output}" "${1}"
echo "${1} => ${output}"
