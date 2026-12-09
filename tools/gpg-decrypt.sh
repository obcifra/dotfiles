#!/usr/bin/env bash
# Decrypt FILE.<epoch>.enc back to FILE.
set -euo pipefail

usage() {
  cat <<EOF2
Usage: ${0##*/} FILE.<epoch>.enc

Decrypt FILE.<epoch>.enc (as written by gpg-encrypt) to FILE.
EOF2
}

case "${1:-}" in
  -h|--help) usage; exit 0 ;;
  *.*.enc) ;;
  *) usage >&2; exit 1 ;;
esac

output="${1%.*.enc}"
gpg --decrypt --output "${output}" "${1}"
echo "${1} => ${output}"
