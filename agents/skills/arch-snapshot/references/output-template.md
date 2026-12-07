# Output template

The document follows the **C4 model from the top down**: context → containers → components (the codemap) → dynamic → deployment. It then adds the analysis sections: patterns, hinted drivers and risks. Delete any section that has nothing true to say, or mark it `N/A: <reason>`.

## Single file: `ARCHITECTURE.md`

````markdown
# Architecture of <System>: reconstructed snapshot

> `<repo>@<short-sha>` (<branch>) · <YYYY-MM-DD> · Scope: <...> · Goal: <understand | conformance | migration | onboarding>
> Tags: [E] extracted · [F] fused · [H] hypothesis. Driver status: proposed / confirmed / rejected / adjusted.
> Sources used: <code, deploy, CI, history, docs, ...>. Extraction gaps: <reflection, generated code, no runtime data, ...>.

## 1. Overview
### 1.1 What the system does
<3–6 sentences, bird's-eye view.>
### 1.2 Primary functionality
<the 3–7 use cases the structure is organised around, with entry points>
### 1.3 Stated goals, drivers and constraints
<only what docs or comments state, each with its quote location [E]; "none found" is a valid answer. Hinted ones go in §9.>

## 2. System context (C4 level 1)
```mermaid
flowchart LR
  user(["Customer<br/>[Person]<br/>Buys products online"])
  sys["Shop<br/>[Software System]<br/>Catalogue, cart, checkout"]
  psp["Payment provider<br/>[External Software System]"]
  user -->|"Places orders<br/>HTTPS"| sys
  sys -->|"Charges cards<br/>REST/JSON"| psp
```
**Key:** rounded = person · box = software system · "External" = outside this team's control · arrow = relationship (description, protocol).

| Element | Type | Relationship to the system | What flows | Evidence |
|---|---|---|---|---|

## 3. Containers (C4 level 2)
<diagram + Key: apps, services, workers, functions, data stores, queues; every arrow labelled with description + protocol, sync/async>

| Container | Technology | Responsibility | Data owned | Scaling unit | Entry points | Evidence |
|---|---|---|---|---|---|---|

## 4. Components and codemap (C4 level 3)
One subsection per container with meaningful internal structure.

### 4.1 <Container name>
<component diagram + Key>

**Aggregation rules:** `<Component>` = `<globs>` ...

#### `path/to/module/` (<Component name>)
<responsibility; key types `Foo`, `BarService`; depends on; must not be used by; invariants (including things deliberately absent) · tag>

### 4.x Code-level detail (C4 level 4, optional)
<only for an intricate core area; a classDiagram of the key types>

## 5. Dynamic views (key flows)
### 5.1 <Flow name>
```mermaid
sequenceDiagram
  autonumber
```
<transactions, retries, consistency, failure behaviour; one flow should show a failure or retry path>

## 6. Deployment
<C4 deployment diagram + Key: environments → nodes/clusters → container instances; replicas, regions, managed services; CI/CD path>

### Mapping between levels
| Component | Container | Deployment node(s) | Owner (CODEOWNERS) |
|---|---|---|---|

Inconsistencies: ...

## 7. Supporting concerns
### 7.1 Data
<core entities, owning container, consistency boundaries, shared-data hotspots>
### 7.2 Cross-cutting concerns
<error handling, config, authn/z, observability, persistence and migrations, testing strategy; only those that exist, each with evidence>

## 8. Patterns, styles and tactics (matched)
| # | Pattern / style / tactic | C4 level and element | Rule tested | Evidence | Consistency / violations | Deliberate or incidental | Known costs |
|---|---|---|---|---|---|---|---|

**Drift and partial applications:** ...
**Expected but absent:** ...

## 9. Hinted drivers and constraints (for review)
| ID | Hinted driver (category) | Hint chain (→ §8 rows) | Strength | Counter-signals | Tensions | Alternative explanation | Review question | Status / reviewer note |
|---|---|---|---|---|---|---|---|---|
| D1 | Availability of checkout (quality attribute) | #3 retries, #4 circuit breaker, #7 multi-AZ DB | Strong | no timeout on `clients/fraud.py` | latency (D4) | — | Is checkout downtime business-critical, and is there an SLO? | proposed |
| C1 | Must run on a single cloud vendor (constraint) | managed services across all containers | Moderate | — | — | historical choice, not a mandate | Is the vendor a mandate or an accident of history? | proposed |

**Stated vs hinted conflicts:** <a stated driver with no supporting mechanism, or one contradicted by evidence>

### 9.1 Quality scenarios (confirmed drivers only)
| ID | Source | Stimulus | Artifact (C4 element) | Environment | Response | Response measure (or `unknown`) | Driver |
|---|---|---|---|---|---|---|---|

## 10. Risks and technical debt (analyst-only, evidence-based)
### Sensitivity points
### Tradeoff points
### Risks
| Risk | C4 element | Threatens driver | Evidence | Suggested follow-up |
|---|---|---|---|---|
### Technical debt
<drift, hotspots (churn × complexity), dead code, cycles>

## 11. Glossary
| Term | Meaning in this codebase |
|---|---|

## Appendix A: Recovered decisions
<context → decision → alternatives evident → consequences, with evidence and tag; link to existing ADRs where present>

## Appendix B: Open questions
<every [H] not already in §9, as a question for the person who would know>
````

## Folder layout for larger systems: `docs/architecture/`

```
README.md                  # header, §1 overview, reading guide
1-context.md               # §2 (plus a system landscape if several systems are in scope)
2-containers.md            # §3
3-components/<container>.md  # §4, one file per container (codemap lives here)
dynamic.md                 # §5
deployment.md              # §6 + mapping between levels
supporting.md              # §7 data and cross-cutting concerns
patterns-and-tactics.md    # §8
drivers.md                 # §9 + §9.1
risks.md                   # §10
decisions.md               # Appendix A (or link to an existing docs/adr/)
open-questions.md
glossary.md
.facts/facts.tsv           # fact base + aggregation rules (committing it is optional)
```

If the team uses Structurizr, keep `workspace.dsl` beside these files as the single model, export its views to Mermaid, and keep the prose sections in markdown.
