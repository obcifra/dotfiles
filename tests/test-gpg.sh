#!/bin/sh
# Tests the arguments that tools/gpg-*.sh accept and pass to gpg. A fake gpg
# prints the arguments it receives, so no key is needed.
# Usage: tests/test-gpg.sh

set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
# shellcheck source=tests/lib.sh
. "${ROOT}/tests/lib.sh"

TOOLS="${ROOT}/tools"

make_command "${SCRATCH}/bin/gpg" <<'GPG'
#!/bin/sh
for arg in "$@"; do echo "[$arg]"; done
GPG
PATH="${SCRATCH}/bin:${PATH}"

for action in encrypt decrypt sign; do
  script="${TOOLS}/gpg-${action}.sh"
  fails "gpg-${action} without a file" 2 "expected exactly one FILE" "$script"
  fails "gpg-${action} with an empty name" 2 "expected exactly one FILE" \
    "$script" ""
  fails "gpg-${action} with two files" 2 "expected exactly one FILE" \
    "$script" a.1.enc b.1.enc

  run "$script" "a b.1.enc"
  check "gpg-${action}: exits 0" equal 0 "$status"
  check "gpg-${action}: passes the file after --" contains "$out" "[--]
[a b.1.enc]"
  run "$script" -- -x.1.enc
  check "gpg-${action} -- -x: passes the file after --" contains "$out" "[--]
[-x.1.enc]"
done

fails "gpg-decrypt with another name" 2 "not a FILE.<epoch>.enc name: a.txt" \
  "${TOOLS}/gpg-decrypt.sh" a.txt
run "${TOOLS}/gpg-decrypt.sh" "dir/a b.txt.123.enc"
check "gpg-decrypt: restores the name" contains "$out" "[--output]
[dir/a b.txt]"
run "${TOOLS}/gpg-encrypt.sh" "dir/a.txt"
check "gpg-encrypt: writes to the current directory" contains "$out" \
  "[${SCRATCH}/a.txt."

finish
