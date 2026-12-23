#!/bin/sh
# Decrypt FILE.<epoch>.enc back to FILE.
set -eu

PROG="${0##*/}"

usage() {
  cat <<USAGE
Usage: ${PROG} FILE.<epoch>.enc

Decrypt FILE.<epoch>.enc (as written by gpg-encrypt) to FILE.
USAGE
}

usage_error() {
  printf '%s: %s\n' "$PROG" "$*" >&2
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
gpg --decrypt --output "$output" -- "$1"
printf '%s => %s\n' "$1" "$output"
