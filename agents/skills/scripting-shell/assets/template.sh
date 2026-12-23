#!/bin/sh
# greet - print a greeting.
set -eu

PROG=${0##*/}
VERSION=1.0.0

usage() {
  cat <<USAGE
Usage: $PROG [OPTION]... NAME
Print a greeting for NAME.

  -o, --output FILE  write to FILE instead of stdout
  -q, --quiet        suppress non-error output
  -h, --help         display this help and exit
  -v, --version      output version information and exit
USAGE
}

die() { printf '%s: %s\n' "$PROG" "$*" >&2; exit 1; }
usage_error() { printf '%s: %s\n' "$PROG" "$*" >&2; printf "Try '%s --help'.\n" "$PROG" >&2; exit 2; }
need() { for c; do command -v "$c" >/dev/null 2>&1 || die "missing required command: $c"; done; }

main() {
  output=- quiet=0
  while [ $# -gt 0 ]; do
    case $1 in
      -o|--output) [ $# -ge 2 ] || usage_error "option '$1' requires an argument"
        output=$2; shift ;;
      --output=*) output=${1#*=} ;;
      -q|--quiet) quiet=1 ;;
      -h|--help) usage; exit 0 ;;
      -v|--version) printf '%s %s\n' "$PROG" "$VERSION"; exit 0 ;;
      --) shift; break ;;
      -?*) usage_error "unrecognized option '$1'" ;;
      *) break ;;
    esac
    shift
  done
  [ $# -eq 1 ] || usage_error "expected exactly one NAME"
  name=$1

  [ "$quiet" -eq 1 ] && return 0
  if [ "$output" = - ]; then
    printf 'Hello, %s!\n' "$name"
  else
    printf 'Hello, %s!\n' "$name" >"$output" || die "cannot write '$output'"
  fi
}

main "$@"
