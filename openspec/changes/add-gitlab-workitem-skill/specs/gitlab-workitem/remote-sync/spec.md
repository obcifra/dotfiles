# Spec Delta

## Purpose

Defines how `wi` authenticates to GitLab hosts and synchronizes work item
titles and descriptions with GitLab, including the policy that prevents
overwriting concurrent remote edits.

## ADDED Requirements

### Requirement: Host settings
The CLI SHALL read host configuration from
`$XDG_CONFIG_HOME/gitlab-workitem/settings.json`, which names a
`default_host` and maps each host name to the `pass` entry holding its API
token.

#### Scenario: Valid settings
- **WHEN** settings contain `{"default_host": "gitlab.com", "hosts": {"gitlab.com": {"pass": "gitlab/gitlab.com/api-token"}}}`
- **THEN** requests for `gitlab.com` use the token stored in that `pass` entry

#### Scenario: Missing settings file
- **WHEN** a command needs a host and the settings file does not exist
- **THEN** the command fails with an error showing the expected path and an example settings document

#### Scenario: Malformed settings
- **WHEN** the settings file is not valid JSON or lacks required keys
- **THEN** the command fails with an error naming the file and the problem

### Requirement: Token retrieval
The CLI SHALL obtain a host's API token from the first line of the output of
`pass show <entry>` and SHALL NOT write the token to disk, logs, or command
output.

#### Scenario: pass entry missing
- **WHEN** `pass show` fails for the configured entry
- **THEN** the command fails with an error naming the host and entry, without printing secret material

#### Scenario: Token rejected
- **WHEN** GitLab rejects the token as unauthorized
- **THEN** the command fails with an authentication error naming the host

### Requirement: Remote endpoint
The CLI SHALL communicate with each host only through its GraphQL API at
`https://<host>/api/graphql`.

#### Scenario: Request target
- **WHEN** the user fetches an item on `gitlab.example.org`
- **THEN** the request is sent to `https://gitlab.example.org/api/graphql`

### Requirement: Fetching a new item
`wi fetch <ref>` for an item with no local copy SHALL retrieve its title,
description, and last-updated time from GitLab, create the local copy, and
make it the current item. It SHALL NOT create work items in GitLab.

#### Scenario: First fetch
- **WHEN** the user runs `wi fetch mygroup/myproject#42` and it exists in GitLab
- **THEN** the item is local, clean, matches GitLab, and is the current item

#### Scenario: Item does not exist
- **WHEN** the user fetches a reference that does not exist or is not visible to the token
- **THEN** the command fails with a not-found error and no local copy or selection change is made

### Requirement: Fetching an existing item
`wi fetch [<ref>]` for a local item SHALL record the latest GitLab state
without changing the current-item selection. If the item has neither a
pending change nor uncommitted edits, it SHALL fast-forward the working copy
to the new GitLab state; otherwise it SHALL leave local edits untouched.

#### Scenario: Fast-forward clean item
- **WHEN** the item is clean and the title changed in GitLab
- **THEN** after `wi fetch` the item is clean and `wi show` shows the new title

#### Scenario: Remote changed while item has a pending change
- **WHEN** the item is ahead and the description changed in GitLab
- **THEN** after `wi fetch` the pending change is unchanged and `wi status` reports diverged

#### Scenario: Remote changed while item has uncommitted edits
- **WHEN** the item has uncommitted edits, no pending change, and the title changed in GitLab
- **THEN** the uncommitted edits are unchanged and `wi status` reports modified and behind

#### Scenario: Remote unchanged
- **WHEN** nothing changed in GitLab since the last fetch
- **THEN** `wi fetch` reports the item is up to date

### Requirement: Rebasing a pending change
`wi rebase` SHALL reapply the pending change onto the last fetched GitLab
state, merging title and description independently. It SHALL refuse to run
while there are uncommitted edits.

#### Scenario: Clean rebase
- **WHEN** the pending change edits the title and GitLab changed only the description
- **THEN** after `wi rebase` the item is ahead and `wi diff --staged` shows only the title change

#### Scenario: Conflicting rebase
- **WHEN** the pending change and GitLab both changed the same description lines differently
- **THEN** `wi rebase` leaves conflict markers in the working copy, `wi status` reports rebasing, and the output tells the user to resolve with `wi edit` and finish with `wi commit`

#### Scenario: Title conflict
- **WHEN** the pending change and GitLab both changed the title to different values
- **THEN** `wi rebase` reports a title conflict and the working copy shows both titles with conflict markers

#### Scenario: Finishing a conflicted rebase
- **WHEN** the item is rebasing and the user removes all conflict markers and runs `wi commit`
- **THEN** the rebase completes and the item is ahead of the latest GitLab state

#### Scenario: Aborting a rebase
- **WHEN** the item is rebasing and the user runs `wi rebase --abort`
- **THEN** the item returns to its pre-rebase pending change and reports diverged

#### Scenario: Uncommitted edits block rebase
- **WHEN** the item has uncommitted edits and the user runs `wi rebase`
- **THEN** the command fails asking the user to commit or reset first

#### Scenario: Pending change already superseded
- **WHEN** GitLab already contains exactly the pending change's edits
- **THEN** after `wi rebase` no pending change remains and the item is clean

### Requirement: Explicit push target
`wi push` SHALL require an explicit work item reference and SHALL NOT fall
back to the current item.

#### Scenario: Push without reference
- **WHEN** the user runs `wi push` with no reference
- **THEN** the command fails stating that push requires an explicit reference

#### Scenario: Push a non-current item
- **WHEN** the user runs `wi push team/infra#118` while another item is current
- **THEN** the pending change of `team/infra#118` is pushed and the selection is unchanged

### Requirement: Push preconditions
`wi push <ref>` SHALL refuse to push when there is no pending change, when
there are uncommitted edits, when a rebase is in progress, when the pending
change is not based on the last fetched state, or when GitLab reports the
item was updated after the last fetch. No option SHALL override this.

#### Scenario: Remote updated since fetch
- **WHEN** the item is ahead but someone updated the item in GitLab after the last fetch
- **THEN** push fails, nothing is sent, and the output instructs `wi fetch` then `wi rebase`

#### Scenario: Diverged item
- **WHEN** the item is diverged
- **THEN** push fails, nothing is sent, and the output instructs `wi rebase`

#### Scenario: Uncommitted edits
- **WHEN** the item has uncommitted edits
- **THEN** push fails, nothing is sent, and the output instructs `wi commit` or `wi reset`

#### Scenario: Nothing to push
- **WHEN** the item is clean
- **THEN** push reports there is nothing to push and sends nothing

### Requirement: Pushing a pending change
When preconditions hold, `wi push <ref>` SHALL update the work item in
GitLab with only the fields changed by the pending change, and on success
SHALL record the resulting GitLab state so the item is clean.

#### Scenario: Title-only change
- **WHEN** the pending change edits only the title
- **THEN** the update sent to GitLab contains the title and not the description

#### Scenario: Successful push
- **WHEN** the push succeeds
- **THEN** `wi status` reports clean and `wi diff --staged` shows nothing

#### Scenario: Push rejected by GitLab
- **WHEN** GitLab returns an error for the update
- **THEN** the command fails showing GitLab's error and the pending change is kept

### Requirement: Lossless round trip
Fetching an item SHALL never by itself produce uncommitted edits or a
pending change, and a push SHALL leave fields the user did not edit
byte-for-byte unchanged in GitLab.

#### Scenario: Fresh fetch is clean
- **WHEN** the user fetches an item whose description uses CRLF line endings and has no trailing newline
- **THEN** `wi status` reports clean and `wi diff` shows nothing

#### Scenario: Description without trailing newline
- **WHEN** an item's description in GitLab has no trailing newline and the user edits only the title
- **THEN** the description in GitLab is not modified by the push
