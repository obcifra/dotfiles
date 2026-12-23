#!/bin/sh
# Decrypt FILE.<epoch>.enc back to FILE.
set -eu

usage() {
  cat <<EOF2
Usage: ${0##*/} FILE.<epoch>.enc

Decrypt FILE.<epoch>.enc (as written by gpg-encrypt) to FILE.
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
case "$1" in
  *.*.enc) ;;
  *) usage_error "not a FILE.<epoch>.enc name: $1" ;;
esac

output="${1%.*.enc}"
gpg --decrypt --output "${output}" -- "$1"
printf '%s => %s\n' "$1" "${output}"
