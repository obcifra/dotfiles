# Tasks

All implementation follows TDD: write the failing tests named in each task
first, then implement until they pass. Test command (referred to below as
"the test suite"):
`uv run --with pytest --with click pytest agents/skills/gitlab-workitem/tests`

## 1. Scaffolding

- [ ] 1.1 Create `agents/skills/gitlab-workitem/` with an executable `wi` uv script (PEP 723 header, Click, `-h/--help`, `-v/--version`, subcommand group with stub verbs) and verify `./wi --help` lists `fetch list switch status show edit diff commit rebase reset drop push`
- [ ] 1.2 Add `tests/conftest.py` with fixtures for a per-test `HOME` and `XDG_CONFIG_HOME`/`XDG_DATA_HOME`/`XDG_STATE_HOME` in `tmp_path`, a hostile `~/.gitconfig` (gpgsign on, `gpg.program=false`, failing hook), a `wi` module loader, and a `CliRunner` helper; verify the test suite runs and collects zero failing tests

## 2. Item references

- [ ] 2.1 Implement parsing of `path#iid` and `path&iid` (nested groups, invalid forms) and verify unit tests for every scenario in `specs/gitlab-workitem/item-references` "Project-level reference" and "Group-level reference" pass
- [ ] 2.2 Implement web URL parsing (`/-/work_items/`, `/-/issues/`, `/groups/<g>/-/epics/`, `/groups/<g>/-/work_items/`, unrecognized URLs) and verify the "Web URL reference" scenario tests pass
- [ ] 2.3 Implement settings loading (`settings.json`, missing/malformed errors with example document) and verify tests for the remote-sync "Host settings" scenarios pass
- [ ] 2.4 Implement host resolution precedence (URL, `-H`, unique local match, `default_host`), unconfigured-host and URL/option-conflict errors, ambiguous local matches, and canonical display; verify the "Host selection", "Matching references to local items", and "Canonical reference display" scenario tests pass

## 3. Isolated git engine and workspace

- [ ] 3.1 Implement the `git()` helper with a scratch environment and the git version check (D2) and verify tests show the hostile `~/.gitconfig` and `GIT_DIR`/`GIT_INDEX_FILE` in the caller environment have no effect, and that git < 2.35 (simulated) fails with the version error
- [ ] 3.2 Implement item directory layout and repo initialization (`--template=`, `-b main`, repo-local config, identities from D3) and verify tests for "XDG locations" and "One local copy per work item" pass, including unset-XDG defaults
- [ ] 3.3 Implement current-item state (atomic write, read, clear) plus `wi switch` and the "no current item" error, and verify the "Current item selection" and "Switching the current item" scenario tests pass

## 4. GitLab client and fetch

- [ ] 4.1 Implement the `Transport` seam, real urllib transport (Bearer token, `https://<host>/api/graphql`), token retrieval via `pass show` (first line, never logged), and an in-memory `FakeGitLab` for tests; verify tests for "Token retrieval" and "Remote endpoint" pass using a stubbed `pass` and recorded requests
- [ ] 4.2 Implement normalization and the document format (D4: render, parse, title region, validation) and verify unit tests for "Work item document format", "Document validation", and the CRLF / trailing-newline cases pass
- [ ] 4.3 Implement snapshot commits via plumbing with the `Updated-At` trailer (D6) and `wi fetch` for new items (create, select, not-found leaves nothing behind); verify the "Fetching a new item" and "Fresh fetch is clean" scenario tests pass against `FakeGitLab`
- [ ] 4.4 Implement `wi fetch` for existing items (fast-forward when clean, keep local work otherwise, up-to-date message) and verify the "Fetching an existing item" scenario tests pass

## 5. Local editing lifecycle

- [ ] 5.1 Implement `wi show` and `wi edit` from stdin/FILE and from `$VISUAL`/`$EDITOR`/`vi` (rejected text saved to a printed path); verify the "Editing in the user's editor" and "Non-interactive editing" scenario tests pass, using a scripted fake editor
- [ ] 5.2 Implement `wi diff` and `wi diff --staged` with field labels and verify the "Reviewing changes" scenario tests pass
- [ ] 5.3 Implement `wi commit` (single amended pending change, nothing-to-commit, revert-to-clean, conflict-marker refusal) and verify the "Committing a pending change" and "Refusing unresolved conflicts" scenario tests pass, including no GPG invocation under the hostile config
- [ ] 5.4 Implement `wi status` and `wi list` (states clean/modified/ahead/behind/diverged/rebasing, current marker, empty list) and verify the "Item status" and "Listing local items" scenario tests pass
- [ ] 5.5 Implement `wi reset` and `wi drop` (confirmation, `-y/--yes`, non-interactive refusal, selection cleared) and verify the "Discarding local changes" and "Dropping a local item" scenario tests pass

## 6. Rebase and push

- [ ] 6.1 Implement `wi rebase`, `wi rebase --abort`, and rebase completion through `wi commit` (`--continue`/`--skip`, `--empty=drop`); verify every "Rebasing a pending change" scenario test passes, with remote edits simulated in `FakeGitLab`
- [ ] 6.2 Implement push preconditions and the explicit-reference rule (D7 steps 1–4) and verify the "Explicit push target" and "Push preconditions" scenario tests pass and that `FakeGitLab` records no mutation in any refused case
- [ ] 6.3 Implement the push mutation with changed fields only and the post-push snapshot (D7 steps 5–7), mapping GitLab errors; verify the "Pushing a pending change" and "Lossless round trip" scenario tests pass

## 7. Skill, documentation, and installation

- [ ] 7.1 Write `SKILL.md` (front matter, triggers, prerequisites, settings format, reference forms, command set, agent rules: `wi` only, no interactive editor, approval gates, push-refusal handling) and verify each `specs/gitlab-workitem/agent-skill` requirement is addressed by a section of the file
- [ ] 7.2 Write `README.md` (setup, settings example, usage walkthrough, test command, design notes, limitations including the push race) and verify every command shown runs as written against a scratch setup using the test fixtures
- [ ] 7.3 Add the `~/.local/bin/wi` symlink install/uninstall to `setup.sh` and verify `./test.sh` passes and the symlink appears after install and is removed by `setup.sh -u`

## 8. Integration checks

- [ ] 8.1 Run an end-to-end CLI test (fetch → edit → diff → commit → concurrent remote edit → push refused → fetch → rebase conflict → resolve → commit → push) against `FakeGitLab` and verify it passes in the test suite
- [ ] 8.2 Run `uvx ruff check`, `uvx ruff format --check`, and `uvx mypy` on `wi` and verify all are clean
- [ ] 8.3 Manually fetch one real project-level item and one group-level item on each configured host (read-only) to confirm the GraphQL query shape, and record the result in README.md

## Workflow follow-up

- Verify the change against its artifacts, then archive it once the user has reviewed the implementation.
