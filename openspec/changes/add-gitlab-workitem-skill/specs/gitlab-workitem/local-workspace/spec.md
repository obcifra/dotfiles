# Spec Delta

## Purpose

Defines where `wi` keeps local work item state, how that state is isolated
from the user's environment, and how the user lists, selects, and removes
local work items.

## ADDED Requirements

### Requirement: XDG locations
The CLI SHALL read settings from `$XDG_CONFIG_HOME/gitlab-workitem/`, store
local work items under `$XDG_DATA_HOME/gitlab-workitem/`, and store the
current-item selection under `$XDG_STATE_HOME/gitlab-workitem/`, using the
XDG default directories when the variables are unset.

#### Scenario: Unset XDG variables
- **WHEN** `XDG_DATA_HOME` is unset and the user fetches an item
- **THEN** the item is stored under `~/.local/share/gitlab-workitem/`

#### Scenario: Custom XDG variables
- **WHEN** `XDG_CONFIG_HOME`, `XDG_DATA_HOME`, and `XDG_STATE_HOME` point to custom directories
- **THEN** `wi` reads and writes only under those directories

### Requirement: One local copy per work item
Each local work item SHALL be stored in its own directory keyed by host,
namespace path, level, and iid, so that items with the same path and iid on
different hosts, or at project and group level, do not collide.

#### Scenario: Same reference on two hosts
- **WHEN** the user fetches `mygroup/myproject#42` from `gitlab.com` and from `gitlab.example.org`
- **THEN** two independent local items exist and edits to one do not affect the other

### Requirement: Isolation from user git configuration
The CLI SHALL produce identical behavior regardless of the user's global or
system git configuration, git environment variables, hooks, or global ignore
and attributes files.

#### Scenario: Commit signing enabled globally
- **WHEN** the user's global git configuration sets `commit.gpgsign=true`
- **THEN** `wi fetch` and `wi commit` complete without invoking GPG or prompting

#### Scenario: Git environment variables set
- **WHEN** `wi` is run with `GIT_DIR` or `GIT_INDEX_FILE` set in its environment
- **THEN** `wi` operates only on its own local item and leaves the referenced repository untouched

### Requirement: Git version check
The CLI SHALL fail with a clear error when the installed git is missing or
older than the minimum supported version.

#### Scenario: Old git
- **WHEN** the installed git is older than 2.35
- **THEN** every command fails with an error stating the installed and required git versions

### Requirement: Current item selection
The CLI SHALL maintain at most one current item chosen among local items.
Commands other than `fetch`, `switch`, `list`, and `push` SHALL act on the
current item when no reference is given.

#### Scenario: Command without reference
- **WHEN** `mygroup&7` is the current item and the user runs `wi diff`
- **THEN** the diff is shown for `mygroup&7`

#### Scenario: No current item
- **WHEN** no item is selected and the user runs `wi show`
- **THEN** the command fails with an error suggesting `wi switch` or `wi fetch`

### Requirement: Switching the current item
`wi switch <ref>` SHALL make an existing local item the current item and
SHALL fail for a reference with no local copy.

#### Scenario: Switch to local item
- **WHEN** the user runs `wi switch mygroup/myproject#42` and that item is local
- **THEN** it becomes the current item

#### Scenario: Switch to unknown item
- **WHEN** the user runs `wi switch mygroup/myproject#99` and that item is not local
- **THEN** the command fails with an error suggesting `wi fetch mygroup/myproject#99`

### Requirement: Listing local items
`wi list` SHALL list every local item with its host, canonical reference,
and sync state, marking the current item.

#### Scenario: List with current item
- **WHEN** three items are local and `mygroup&7` is current
- **THEN** `wi list` prints three lines and only the `mygroup&7` line is marked current

#### Scenario: Nothing local
- **WHEN** no items are local
- **THEN** `wi list` prints nothing and exits successfully

### Requirement: Dropping a local item
`wi drop [<ref>]` SHALL delete the local copy of an item, defaulting to the
current item, and SHALL clear the selection if the dropped item was
current. Dropping an item with uncommitted or unpushed changes SHALL require
confirmation, given interactively or with `-y/--yes`.

#### Scenario: Drop current item
- **WHEN** the user drops the current item, which has no local changes
- **THEN** its local copy is removed and no item is current

#### Scenario: Drop item with unpushed change
- **WHEN** the user drops an item that is ahead of GitLab
- **THEN** the command asks for confirmation and deletes nothing unless confirmed

#### Scenario: Non-interactive drop without confirmation
- **WHEN** stdin is not a terminal, the item has unpushed changes, and `--yes` is not given
- **THEN** the command fails and deletes nothing
