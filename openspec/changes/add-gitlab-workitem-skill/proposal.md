# Proposal

## Why

Editing GitLab work items (issues, tasks, epics) today means the web UI: no
local editor, no review of pending changes, and no safe way for an agent to
draft content alongside the user. A git-like CLI plus an agent skill lets the
user and agent iterate on work item text locally, review a diff, and push
deliberately, with protection against overwriting concurrent remote edits.

## What Changes

- Add a new agent skill at `agents/skills/gitlab-workitem/` containing:
  - `SKILL.md`: agent workflow and guardrails for using the CLI.
  - `wi`: a self-contained `uv` + Click Python script exposing a git-like
    interface over the GitLab GraphQL API.
- Work items are referenced as `namespace/project#iid` (project-level),
  `group&iid` (group-level, e.g. epics), or a pasted GitLab web URL, with
  `-H/--host` to select among configured hosts.
- Scope is **update-only** for **title and description**; the CLI never
  creates work items.
- Local state for each work item is a hidden, fully isolated git repository;
  git is an internal implementation detail and every user verb is wrapped by
  `wi` (`fetch`, `list`, `switch`, `status`, `show`, `edit`, `diff`,
  `commit`, `rebase`, `reset`, `drop`, `push`).
- A "current item" is selected among local items; all verbs default to it
  except `push`, which always requires an explicit reference.
- Push is refused unless the local change is based on the latest remote
  state; the user must fetch and rebase. There is no force option.
- Per-host API tokens are read from `pass`, configured in
  `$XDG_CONFIG_HOME/gitlab-workitem/settings.json`.

## Capabilities

### New Capabilities

- `gitlab-workitem/item-references`: parsing work item references and web
  URLs, and resolving the target host.
- `gitlab-workitem/local-workspace`: on-disk layout, isolated git engine,
  local item inventory, and current-item selection (`list`, `switch`,
  `drop`).
- `gitlab-workitem/item-editing`: the working copy document and local change
  lifecycle (`show`, `edit`, `diff`, `commit`, `reset`, `status`).
- `gitlab-workitem/remote-sync`: host credentials and synchronization with
  GitLab (`fetch`, `rebase`, `push`) including the concurrency policy.
- `gitlab-workitem/agent-skill`: the `SKILL.md` contract governing how an
  agent uses `wi` on the user's behalf.

### Modified Capabilities

None.

## Impact

- New files under `agents/skills/gitlab-workitem/` (installed to
  `~/.agents/skills/` by `setup.sh` via the existing `agents` dotinstall).
- Runtime dependencies: `uv`, `git >= 2.35`, `pass`, network access to the
  configured GitLab hosts (GraphQL API).
- New user files: `$XDG_CONFIG_HOME/gitlab-workitem/settings.json`,
  `$XDG_DATA_HOME/gitlab-workitem/`, `$XDG_STATE_HOME/gitlab-workitem/`.
- Out of scope: creating work items, fields other than title and
  description, force push, comments/notes.
