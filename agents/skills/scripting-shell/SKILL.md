---
name: scripting-shell
description: Write portable POSIX shell scripts with GNU-style CLIs that run unchanged on macOS, Debian, RHEL, and Git Bash (MSYS2) on Windows.
---

# Shell Script Skill

## Purpose
Write robust shell scripts with GNU-style CLIs that run unchanged on
macOS, Debian/Ubuntu, RHEL/Fedora, and Git Bash on Windows. Default to
POSIX `sh`; it is the only shell language with the same meaning on all of them.

## Workflow
1. First, ask clarifying questions to fully specify the desired features
2. Next, confirm the full CLI signature `-h|--help` with the user and iterate
3. Once confirmed, proceed with script implementation
4. Lastly, verify all completion criteria are satisfied

## Shell Environments
| Environment | `/bin/sh` is | `bash` version | Userland | `uname -s` |
|-------------|--------------|----------------|----------|------------|
| macOS | bash 3.2 in POSIX mode | 3.2 (frozen, GPLv2) | BSD | `Darwin` |
| Debian/Ubuntu | dash | 5.x | GNU | `Linux` |
| RHEL/Fedora | bash in POSIX mode | 4.4 (RHEL 8), 5.x (RHEL 9+) | GNU | `Linux` |
| Git Bash (Windows) | bash 5.x (MSYS2 build) | 5.x | GNU subset (MSYS2) | `MINGW64_NT-*` |
| MSYS2 / Cygwin | bash | 5.x | GNU (MSYS2/Cygwin) | `MSYS_NT-*` / `CYGWIN_NT-*` |

The interactive login shell (zsh on macOS, bash on Linux) does not matter:
the shebang decides which shell runs the script.

### macOS
- `/bin/sh` runs bash 3.2 in POSIX mode, so some bashisms work under
  `#!/bin/sh` here and then fail on Debian
- `/bin/bash` is 3.2 forever (Apple will not ship GPLv3); a newer bash
  from Homebrew may come first in `PATH` for `env bash`, but do not count on it
- Tools are BSD: `sed`, `date`, `stat`, `find`, `xargs`, `awk`, `grep`,
  `base64` take different options from GNU (see the table below)
- APFS is case-insensitive by default; `README` and `readme` are the same file

### Debian/Ubuntu
- `/bin/sh` is dash: small, fast, strict POSIX. Most bashisms fail outright
  (`[[`, arrays, `function`, `source`, `$'..'`, `{a..b}`); pipefail is
  missing in dash 0.5.12 and earlier
- `awk` is `mawk`, not gawk, on many installs
- Minimal images (containers) may lack `curl`, `less`, `file`, and `ps` (procps)

### RHEL/Fedora
- `/bin/sh` is bash in POSIX mode, so bashisms under `#!/bin/sh` mostly *work*
  here and hide portability bugs; test on dash before trusting a RHEL run
- RHEL 8 has bash 4.4, so some bash 5 features (`$EPOCHSECONDS`,
  `${var@U}`, `wait -p`) are also out
- Minimal and UBI images may lack `which`, `hostname`, `tar`, `diff`, `procps-ng`

### Git Bash (Git for Windows) and MSYS2
Git Bash is a trimmed MSYS2: bash 5.x plus GNU coreutils, `sed`, `gawk`,
`grep`, `find`, compiled against the MSYS2 POSIX emulation layer (derived
from Cygwin). `sh` runs bash. The syntax is the most permissive of all
targets; the trouble comes from Windows underneath it:
- **Line endings:** with `core.autocrlf=true`, scripts check out with CRLF
  and fail with `$'\r': command not found`. Pin LF in `.gitattributes`
  (`*.sh text eol=lf`, plus each extensionless script by name)
- **Paths:** POSIX paths are `/c/Users/me`, Windows paths `C:\Users\me`.
  Convert with `cygpath -u` / `cygpath -w` only when talking to native
  Windows programs; quote everything, since paths often contain spaces
  (`Program Files`)
- **Argument conversion:** when MSYS runs a native `.exe`, it rewrites
  arguments that look like POSIX paths (`/foo` becomes `C:/Program Files/Git/foo`).
  This breaks options like `/v` or `--prefix=/app` passed to Windows tools or `docker`.
  Disable per command with `MSYS_NO_PATHCONV=1` (Git Bash) or
  `MSYS2_ARG_CONV_EXCL='*'` (MSYS2)
- **Executable bit:** Windows does not store it. `chmod +x` is mostly a no-op;
  record it in git with `git update-index --chmod=+x script`. The shebang
  works inside Git Bash; from `cmd` or PowerShell run `bash script`
- **Missing tools:** Git Bash leaves out much of MSYS2 (e.g. `make`, `rsync`,
  `zip`, `man`, `jq`); check with `command -v`
- **Shadowed commands:** Windows has its own `find.exe`, `sort.exe`, `timeout.exe`.
  Git Bash puts `/usr/bin` first, but a script started with a different `PATH`
  can pick up the Windows one
- **Processes and signals:** `fork` is emulated and slow, so prefer one `awk`
  or `sed` over loops that spawn a command per line. `ps`, `kill`, and `/proc`
  only see MSYS processes; interactive native console programs may need `winpty`
- **Symlinks:** `ln -s` copies files unless symlinks are enabled
  (Developer Mode and `MSYS=winsymlinks:nativestrict`); do not rely on them
- **Filesystem:** NTFS is case-insensitive; reserved names (`CON`, `NUL`, `AUX`)
  and `:` `*` `?` `"` `<` `>` `|` cannot appear in file names
- **Environment:** `$HOME` is usually `/c/Users/<name>`; `/tmp` maps to the
  Windows temp folder; `$USER` may be unset (use `${USER:-$USERNAME}`)
- WSL is a real Linux distribution; treat it as Debian/Ubuntu, except for
  files under `/mnt/c` (Windows permissions, slow, case-insensitive)

### Write for the Intersection
Dash sets the syntax limit, macOS sets the tool-option limit (BSD) and the
bash version limit (3.2), and Git Bash sets the filesystem and process
limits. A script that keeps to all four runs everywhere.

## Script Template
```sh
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
```

## Best Practices

### Shell Choice
- Use `#!/bin/sh` and POSIX syntax by default
- Use `#!/usr/bin/env bash` only when bash features are truly needed
  (e.g. arrays); then target **bash 3.2**: no `declare -A`, `mapfile`/`readarray`,
  `${var,,}`/`${var^^}`, `&>>`, `|&`, `coproc`, `wait -n`, or `${arr[-1]}`
- Never use `#!/bin/bash` or `#!/usr/bin/bash` (path differs on some systems)
- Use `set -eu`; enable pipefail only where supported:
  `(set -o pipefail) 2>/dev/null && set -o pipefail`
  and never depend on it for correctness (dash may lack it)
- Do not rely on `set -e` inside functions called from `if`, `&&`, `||`, or `!`;
  check status explicitly where it matters

### POSIX Syntax (avoid bashisms)
| Avoid | Use |
|-------|-----|
| `[[ ... ]]`, `==` | `[ ... ]`, `=`; `case` for patterns/globs |
| `echo -e`, `echo -n`, `echo "$var"` | `printf '%s\n' "$var"` |
| `source file` | `. ./file` |
| `function foo {` | `foo() {` (snake_case) |
| `(( i++ ))`, `let` | `i=$((i + 1))` |
| `{1..10}`, `for ((...))` | `i=1; while [ "$i" -le 10 ]; do ...; i=$((i + 1)); done` |
| `<<<`, `<(...)` | `printf '%s\n' "$x" \| cmd`, temp files, or here-docs |
| `$'\t'`, `$"..."` | `tab=$(printf '\t')` |
| arrays | `"$@"` via `set -- a b c`, or newline-delimited strings |
| `${var:0:3}`, `${var/a/b}` | `${var#..}`, `${var%..}`, or `cut`/`sed` |
| `read -a`, `read -p`, `read -s` | `read -r var`; `printf` prompt; `stty -echo` |
| `&>file` | `>file 2>&1` |
| `$RANDOM`, `$EUID`, `$BASH_SOURCE` | `od`/`awk` for randomness, `id -u`, `$0` |
| `which` | `command -v` |
| `trap ... ERR`, `SIGINT` | `trap ... EXIT INT TERM` (no `SIG` prefix) |

- `local` is not POSIX but works in dash, bash, ksh, and busybox; acceptable
- Always quote expansions: `"$var"`, `"$@"`, `"$(cmd)"`; use `${var}` only
  when needed for disambiguation
- Prefer `$(cmd)` over backticks
- Use `read -r` and set `IFS=` when reading lines verbatim
- `printf` format strings are literal; pass data only as arguments

### Option Parsing
- Never use `getopt(1)`: macOS ships BSD `getopt` without long options
- Parse with a `while`/`case` loop (template above) to support both short
  and long flags, `--opt=value`, and `--`
- `getopts` is acceptable when only short options are required
- Do not support bundled short flags (`-qv`) unless requested

### Portable External Commands
Use only POSIX-specified options. GNU-only flags are the most common cause
of breakage on macOS.

| GNU-only (avoid) | Portable alternative |
|------------------|----------------------|
| `sed -i` | `sed ... "$f" >"$tmp" && mv "$tmp" "$f"` |
| `\+`, `\?`, `\|`, `\s`, `\w` in BRE | `sed -E` / `grep -E` with `[[:space:]]`, `[[:alnum:]_]` |
| `grep -P`, `grep -o` with PCRE | `grep -E`; `sed`/`awk` for extraction |
| `readlink -f`, `realpath` | `cd -P -- "$(dirname -- "$p")" && pwd -P` |
| `date -d`, `date +%N`, `date -I` | `date -u '+%Y-%m-%dT%H:%M:%SZ'`; epoch via `date +%s` |
| `stat -c` / `stat -f` | `ls -ld`, `wc -c <file`, or `find -newer` |
| `find -printf`, `-maxdepth`* | `find ... -exec ... {} +`; `-prune` |
| `xargs -r`, `-d`, `-0`* | `find ... -exec cmd {} +` |
| `mktemp` without template | `mktemp "${TMPDIR:-/tmp}/prog.XXXXXX"`, `mktemp -d ...` |
| `sort -V`, `sort -h` | `sort -t. -k1,1n -k2,2n -k3,3n` |
| `head -n -N` | `sed '$d'` (drop last line), `awk` |
| `cp --parents`, `cp -t`, `mv -t` | `mkdir -p` then `cp -R` / `mv` |
| `base64 -w0` | `base64 \| tr -d '\n'` |
| `sha256sum` alone | `sha256sum` if `command -v` finds it, else `shasum -a 256` |
| `timeout`, `tac`, `nproc`, `ip`, `ss` | avoid, or detect with `command -v` and fall back |
| gawk extensions (`gensub`, `asort`, `systime`) | POSIX awk only (Debian ships `mawk`, macOS BSD awk) |
| `ps -ef --forest`, `ps aux` columns | `ps -o pid= -o comm=` |

\* Widely available but not POSIX; acceptable when the script checks
behavior on all three platforms.

- Detect a platform only when unavoidable:
  `case $(uname -s) in Darwin) ...;; Linux) ...;; MINGW*|MSYS*|CYGWIN*) ...;; esac`
- Prefer feature detection (`command -v`, test a flag) over OS detection
- Set `LC_ALL=C` for `sort`, `tr`, `grep` ranges, and byte-oriented processing
- Do not assume GNU coreutils (`g`-prefixed tools from Homebrew) are present

### Robustness
- Check required external commands up front with `need cmd1 cmd2`
- Create temp files with `mktemp` and remove them in `trap 'rm -f "$tmp"' EXIT`;
  also `trap 'exit 130' INT` and `trap 'exit 143' TERM` so EXIT runs
- Use `--` before untrusted paths (`rm -- "$f"`) and glob as `./*`, not `*`
- Write diagnostics to stderr prefixed with `$PROG:`; keep data on stdout
- Exit codes: `0` success, `1` failure, `2` usage error; document others
- Treat `-` as stdin/stdout where file arguments are accepted
- Respect `NO_COLOR`; emit color only when `[ -t 1 ]`
- Do not assume paths: no `/proc`, `/usr/local` on Linux, `/opt/homebrew`,
  or GNU locations; resolve via `command -v`
- Use LF line endings, pinned in `.gitattributes` for Windows checkouts
- Name installed commands without a `.sh` suffix
- Keep file names portable: no case-only differences, no `:` or other
  characters Windows rejects

### Style
- Provide an intuitive CLI consistent with GNU tools (`-h|--help`, `-v|--version`)
- Document usage in a `usage()` function that prints via a here-doc
- Keep logic in small snake_case functions; call `main "$@"` last
- Promote brevity and clarity with fewer, more concise lines

## Completion Criteria
- `-h|--help` matches the user specification for the tool
- Marked executable with `chmod +x`
- Passes `shellcheck` (or `uvx --from shellcheck-py shellcheck`) clean;
  the `#!/bin/sh` shebang makes it enforce POSIX (use `-s sh` otherwise)
- `checkbashisms` (from Debian `devscripts`) is clean when available
- Runs correctly under `dash` and `bash --posix` (and bash 3.2 or
  macOS `/bin/sh` when available), exercising every option
- Contains no CRLF (`grep -c "$(printf '\r')" script` prints `0`)
- Passes no POSIX-looking arguments to native Windows programs without
  `MSYS_NO_PATHCONV=1`, if it may run under Git Bash
- Uses no GNU-only options from the table above, or guards them
