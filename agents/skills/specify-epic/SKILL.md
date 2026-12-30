---
name: specify-epic
description: Capture a validated product exploration as an agile epic or PRD.
allowed-tools: read bash edit write
---

# Specify an Epic

Capture an agreed feature direction as a concise, testable agile epic or PRD.
An epic or PRD explains the problem, intended outcomes, boundaries,
and the work that must be understood before implementation;
it is not an implementation plan.

Use this skill after the user asks to capture or update a feature.
Confirmation authorizes writing the current feature specification,
not implementing it or changing related specifications.

## Before Writing

1. Inspect relevant project artifacts before asking for facts that are already documented.
   Look for related material under `features/`, `specs/`, and `openspec/`, 
   plus adjacent `design.md`, `proposal.md`, and `tasks.md` files.
2. Identify conflicts, dependencies, and assumptions.
   State missing or conflicting evidence rather than inventing an answer.
3. If a `features/` directory does not exist, ask permission before creating it.
   Otherwise, create or update only:

   ```text
   features/<kebab-case-feature-name>/feature.md
   ```

4. Do not edit other feature specifications.
   Capture a discrepancy or follow-up in this epic,
   and tell the user which related feature needs a separate review.

## Writing Principles

- Start with the user problem and outcome, not a proposed implementation.
- Keep v1 deliberately small.
  Make non-goals explicit and put good deferred ideas in a later phase.
- Distinguish confirmed decisions from assumptions and open questions.
- Make requirements observable and independently testable.
- Give priority only where it changes scope or delivery decisions.
- Link to evidence, related artifacts, designs, or tickets when available;
  do not fabricate links, metrics, owners, dates, or commitments.

## Epic Template

```markdown
# [Feature Name]

**Status:** Proposed | Accepted | In Progress | Delivered | Deprecated
**Owner:** [Person or team, if known]
**Last updated:** [YYYY-MM-DD]
**Related:** [Links to related features, research, designs, ADRs, or tickets]

## Problem Statement
[Describe the affected users, their unmet need, and the impact of leaving it
unsolved. Ground this in available evidence; 2–3 sentences when possible.]

## Goals and Success Measures
### Goals
- [Specific user or business outcome]

### Success Metrics
 | Metric   | Baseline                 | Target   | Measurement    | Evaluation window   |
 |----------|--------------------------|----------|----------------|---------------------|
 | [Metric] | [Known value or unknown] | [Target] | [Source/query] | [Time after launch] |

## Scope
### In Scope
- [Capability or outcome included in this epic]

### Non-Goals
- [Explicitly excluded capability and brief rationale]

## Users and User Stories
### [Persona]
- As a [specific user], I want [capability] so that [benefit].

## Requirements
### P0 - Must Have
#### [Requirement]
[Clear, behavior-focused requirement.]

**Acceptance criteria**
- Given [precondition], when [action], then [observable outcome].
- [Include an error, empty, boundary, or negative case where relevant.]

### P1 - Nice-to-Have
- **[Requirement]:** [Behavior and acceptance criteria, or a link to them.]

### P2 - Future Considerations
- **[Capability]:** [Why it is deferred and any constraint it places on v1.]

## Dependencies and Constraints
- **[Dependency or constraint]:** [Owner, impact, and current state if known.]

## Delivery and Rollout
- **Phase 1 / v1:** [Smallest releasable scope.]
- **Later phase:** [Deferred scope, trigger, or validation needed before it starts.]
- **Rollout considerations:** [Migration, feature flag, support, documentation,
  training, or communications needs, when relevant.]

## Risks and Open Questions
### Risks
- **[Risk]:** [Likelihood/impact and mitigation or validation approach.]

### Open Questions
- **[Question]** — Owner: [Role or person]; Blocking: Yes | No

## Decisions and Follow-ups
- **Decision:** [Confirmed product or scope decision.]
- [ ] [Follow-up, investigation, or required approval.]
```

## Guidance by Section

### Problem Statement and Goals

State who has the problem, what prevents them from succeeding, and why it matters now.
Goals are measurable outcomes, not output lists: 
prefer “reduce first successful export time to under five minutes” 
over “build an export wizard.”

Use leading measures such as adoption, activation, task completion time, and
error rate alongside lagging measures such as retention, support volume,
revenue, or satisfaction when evidence supports them.
Specify the source and evaluation window for each metric.

### Scope and Prioritization

A P0 is necessary to solve the core problem in the first release.
A P1 substantially improves the experience but does not block launch.
A P2 is out of scope now but may constrain technical choices.
If every item is P0, reduce scope until the smallest useful release is clear.

Non-goals are commitments about what this epic does not deliver.
They prevent scope creep and should name adjacent, valuable opportunities.

### Stories and Requirements

Use stories to communicate value from a persona’s perspective.
Use requirements to make expected behavior precise.
Acceptance criteria should cover the primary flow
and meaningful failures, empty states, permissions, and boundary cases.
Avoid prescribing UI widgets or internal implementation 
unless the constraint itself is required.

### Dependencies, Delivery, and Risk

Name external teams, systems, approvals, regulatory obligations, and hard dates only when known.
For large initiatives, specify a thin first phase and what is intentionally deferred.
Put unknowns in open questions.
Identify who can answer them, and mark questions that block implementation.

## Completion Check

Before saving, verify that the epic:

- [ ] Explains the user problem and desired outcome
- [ ] Has measurable success criteria or explicitly records why measurement is unresolved
- [ ] Draws a clear boundary with non-goals and a viable P0
- [ ] Makes P0 behavior testable through acceptance criteria
- [ ] Exposes dependencies, risks, assumptions, and unanswered questions
- [ ] Links, rather than overwrites, related feature specifications

After capture, summarize the file written, any assumptions made,
unresolved questions, and related specifications that may need a separate update.
