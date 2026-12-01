# Spec Delta

## Purpose

Defines how users name GitLab work items on the `wi` command line and how
each reference is resolved to a single host, namespace, and work item.

## ADDED Requirements

### Requirement: Project-level reference
The CLI SHALL accept a project-level work item reference of the form
`<namespace path>/<project>#<iid>`, where the namespace path MAY contain
nested groups and `<iid>` is a positive integer.

#### Scenario: Nested project reference
- **WHEN** the user passes `mygroup/sub/myproject#42`
- **THEN** the item resolves to project `mygroup/sub/myproject`, iid `42`, project-level

#### Scenario: Missing iid
- **WHEN** the user passes `mygroup/myproject#`
- **THEN** the command fails with a usage error naming the accepted reference forms

### Requirement: Group-level reference
The CLI SHALL accept a group-level work item reference (such as an epic) of
the form `<group path>&<iid>`, where the group path MAY contain nested
groups.

#### Scenario: Epic reference
- **WHEN** the user passes `mygroup/sub&7`
- **THEN** the item resolves to group `mygroup/sub`, iid `7`, group-level

### Requirement: Web URL reference
The CLI SHALL accept a GitLab web URL for a work item and derive the host,
namespace path, iid, and level from it.

#### Scenario: Project work item URL
- **WHEN** the user passes `https://gitlab.example.org/team/infra/-/work_items/118`
- **THEN** the item resolves to host `gitlab.example.org`, project `team/infra`, iid `118`

#### Scenario: Project issue URL
- **WHEN** the user passes `https://gitlab.com/mygroup/myproject/-/issues/42`
- **THEN** the item resolves to host `gitlab.com`, project `mygroup/myproject`, iid `42`

#### Scenario: Group epic URL
- **WHEN** the user passes `https://gitlab.com/groups/mygroup/-/epics/7`
- **THEN** the item resolves to host `gitlab.com`, group `mygroup`, iid `7`, group-level

#### Scenario: Unrecognized URL
- **WHEN** the user passes a URL that does not identify a work item
- **THEN** the command fails with an error stating the URL is not a work item URL

### Requirement: Host selection
The host for a reference SHALL be, in order of precedence: the host in a web
URL, the `-H/--host` option, a unique matching local item, and the
`default_host` from settings. A host that is not configured in settings
SHALL be rejected.

#### Scenario: Explicit host option
- **WHEN** the user passes `-H gitlab.example.org team/infra#118`
- **THEN** the item resolves on host `gitlab.example.org`

#### Scenario: Default host for a new reference
- **WHEN** the user fetches `mygroup/myproject#42` without `-H`, no local item matches, and `default_host` is `gitlab.com`
- **THEN** the item resolves on host `gitlab.com`

#### Scenario: Unconfigured host
- **WHEN** a reference resolves to a host that has no entry in settings
- **THEN** the command fails with an error naming the host and the settings file path

#### Scenario: URL host conflicts with option
- **WHEN** the user passes a web URL for `gitlab.com` together with `-H gitlab.example.org`
- **THEN** the command fails with an error stating the hosts conflict

### Requirement: Matching references to local items
When a reference without an explicit host is used for an operation on local
items, the CLI SHALL match it against local items on all hosts and SHALL
fail if more than one local item matches.

#### Scenario: Unique local match
- **WHEN** `team/infra#118` exists locally only on `gitlab.example.org` and the user runs `wi switch team/infra#118`
- **THEN** the item on `gitlab.example.org` becomes the current item

#### Scenario: Ambiguous local match
- **WHEN** `mygroup/myproject#42` exists locally on two hosts and the user omits `-H`
- **THEN** the command fails, lists the matching hosts, and asks for `-H/--host`

### Requirement: Canonical reference display
The CLI SHALL display work items using the canonical reference form
(`path#iid` or `path&iid`) together with the host.

#### Scenario: URL input displayed canonically
- **WHEN** the user fetches `https://gitlab.com/mygroup/myproject/-/issues/42`
- **THEN** subsequent output refers to the item as `mygroup/myproject#42` on `gitlab.com`
