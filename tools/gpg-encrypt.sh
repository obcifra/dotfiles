#!/bin/sh
# Encrypt FILE to ./FILE.<epoch>.enc (ASCII-armored) for the default recipient.
set -eu

PROG="${0##*/}"
RECIPIENT="${GPG_RECIPIENT:-0x12813A70E33FDA8A}"

usage() {
  cat <<USAGE
Usage: ${PROG} FILE

Encrypt FILE to ./FILE.<epoch>.enc for \$GPG_RECIPIENT (default ${RECIPIENT}).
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

output="${PWD}/${1##*/}.$(date +%s).enc"
gpg --encrypt --armor --output "$output" --recipient "$RECIPIENT" -- "$1"
printf '%s => %s\n' "$1" "$output"
