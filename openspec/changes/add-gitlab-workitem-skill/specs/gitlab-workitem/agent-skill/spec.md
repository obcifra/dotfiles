# Spec Delta

## Purpose

Defines the contract of the `gitlab-workitem` agent skill: when an agent
uses it, how the agent operates `wi` on the user's behalf, and which
actions remain under the user's explicit control.

## ADDED Requirements

### Requirement: Skill discovery
The skill SHALL be located at `agents/skills/gitlab-workitem/SKILL.md` with
front matter naming it `gitlab-workitem` and a description that triggers on
requests to view, draft, edit, or update GitLab work items, issues, or epics
by reference or URL.

#### Scenario: User references a work item
- **WHEN** the user asks the agent to rewrite the description of `mygroup/myproject#42`
- **THEN** the agent selects the `gitlab-workitem` skill

### Requirement: Agent uses wi exclusively
The skill SHALL instruct the agent to read and modify work items only
through `wi` commands, and never by editing local item storage directly or
calling the GitLab API by other means.

#### Scenario: Agent drafts a description
- **WHEN** the agent drafts new content for the current item
- **THEN** it reads the document with `wi show`, writes the revised document with `wi edit -`, and presents `wi diff` to the user

### Requirement: Agent never opens an interactive editor
The skill SHALL instruct the agent to use non-interactive commands only and
to direct the user to run `wi edit` themselves when they want to edit in
their own editor.

#### Scenario: User wants to edit by hand
- **WHEN** the user asks to edit the item in their editor
- **THEN** the agent tells the user to run `wi edit` in their terminal rather than running it itself

### Requirement: User approval gates
The skill SHALL instruct the agent not to run `wi commit`, `wi rebase`,
`wi reset`, `wi drop`, or `wi push` unless the user explicitly requests that
action for that item, and to show `wi diff --staged` before any push.

#### Scenario: Agent finishes a draft
- **WHEN** the agent has written a revised document with `wi edit -`
- **THEN** it shows the diff and stops, leaving commit and push to the user's explicit request

#### Scenario: User asks to push
- **WHEN** the user says "push it" for the current item
- **THEN** the agent shows `wi diff --staged` and runs `wi push` with the item's explicit reference

### Requirement: Push refusal handling
The skill SHALL instruct the agent, when a push is refused because GitLab
changed, to fetch, rebase, and present the result to the user before any
new push attempt, and never to work around the refusal.

#### Scenario: Remote changed during drafting
- **WHEN** `wi push` fails because the item was updated in GitLab
- **THEN** the agent runs `wi fetch` and `wi rebase`, shows the outcome or conflicts, and waits for the user before pushing again

### Requirement: Skill documents setup
The skill SHALL document prerequisites (`uv`, `git >= 2.35`, `pass`), the
settings file location and format, the reference forms, and the full
command set.

#### Scenario: First-time use without settings
- **WHEN** `wi` fails because the settings file is missing
- **THEN** the agent can show the user the settings format from the skill documentation
