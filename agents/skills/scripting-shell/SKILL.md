---
name: scripting-shell
description: Write new, or assess existing, portable POSIX shell scripts with GNU-style CLIs that run unchanged on Linux (Debian, RHEL) and macOS.
---

# Shell Script Skill

## Purpose
Write new shell scripts, or assess existing ones, so they run unchanged on
Debian/Ubuntu, RHEL/Fedora, and macOS with a GNU-style CLI. Default to POSIX
`sh`; it is the only shell language with the same meaning on all of them.

## Workflow: Writing a Script
1. Ask clarifying questions to fully specify the desired features
2. Confirm the full CLI signature `-h|--help` with the user and iterate
3. Copy `assets/template.sh` and adapt it
4. Verify all completion criteria are satisfied

## Workflow: Assessing a Script
1. Read the script; note its shebang, how it is run (executed, sourced,
   installed), and which platforms it must support
2. Run static checks:
   - `shellcheck script` (also `shellcheck -s sh script` for a bash script,
     to see what blocks a move to POSIX `sh`)
   - `checkbashisms script` when available
   - `dash -n script` and `bash -n script` for syntax
3. Review it against the Best Practices below: bashisms, bash > 3.2
   features, `getopt`, GNU-only options, quoting, temp files, traps,
   error handling, and the CLI conventions in `assets/template.sh`
4. Run it under `dash` and `bash --posix` with representative arguments
   only if it is safe; ask first if it changes files or system state
5. Report findings (format below); change the script only when asked,
   keep its behavior, and re-run the checks afterwards

### Assessment Report
Group findings by severity, most severe first. For each, give the line,
the problem, the platforms affected, and the fix.
- **Breaks:** fails or misbehaves on a target platform
- **Risky:** works today but is fragile (unquoted expansions, unchecked
  errors, missing cleanup, locale or path assumptions)
- **Style:** deviates from the conventions here without breaking anything

End with the platforms the script runs on as-is, and whether it should
stay bash or can move to POSIX `sh`.

## Shell Environments
| OS            | `/bin/sh` | `bash` | Tools | `uname -s` |
|---------------|-----------|--------|-------|------------|
| macOS         | bash 3.2  | 3.2    | BSD   | `Darwin`   |
| Debian/Ubuntu | dash      | 5.x    | GNU   | `Linux`    |
| RHEL/Fedora   | bash      | 4.4+   | GNU   | `Linux`    |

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

### Write for the Intersection
Dash sets the syntax limit; macOS sets the tool-option limit (BSD) and the
bash version limit (3.2). A script that keeps to both runs on all three.

## Assets
- `assets/template.sh`: POSIX `sh` script skeleton. Shows the `usage()`
  here-doc, `die`/`usage_error`/`need` helpers, short and long option
  parsing with `--opt=value` and `--`, exit codes `0`/`1`/`2`, and a
  `main "$@"` entry point. Use it as the starting point for new scripts
  and as the reference for CLI conventions when assessing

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
| Bashism                      | POSIX                             |
|------------------------------|-----------------------------------|
| `[[ ]]`, `==`                | `[ ]`, `=`, `case`                |
| `echo -e`, `-n`, `echo "$v"` | `printf '%s\n' "$v"`              |
| `source f`                   | `. ./f`                           |
| `function f {`               | `f() {`                           |
| `((i++))`, `let`             | `i=$((i + 1))`                    |
| `{1..9}`, `for ((;;))`       | `while` with a counter            |
| `<<<`, `<(cmd)`              | pipe, here-doc, temp file         |
| `$'\t'`                      | `$(printf '\t')`                  |
| arrays                       | `set -- a b c`, `"$@"`            |
| `${v:0:3}`, `${v/a/b}`       | `${v#..}`, `${v%..}`, `sed`       |
| `read -a`, `-p`, `-s`        | `read -r`, `printf`, `stty -echo` |
| `&>f`                        | `>f 2>&1`                         |
| `$RANDOM`                    | `awk` `rand()`                    |
| `$EUID`                      | `id -u`                           |
| `$BASH_SOURCE`               | `$0`                              |
| `which`                      | `command -v`                      |
| `trap ERR`, `SIGINT`         | `trap EXIT`, `INT`                |

- `local` is not POSIX but works in dash, bash, ksh, and busybox; acceptable
- Always quote expansions: `"$var"`, `"$@"`, `"$(cmd)"`; use `${var}` only
  when needed for disambiguation
- Prefer `$(cmd)` over backticks
- Use `read -r` and set `IFS=` when reading lines verbatim
- `printf` format strings are literal; pass data only as arguments

### Option Parsing
- Never use `getopt(1)`: macOS ships BSD `getopt` without long options
- Parse with a `while`/`case` loop (see `assets/template.sh`) to support both short
  and long flags, `--opt=value`, and `--`
- `getopts` is acceptable when only short options are required
- Do not support bundled short flags (`-qv`) unless requested

### Portable External Commands
Use only POSIX-specified options. GNU-only flags are the most common cause
of breakage on macOS.

| GNU-only                   | Portable                            |
|----------------------------|-------------------------------------|
| `sed -i`                   | `sed ... >"$tmp" && mv`             |
| BRE `\+`, `\?`, `\s`, `\w` | `-E`, `[[:space:]]`                 |
| `grep -P`                  | `grep -E`, `sed`, `awk`             |
| `readlink -f`, `realpath`  | `cd -P` and `pwd -P`                |
| `date -d`, `+%N`, `-I`     | `date -u +%Y-%m-%dT%H:%M:%SZ`       |
| `stat -c`, `stat -f`       | `ls -ld`, `wc -c`, `find -newer`    |
| `find -printf`             | `find -exec ... {} +`               |
| `find -maxdepth`*          | `-prune`                            |
| `xargs -r`, `-d`, `-0`*    | `find -exec ... {} +`               |
| `mktemp` (no template)     | `mktemp "${TMPDIR:-/tmp}/p.XXXXXX"` |
| `sort -V`, `-h`            | `sort -t. -k1,1n -k2,2n`            |
| `head -n -1`               | `sed '$d'`                          |
| `cp --parents`, `-t`       | `mkdir -p`, then `cp -R`            |
| `base64 -w0`               | `base64 \| tr -d '\n'`              |
| `sha256sum`                | fall back to `shasum -a 256`        |
| `timeout`, `tac`, `nproc`  | `command -v`, then fall back        |
| gawk `gensub`, `asort`     | POSIX awk                           |
| `ps aux`, `--forest`       | `ps -o pid= -o comm=`               |

\* Widely available but not POSIX; acceptable when the script checks
behavior on all three platforms.

- Detect a platform only when unavoidable:
  `case $(uname -s) in Darwin) ...;; Linux) ...;; esac`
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
- Name installed commands without a `.sh` suffix
- Avoid file names that differ only by case (macOS is case-insensitive)

### Style
- Provide an intuitive CLI consistent with GNU tools (`-h|--help`, `-v|--version`)
- Document usage in a `usage()` function that prints via a here-doc
- Keep logic in small snake_case functions; call `main "$@"` last
- Promote brevity and clarity with fewer, more concise lines

## Completion Criteria
Required for new scripts; the checklist for assessments.
- `-h|--help` matches the user specification for the tool
- Marked executable with `chmod +x`
- Passes `shellcheck` (or `uvx --from shellcheck-py shellcheck`) clean;
  the `#!/bin/sh` shebang makes it enforce POSIX (use `-s sh` otherwise)
- `checkbashisms` (from Debian `devscripts`) is clean when available
- Runs correctly under `dash` and `bash --posix` (and bash 3.2 or
  macOS `/bin/sh` when available), exercising every option
- Uses no GNU-only options from the table above, or guards them
