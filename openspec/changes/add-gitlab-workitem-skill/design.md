# Design

## Context

See proposal.md for motivation and specs/gitlab-workitem/* for required
behavior. Constraints that shape the approach:

- Skills live in `agents/skills/<name>/` and are installed by `setup.sh`
  (`dotinstall "agents"`). Helper scripts follow the repo's
  `scripting-python` skill: a single `uv` script with a PEP 723 header and
  Click.
- `agents/AGENTS.md` requires TDD, small functions, and clear errors.
- The user's global git config sets `commit.gpgsign=true`, `pull.rebase=true`,
  and `core.editor=vim`; none of it may affect `wi`.
- Available tools: `python3`, `uv`, `git`, `pass`. 

## Goals / Non-Goals

**Goals:**
- Reuse git's merge, rebase, and diff machinery instead of reimplementing
  them, and keep git completely hidden behind `wi`.
- Isolate all GraphQL access behind one small transport seam so every
  command is testable offline.
- Keep `wi` a single file with stdlib-only runtime code besides Click.

**Non-Goals:**
- A git remote helper (`git-remote-*`); users never run git directly.
- Exposing history, commit messages, or multiple pending commits.
- Atomic compare-and-swap on push (GitLab offers no conditional update).

## Decisions

### D1. One hidden git repository per work item

```
$XDG_DATA_HOME/gitlab-workitem/<host>/<path>/<#|&><iid>/
+-- .git/
+-- title            one line
+-- description.md
```

| Spec concept         | Git representation                                   |
|----------------------|------------------------------------------------------|
| last fetched state   | `refs/remotes/gitlab/main`                           |
| pending change       | `main` = `gitlab/main` + at most one commit          |
| uncommitted edits    | working tree                                         |
| base of pending      | `git merge-base main gitlab/main`                    |
| remote `updatedAt`   | `Updated-At:` trailer on each `gitlab/main` commit   |
| GitLab global ID     | repo-local config `wi.id`                            |
| rebasing             | `.git/rebase-merge` exists                           |

Title and description are separate files so git merges them independently:
a title edit can never conflict with a description edit (spec: rebase title
conflict / clean rebase).

*Alternatives:* plain snapshot files (`base.md`, `HEAD.md`, ...) with
`difflib` and `git merge-file` — more code for status, rebase, abort, and
undo. One shared repo with a branch per item — needs worktrees and branch
juggling. A git remote helper — fiddly protocol, poor error reporting.

### D2. Git isolation through one `git()` helper

Every git invocation goes through a single function that builds the
environment from scratch (nothing inherited from `os.environ` except `PATH`):

```
LC_ALL=C  GIT_CONFIG_GLOBAL=/dev/null  GIT_CONFIG_NOSYSTEM=1
GIT_EDITOR=true  GIT_SEQUENCE_EDITOR=true  GIT_PAGER=cat
GIT_TERMINAL_PROMPT=0  GIT_AUTHOR_*/GIT_COMMITTER_* (per commit)
argv: git -C <item dir> ...
```

Repos are created with `git init --template= -b main` and repo-local config:
`core.hooksPath=/dev/null`, `core.excludesFile=/dev/null`,
`core.attributesFile=/dev/null`, `core.autocrlf=false`,
`core.fsmonitor=false`, `merge.conflictStyle=zdiff3`, `commit.gpgsign=false`.
The excludes/attributes overrides matter because git reads
`$XDG_CONFIG_HOME/git/{ignore,attributes}` even with no config file.
`wi` checks `git --version >= 2.35` (needed for `GIT_CONFIG_GLOBAL` and
`zdiff3`) before any command.

### D3. Identities

- Fetch and post-push snapshot commits: `GitLab <noreply@<host>>`, author
  date = GitLab `updatedAt`.
- Local commits: `wi <wi@localhost>`, fixed message `pending change`.

### D4. Document format and normalization

`wi show` renders `title + "\n\n" + description` (title only when the
description is empty). Parsing treats every line before the first blank
line as the *title region*; outside a rebase it must be exactly one
non-empty line, otherwise the document is rejected.
During a rebase the title region may contain a conflict block; `wi commit`
then rejects it until it is one line without markers.

Normalization, applied identically to fetched values and edited documents
before they are written to the tree:
- CRLF → LF; title stripped of surrounding whitespace.
- Description: trailing newlines stripped, then the file gets exactly one
  trailing newline (empty description → empty file).
- `null` description ↔ empty file.

Because both sides normalize the same way, a fresh fetch is always clean and
an editor's added trailing newline never shows as a change. Push compares
normalized trees and sends only fields whose files differ, so untouched
fields are never sent and stay byte-for-byte unchanged in GitLab (spec:
lossless round trip). An edited description is sent in normalized form.

### D5. Command mapping

| wi                 | git (via D2)                                                        |
|--------------------|---------------------------------------------------------------------|
| `fetch` (new)      | init repo, snapshot commit (D6), `checkout -B main gitlab/main`, select |
| `fetch` (existing) | snapshot commit; if clean and `main == old gitlab/main`: `merge --ff-only` |
| `show`             | read `title`, `description.md`                                      |
| `edit`             | validate, normalize, write files                                    |
| `diff`             | `diff --no-prefix` (work tree vs `main`)                            |
| `diff --staged`    | `diff --no-prefix gitlab/main main`                                 |
| `commit`           | `diff --check` for markers; `add -A`; `commit`, or `commit --amend` if `main != gitlab/main`; if tree == `gitlab/main` tree: `reset --soft gitlab/main` |
| `commit` (rebasing)| marker check; `add -A`; `rebase --continue`, or `rebase --skip` if index == HEAD |
| `rebase`           | refuse if dirty; `rebase --empty=drop gitlab/main`                  |
| `rebase --abort`   | `rebase --abort`                                                    |
| `reset`            | `rebase --abort` if rebasing; `reset --hard gitlab/main`; `clean -fd` |
| `status` / `list`  | `rev-list --left-right --count main...gitlab/main`, `status --porcelain`, rebase dir |
| `drop`             | remove item directory; clear selection if current                   |

Diff output is post-processed only to label paths as `title` and
`description` (spec: field labels).

### D6. Snapshot commits via plumbing

Fetch never touches the working tree or index:
`hash-object -w` (both files) → `mktree` → `commit-tree -p <gitlab/main>`
with message `fetch\n\nUpdated-At: <ts>` → `update-ref
refs/remotes/gitlab/main`. When the resulting tree equals the current
`gitlab/main` tree and only `updatedAt` moved, a commit is still recorded
so the push precondition sees the new timestamp; such commits rebase
trivially.

### D7. Push algorithm

```
1. ref required; item local                    else error
2. not rebasing, worktree clean, main != gitlab/main
3. merge-base --is-ancestor gitlab/main main   else "wi rebase"
4. query updatedAt; == trailer on gitlab/main  else "wi fetch && wi rebase"
5. fields = diff --name-only gitlab/main main
6. workItemUpdate(id, title?, descriptionWidget{description}?)
7. snapshot commit from the mutation response with parent = main,
   update gitlab/main  -> main is an ancestor, item clean
```

The window between steps 4 and 6 is an accepted race (see Risks).

### D8. GraphQL transport seam

```
cli (Click) --> commands --> GitLab client --> Transport.execute(query, vars) -> dict
                                     ^
                    real: urllib POST https://<host>/api/graphql
                          Authorization: Bearer <token from pass>
                    test: FakeGitLab (in-memory items, records mutations)
```

The client owns the two operations (`get_item`, `update_item`) and maps
GraphQL errors to user-facing errors (not found, unauthorized, rejected).
Fetch reads via `namespace(fullPath:) { workItem(iid:) { id title updatedAt
widgets { ... on WorkItemWidgetDescription { description } } } }`, which
serves both project- and group-level items. The transport is chosen by a
factory passed through Click's context object so tests inject the fake.
Tokens live only in memory.

### D9. Settings and state files

- `$XDG_CONFIG_HOME/gitlab-workitem/settings.json`:
  `{"default_host": "...", "hosts": {"<host>": {"pass": "<entry>"}}}`.
  Token = first line of `pass show <entry>`.
- `$XDG_STATE_HOME/gitlab-workitem/current`: one line, the canonical item
  key `<host>/<path><#|&><iid>`, written atomically (temp file + rename).

### D10. Packaging and installation

```
agents/skills/gitlab-workitem/
+-- SKILL.md
+-- README.md            setup, usage, design notes, limitations
+-- wi                   executable uv script (PEP 723: click)
+-- tests/
    +-- conftest.py      tmp XDG dirs, hostile ~/.gitconfig, FakeGitLab, wi loader
    +-- test_*.py
```

`setup.sh` adds a symlink `~/.local/bin/wi -> ~/.agents/skills/gitlab-workitem/wi`
(and removes it on `-u`) so the user can run `wi` directly; the agent may
call it by either path.

### D11. Testing strategy

- Real git in per-test temporary directories, with `HOME` and all `XDG_*`
  variables pointing into `tmp_path`.
- A deliberately hostile fake `~/.gitconfig` (`commit.gpgsign=true`,
  `gpg.program=false`, hooks path with a failing hook) proves isolation.
- GraphQL is never contacted: tests inject `FakeGitLab` through the
  transport seam and also simulate concurrent remote edits by mutating it
  between commands.
- CLI-level tests use Click's `CliRunner`; pure functions (reference
  parsing, normalization, document parsing) get direct unit tests.
- `wi` has no `.py` suffix, so tests load it with
  `importlib.machinery.SourceFileLoader`.
- Run: `uv run --with pytest --with click pytest agents/skills/gitlab-workitem/tests`.

## Risks / Trade-offs

- [Race between the `updatedAt` check and the mutation] → Accepted for a
  single-user tool; documented in README. The window is one HTTP round trip.
- [Non-content updates (labels, comments) bump `updatedAt` and force a
  rebase] → Strict by design; the rebase is trivially clean.
- [GraphQL schema differences across GitLab versions/tiers, especially
  group-level work items] → All queries confined to the client (D8); verify
  against each configured host before relying on epics.
- [Description normalization changes trailing whitespace of edited
  descriptions] → Only applied to fields the user actually changed.
- [Git plumbing edge cases in rebase (`--continue` with no changes)] →
  Handled explicitly (D5) and covered by tests.
- [Large single-file script] → Keep functions small and grouped by layer;
  split only if it becomes hard to test.

## Migration Plan

New, additive tool. Install by re-running `setup.sh`; roll back with
`setup.sh -u` or by deleting `agents/skills/gitlab-workitem/` and
`~/.local/bin/wi`. Local state under XDG directories can be removed freely
once nothing is pending.

## Open Questions

- Does every configured host expose `Namespace.workItem(iid:)`? If not, the
  client falls back to `project(fullPath:)`/`group(fullPath:)` `workItems(iid:)`
  — a change contained in D8.
- Exact URL path shapes accepted beyond `/-/work_items/`, `/-/issues/`, and
  `/groups/<g>/-/epics/` (e.g. `/-/epics/` without `groups/`) can be added
  as test cases when encountered.
