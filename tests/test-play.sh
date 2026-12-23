#!/bin/sh
# Tests tools/play.sh offline: a fake uvx prints the arguments it receives.
# Usage: tests/test-play.sh

set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
# shellcheck source=tests/lib.sh
. "${ROOT}/tests/lib.sh"

# System directories only, so a uvx installed by the user is not found.
PATH="/usr/bin:/bin:/usr/sbin:/sbin"

FAKE_HOME="${SCRATCH}/home"
WORK="${SCRATCH}/work dir"
PLAYBOOKS="${ROOT}/playbook"
mkdir -p "$FAKE_HOME" "$WORK"
echo "---" >"${WORK}/my book.yml"
ln -s "${ROOT}/tools/play.sh" "${SCRATCH}/play"

make_command "${FAKE_HOME}/.local/bootstrap/uvx" <<'UVX'
#!/bin/sh
echo "cwd=$(pwd -P)"
echo "tmp=${TMPDIR:-}"
for arg in "$@"; do echo "[$arg]"; done
UVX

# Runs play from WORK through a symlink, as an installed command would be.
play() {
    (cd "$WORK" && env -u TMPDIR HOME="$FAKE_HOME" "${SCRATCH}/play" "$@" 2>&1)
}

# passes DESCRIPTION EXPECTED-ARGS PLAY-ARGS...: checks the arguments that
# reach uvx, and that it runs in playbook/.
passes() {
    desc="$1"
    expected="cwd=${PLAYBOOKS}
$2"
    shift 2
    check "$desc" equal "$expected" "$(play "$@" | grep -v '^tmp=')"
}

# exits DESCRIPTION STATUS MESSAGE PLAY-ARGS...: checks status and output.
exits() {
    name="$1" expected="$2" message="$3"
    shift 3
    out="$(play "$@")"
    status=$?
    check "${name}: exits ${expected}" equal "$expected" "$status"
    case "$out" in
        *"$message"*) check "${name}: message" true ;;
        *) check "${name}: message" equal "$message" "$out" ;;
    esac
}

RUN="[--from]
[ansible-core]
[ansible-playbook]"
BOOK="playbook-getpython.yml"

passes "runs a playbook by bare name" "${RUN}
[${PLAYBOOKS}/${BOOK}]" "$BOOK"
passes "prefers a file in the current directory" "${RUN}
[${WORK}/my book.yml]" "my book.yml"
passes "accepts options after the playbook" "${RUN}
[--check]
[${PLAYBOOKS}/${BOOK}]" "$BOOK" -c
passes "passes extra vars in order, unsplit" "${RUN}
[--check]
[-e]
[a=1 2]
[-e]
[b=*]
[-e]
[c=]
[${PLAYBOOKS}/${BOOK}]" -e "a=1 2" --check "$BOOK" --extra-vars "b=*" --extra-vars=c=
passes "treats arguments after -- as files" "${RUN}
[${WORK}/my book.yml]" -- "my book.yml"
passes "lints one playbook" "[ansible-lint]
[${PLAYBOOKS}/${BOOK}]" --lint "$BOOK"

lints_all() { play -l all | grep -xF "$1" >/dev/null; }
for file in "[ansible-lint]" "[${BOOK}]" "[tasks/fetch_package.yml]"; do
    check "lint all includes ${file}" lints_all "$file"
done

check "--tmp sets TMPDIR" equal "tmp=${FAKE_HOME}/.local/tmp" \
    "$(play -t "$BOOK" | grep '^tmp=')"
check "--tmp creates the directory" [ -d "${FAKE_HOME}/.local/tmp" ]

exits "--help" 0 "Usage: play" --help
exits "no arguments" 2 "Usage: play"
exits "two playbooks" 2 "Usage: play" a.yml b.yml
exits "unknown option" 2 "play: unrecognized option: --nope" --nope
exits "--extra-vars without a value" 2 "requires a VAR=VAL" "$BOOK" -e
exits "--lint with --check" 2 "mutually exclusive" -l -c "$BOOK"
exits "--bootstrap with a playbook" 2 "takes no playbook" -b "$BOOK"
exits "--bootstrap with --check" 2 "takes no playbook" -b -c
exits "missing playbook" 1 "play: file 'nope.yml' not found" nope.yml

# --bootstrap reaches the bootstrap script (which rejects this platform).
make_command "${SCRATCH}/bin/uname" <<'UNAME'
#!/bin/sh
echo Plan9
UNAME
real_path="$PATH"
PATH="${SCRATCH}/bin:${PATH}"
exits "--bootstrap runs the bootstrap" 1 "found Plan9" --bootstrap
PATH="$real_path"

# Without a bootstrap, uvx comes from PATH, then ~/.local/bin; without any,
# play says so.
mv "${FAKE_HOME}/.local/bootstrap/uvx" "${SCRATCH}/bin/uvx"
PATH="${SCRATCH}/bin:${PATH}"
passes "falls back to uvx on PATH" "${RUN}
[${PLAYBOOKS}/${BOOK}]" "$BOOK"
PATH="$real_path"
mkdir -p "${FAKE_HOME}/.local/bin"
mv "${SCRATCH}/bin/uvx" "${FAKE_HOME}/.local/bin/uvx"
passes "finds uvx in ~/.local/bin when it is not on PATH" "${RUN}
[${PLAYBOOKS}/${BOOK}]" "$BOOK"
rm "${FAKE_HOME}/.local/bin/uvx"
exits "no uvx" 1 "--bootstrap' first" "$BOOK"

finish
