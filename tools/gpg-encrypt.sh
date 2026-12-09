#!/usr/bin/env bash
# Encrypt FILE to ./FILE.<epoch>.enc (ASCII-armored) for the default recipient.
set -euo pipefail

readonly RECIPIENT="${GPG_RECIPIENT:-0x12813A70E33FDA8A}"

usage() {
  cat <<EOF2
Usage: ${0##*/} FILE

Encrypt FILE to ./FILE.<epoch>.enc for \$GPG_RECIPIENT (default ${RECIPIENT}).
EOF2
}

case "${1:-}" in
  -h|--help) usage; exit 0 ;;
  '') usage >&2; exit 1 ;;
esac

output="${PWD}/${1##*/}.$(date +%s).enc"
gpg --encrypt --armor --output "${output}" --recipient "${RECIPIENT}" "${1}"
echo "${1} => ${output}"
