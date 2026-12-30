---
name: specify-arch
description: Capture the architectural shape of a feature.
allowed-tools: read bash edit write
---

# Sketch an Architecture

Capture the architectural shape of a defined feature (e.g., `feature.md`)
and the decisions that materially affect its desired quality attributes.
This is an architectural decision record and solution sketch,
not a substitute for requirements, task breakdown, or implementation.

Use this skill after the user asks to capture or update the architecture.
Confirmation authorizes writing the current architectural sketch, 
not implementing it or changing related specifications.

## Before Writing

1. Read the associated feature specification or related documentation.
   Inspect the codebase only when it can resolve a factual question.
2. Record known constraints, quality attributes, dependencies, and uncertainties.
   Do not invent capacities, service-level agreements, owners, dates, or facts.
3. If `features/` does not exist, ask permission before creating it.
   Otherwise, create or update only:

   ```text
   features/<kebab-case-feature-name>/sketch.md
   ```

4. Do not modify the defined feature (e.g., `feature.md`) or related features.
   Note the impact and identify the separately owned follow-up.

## Writing Principles

- Explain the decision context before naming technologies or components.
- Capture only architecturally significant decision.
  These decisions are expensive to reverse or consequential
  for security, reliability, performance, cost, interoperability, or delivery.
- State decision drivers and constraints explicitly for future readers.
- Compare realistic alternatives, including “do nothing” where applicable.
  Describe why the selected option fits better;
  do not present a conclusion as inevitable.
- Separate accepted decisions from proposals, assumptions, and open questions.
- Use plain ASCII diagrams only.
  Keep diagrams small enough to render in terminals with reliable alignment.

## Architectural Sketch Template

````markdown
# [Feature] - Architectural Sketch

**Date:** [YYYY-MM-DD]
**Related:** [Epic, ADRs, designs, APIs, tickets, or existing systems]

## Context & Goal
- **Problem:** [1–2 sentences describing the problem and affected users.]
- **Goal:** [Desired outcome and primary success measure.]
- **Out of Scope:** [Explicitly excluded concerns or capabilities.]

## High-Level Architecture
[Embed a clean ASCII diagram showing the core components and relationships.]

```text
+--------+      +-----------+      +----------+
| Client | ---> | Component | ---> | Service  |
+--------+      +-----------+      +----------+
```

### Core Components
- **[Component A]:** [One-line responsibility and ownership boundary.]
- **[Component B]:** [One-line responsibility and ownership boundary.]
- **[External Dependency]:** [How it is used, contract, and known SLA/limit.]

### Data & Flows
- **Primary Data Flow:**
  1. [Trigger and input.]
  2. [Processing, validation, and hand-offs.]
  3. [Result and user-visible outcome.]
- **Failure and Recovery Flow:** [Timeout, retry, rollback, idempotency, or
  manual-recovery behavior, when relevant.]
- **Persistence:** [New or changed data, ownership, retention, migration, and
  cache behavior.]
- **API Contracts:** [Linked specs or key endpoints, events, schemas, and
  compatibility expectations.]

## Architectural Drivers
- **[Quality attribute]:** [Required level and why it matters: e.g. latency,
  availability, privacy, accessibility, security, cost, maintainability.]

## Technical Constraints
- **[Constraint]:** [Existing system, standard, deadline, compliance rule,
  dependency, or operational boundary that narrows the options.]

## Key Architectural Decisions (ADRs)

### ADR-[number]: [Decision Title]
**Status:** Proposed | Accepted | Deprecated | Superseded
**Date:** [YYYY-MM-DD]
**Deciders:** [People or team, if known]

#### Context
[The situation, decision tension, and why a decision is needed now.]

#### Decision Drivers
- [Driver, constraint, or measurable requirement.]

#### Options Considered
##### Option A: [Name]
 | Dimension                 | Assessment                    |
 |---------------------------|-------------------------------|
 | Complexity                | [Low / Medium / High and why] |
 | Cost                      | [Assessment]                  |
 | Reliability / scalability | [Assessment]                  |
 | Security / compliance     | [Assessment]                  |
 | Team fit / operability    | [Assessment]                  |

**Pros:** [Benefits]

**Cons:** [Costs and risks]

##### Option B: [Name]
[Use the same dimensions, pros, and cons.]

#### Decision
[Selected option and a concise rationale tied to the drivers.]

#### Trade-off Analysis
[Explain the decisive trade-offs, including what is deliberately sacrificed.]

#### Consequences
- **Easier:** [What this enables.]
- **Harder:** [New complexity, limits, or obligations.]
- **Revisit when:** [Condition that invalidates the decision.]

#### Action Items
- [ ] [Implementation, validation, migration, documentation, or follow-up.]

## Impacts and Risks
- **[Impact or risk]:** [Affected system or stakeholder, mitigation, and owner
  if known.]

## Open Questions
- **[Question]** — Owner: [Role or person]; Blocking: Yes | No
````

## Decision Guidance

Create a separate ADR subsection for each independent decision.
A record may remain `Proposed` when evidence is incomplete;
do not label it `Accepted` without a clear decision.
If a decision replaces an earlier one,
link the prior record and mark its status `Superseded` rather than rewriting history.

Option comparisons should use dimensions that actually affect the decision.
For example, a storage choice may need consistency, recovery point objective, and query flexibility; 
a delivery mechanism may need ordering, retry behavior, and operational burden.
Omit irrelevant rows rather than filling a generic table mechanically.

Consequences are commitments.
Include the migration, monitoring, runbook, testing, access-control, and ownership work the decision creates.
Name a revisit trigger such as a scale threshold, contract change, cost boundary,
or new regulatory requirement where one is known.

## Completion Check

Before saving, verify that the sketch:

- [ ] Ties the architecture to the epic’s problem, outcome, and scope
- [ ] Shows components, boundaries, data movement, and important failure behavior
- [ ] Identifies the quality attributes and constraints shaping the design
- [ ] Records significant decisions with real alternatives and honest trade-offs
- [ ] Distinguishes proposals, accepted decisions, risks, assumptions, and open questions
- [ ] Identifies impacts and follow-up work without altering related artifacts

After capture, summarize the file written, ADRs recorded, important risks and
open questions, and any related specification that needs a separate review.
