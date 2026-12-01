# Spec Delta

## Purpose

Defines the local working copy of a work item and the lifecycle of local
changes: viewing, editing, reviewing, approving, and discarding edits to the
title and description before they are pushed.

## ADDED Requirements

### Requirement: Work item document format
The working copy SHALL be presented as a single document whose first line is
the title, followed by one blank line, followed by the description.

#### Scenario: Show document
- **WHEN** the current item has title `Fix the flux capacitor` and description `Needs 1.21 GW.`
- **THEN** `wi show` prints `Fix the flux capacitor`, an empty line, and `Needs 1.21 GW.`

#### Scenario: Empty description
- **WHEN** the item has no description
- **THEN** `wi show` prints only the title line

### Requirement: Document validation
When the working copy is replaced, the CLI SHALL reject a document with an
empty title or without a blank line between a title and a non-empty
description, and SHALL leave the working copy unchanged.

#### Scenario: Missing separator
- **WHEN** the user supplies a document whose second line is not blank
- **THEN** the command fails explaining the title / blank line / description format and nothing changes

#### Scenario: Empty title
- **WHEN** the user supplies a document whose first line is blank
- **THEN** the command fails stating the title is required and nothing changes

### Requirement: Editing in the user's editor
`wi edit` with no input argument SHALL open the working copy document in
`$VISUAL`, else `$EDITOR`, else `vi`, and SHALL apply the saved document to
the working copy after validation.

#### Scenario: Edit and save
- **WHEN** the user runs `wi edit`, changes the title, and saves
- **THEN** `wi diff` shows the title change

#### Scenario: Invalid document from editor
- **WHEN** the user saves a document that fails validation
- **THEN** the command fails, the working copy is unchanged, and the rejected text is kept in a file whose path is printed

### Requirement: Non-interactive editing
`wi edit -` SHALL read the working copy document from stdin, and
`wi edit FILE` SHALL read it from FILE, so the working copy can be replaced
without an interactive editor.

#### Scenario: Replace from stdin
- **WHEN** a document is piped into `wi edit -`
- **THEN** `wi show` prints that document

### Requirement: Reviewing changes
`wi diff` SHALL show a unified diff of uncommitted edits against the
committed state, and `wi diff --staged` SHALL show a unified diff of the
committed pending change against the last known GitLab state. Each diff
SHALL label which field (title or description) changed.

#### Scenario: Uncommitted edit
- **WHEN** the user edits the description but has not committed
- **THEN** `wi diff` shows the description change and `wi diff --staged` shows nothing

#### Scenario: Committed edit
- **WHEN** the user has committed a title change
- **THEN** `wi diff --staged` shows the title change and `wi diff` shows nothing

### Requirement: Committing a pending change
`wi commit` SHALL record the working copy as the single pending change for
the item, replacing any earlier pending change. Commit messages SHALL NOT be
requested.

#### Scenario: First commit
- **WHEN** the user has edits and runs `wi commit`
- **THEN** the item is ahead of GitLab by one pending change

#### Scenario: Second commit before push
- **WHEN** the item already has a pending change and the user edits and commits again
- **THEN** there is still exactly one pending change and `wi diff --staged` shows the combined edits

#### Scenario: Nothing to commit
- **WHEN** the working copy matches the committed state
- **THEN** `wi commit` reports there is nothing to commit and changes nothing

#### Scenario: Commit reverting all edits
- **WHEN** the committed working copy equals the last known GitLab state
- **THEN** no pending change remains and the item is clean

### Requirement: Refusing unresolved conflicts
`wi commit` SHALL refuse to commit a working copy that contains conflict
markers.

#### Scenario: Leftover conflict markers
- **WHEN** the working copy still contains conflict markers from a rebase
- **THEN** `wi commit` fails, reports the field with markers, and changes nothing

### Requirement: Discarding local changes
`wi reset` SHALL discard uncommitted edits and the pending change, restoring
the item to the last fetched GitLab state, and SHALL abort any rebase in
progress.

#### Scenario: Reset item with pending change
- **WHEN** the item has a pending change and uncommitted edits
- **THEN** after `wi reset` the item is clean and `wi show` matches the last fetched GitLab state

### Requirement: Item status
`wi status` SHALL report the state of an item as one of: clean, modified,
ahead, behind, diverged, or rebasing, where modified MAY combine with ahead,
behind, or diverged.

#### Scenario: Uncommitted edits
- **WHEN** the working copy differs from the committed state
- **THEN** `wi status` reports modified

#### Scenario: Pending change, remote unchanged
- **WHEN** there is a pending change and the last fetch found no remote changes since it was based
- **THEN** `wi status` reports ahead

#### Scenario: Remote changes, no pending change
- **WHEN** a fetch found remote changes and there is no pending change
- **THEN** `wi status` reports clean, because fetch fast-forwarded the item

#### Scenario: Remote and local changes
- **WHEN** a fetch found remote changes and there is a pending change
- **THEN** `wi status` reports diverged and suggests `wi rebase`
