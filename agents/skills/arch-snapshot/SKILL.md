---
name: arch-snapshot
description: Reconstruct the architecture of an existing codebase.
---

# Architecture Reconstruction

Recover and document the **as-built** architecture of an existing codebase.
Identify patterns, styles, and tactics traceable to architectural drivers.
Reconstruct key design decisions and rationale from codebase evidence.

This skill blends these sources:
- **Process:**
  Follows SEI architecture reconstruction (extraction, facts, fusion, then composition).
  Collects all evidence before any synthesis.

- **Views:**
  Follows the **C4 model**, a structure most teams already recognise.
  The resulting view also serves as an ARCHITECTURE.md.

- **Reasoning about qualities:**
  Adopts **tactics** vocabulary from SEI's *Software Architecture in Practice*.
  Drivers are discovered or inferred from design choices and offered as hypotheses.

## Ground rules

1. **Evidence before synthesis.** Phases 1–2 record facts only:
   no grouping, naming of patterns, or interpretation.
   Synthesis starts in Phase 3 and cites the facts it rests on.

2. **Tag every claim:**
   - **[E] extracted:** read directly from code, config, build files, deploy files, or docs.
     Cite `path`, `path::Symbol` or `path:line`.
   - **[F] fused:** follows from combining two or more facts.
   - **[H] hypothesis:** an interpretation, such as an intent, a rationale, or a driver.

3. **Drivers are hypotheses until the user confirms them.**
   A driver counts as stated only if a document or comment says so ([E] with a quote location).
   Everything else is *hinted* and carries a strength rating and a review status.

4. **Deliberate choices are not defaults.**
   Something a framework does out of the box, or that a template scaffolded, is weak evidence of intent.
   Hand-written, configured, or costly mechanisms are strong evidence.
   Note which is which.

5. **Absence is evidence too.**
   When a tactic you would expect is missing (e.g., no auth on internal endpoints), record it.
   It can weaken a hinted driver or reveal a risk.

6. **Keep as-built separate from as-intended.**
   If docs or ADRs describe a target design, show where the code conforms and where it diverges.
   Never merge the two.

7. **Name, don't link.**
   Use backticked paths and symbol names, because links go stale.
   Every diagram gets a `**Key:**` line under it.

8. **Snapshot header:**
   Include repo, commit SHA, branch, date, scope, and the goal of the reconstruction.

## Phase 0: Goal and scope

Confirm the intent of the snapshot:
- **understand how it works** (default),
- conformance check,
- migration planning
- onboarding

Confirm the scope of the snapshot:
- **whole repo** (default),
- a specific module or package
- a specific deployment unit

For large monorepos, create an initial map of the landscape.
Use this map to support parallel exploration through subagents.

## Phase 1: Extract Evidence (No Interpretation)

1. **Gather raw facts** from independent sources.
   Consider static, build, deploy, runtime, history and documentation sources.
   Prefer tools to reading: `rg`, `ctags`, language dependency tools, `git log`.
   Note any tool you couldn't run and any gap that static extraction can't see.

| Source                                                       | Facts                                                                |
| ------------------------------------------------------------ | -------------------------------------------------------------------- |
| Tree, packages, namespaces                                   | `contains`                                                           |
| Imports, DI wiring, module registries                        | `uses`                                                               |
| Routes, handlers, CLI commands, job schedulers, consumers    | `exposes`, `handles`, `entrypoint`                                   |
| Outbound clients (HTTP, gRPC, SDKs, DB drivers)              | `calls-external`, protocol                                           |
| Messaging producers/consumers, topics, schemas               | `publishes`, `subscribes`                                            |
| Schemas, migrations, ORM models                              | entities, `reads`/`writes`, data ownership                           |
| Build manifests and lockfiles                                | build units, third-party libraries and versions                      |
| Dockerfiles, compose, Helm/k8s, Terraform, serverless config | deployables, processes, replicas, nodes, managed services            |
| Config and env vars, feature flags                           | external endpoints, limits (timeouts, pool sizes, TTLs), variability |
| CI/CD workflows                                              | pipeline stages, environments, release strategy                      |
| Tests                                                        | test seams, fakes/ports, contract tests                              |
| Logs, traces, dashboards, SLO files, runbooks (if present)   | runtime interactions, response measures                              |
| CODEOWNERS, `git log` churn and co-change                    | ownership, hotspots, hidden coupling                                 |
| README, docs, ADRs, code comments                            | **stated** goals, constraints and decisions (quote locations)        |

2. Run a **tactics sweep**.
   Search for the signals in `references/pattern-catalog.md`.
   Record both hits and expected-but-absent items.

## Phase 2: Build the Fact Base

Default location: `.arch/facts.tsv`.

1. **Extract facts** into one queryable tuple file.
   Record extracted facts with tag `E`.

   ```
   relation	subject	object	source	tag
   contains	billing	src/billing/ledger.py	tree	E
   uses	billing.ledger	shared.db	src/billing/ledger.py:3	E
   publishes	billing.ledger	topic:invoice-posted	src/billing/events.py:41	E
   config	http.client.timeout	2s	config/prod.yaml:12	E
   absent	tactic:timeout	clients/partner_api.py	sweep	E
   stated	goal:"must run on-prem"	-	README.md:18	E
   ```

2. **Fuse facts** to uncover new insights.
   Record fused facts with tag `F`.
     - combine static facts to with deploy facts to see which module runs in which container;
     - code with config to see which implementation is actually bound;
     - code with git history to find coupling the imports don't show;
     - docs with code to see where stated rules hold or are broken.
   Maintain a list of **conflicts between sources**, which are often the best findings.

## Phase 3: Synthesise the Structure (C4)

1. **Cluster facts** into C4 elements using **explicit aggregation rules**.
   For example, "`Billing` component := `src/billing/**` + `workers/invoice_*`".
   Test each grouping against the fact base and refine it.

2. **Build C4 views** from the top down.
   Every diagram has a title, a scope statement and a key.
   Every element has a name, type, technology, and one-line description.
   Every relationship has a description and, between containers, a technology or protocol.
   Skip any diagram that doesn't apply and give a one-line reason.

   - **Landscape View**
     - **Include when:** Several systems are in scope (monorepo, platform).
     - **Content:** all in-scope systems, people, and how they relate.
     - **Main evidence:** deploy files, gateway config, cross-repo clients.

   - **Context View**
     - **Include when:** Always.
     - **Content:** the system as one box; people (users, operators) and external systems; what flows between them.
     - **Main evidence:** auth config, outbound clients, env vars, webhooks.

   - **Container View**
     - **Include when:** Always.
     - **Content:** separately runnable or deployable units and data stores: web apps, APIs,
       workers, functions, databases, queues, caches; tech and protocols on every relationship.
     - **Main evidence:** Dockerfiles, compose, k8s/Helm, serverless config, DB and broker clients.

   - **Component View**
     - **Include when:** For each container that has meaningful internal structure.
     - **Content:** major modules inside the container, as a diagram **plus a codemap entry per component**:
       responsibility, key types, dependencies, what must not depend on it,
       invariants (including things deliberately absent).
     - **Main evidence:** import graph, DI wiring, directory structure.

   - **Module (Codebase) View**
      - **Include when:** Rarely: only for an intricate core (a domain model, a scheduler).
      - **Content:** classes or types for that one area.
      - **Main evidence:** type declarations.

   - **Dynamic View**
      - **Include when:** Always, for 2–4 significant flows.
      - **Content:** numbered interactions between containers or components for the main happy path,
        a write path, an async flow and one failure or retry path; use `sequenceDiagram`.
      - **Main evidence:** routes, call chains, consumers, retry config.

   - **Deployment View**
      - **Include when:** When deployment info exists.
      - **Content:** containers mapped onto environments, nodes, clusters, managed services,
        with replica counts and regions.
      - **Main evidence:** IaC, k8s, CI/CD deploy stages.

3. Capture **cross-cutting architectural concerns** alongside the diagrams.
   These include e.g., error handling, configuration, authn/z, observability, persistence, testing.
   Only include those concerns that exist, each with evidence.

4. Provide **cross-view traceability**, when possible.
   For instance, show component → container → deployment node → owner (from CODEOWNERS).
   List inconsistencies.

## Phase 4: Match Patterns, Styles and Tactics

Use `references/pattern-catalog.md`.

For each candidate:

1. **Test its rule against the fact base.** 
   Example: "layered = no `uses` edges from lower to upper layers".
   Don't rely on directory names alone.

2. Record the **evidence** (paths), 
   the **consistency** (how widely it's applied, and counted violations),
   and whether it is **deliberate or incidental** (hand-built or configured, versus a framework default or scaffold).

3. Note its **known costs**.
   Every tactic trades something away, and the catalog lists the usual tradeoffs.

Report partial or drifting patterns too:
Example: "hexagonal in `orders/`, but `payments/` imports the ORM directly".

## Phase 5: Recover Architecture Drivers 

Work backward from Phase 4 matches and constraint signals to candidate drivers.
Use the ADD categories: **quality attributes**, **constraints**, **architectural concerns**,
plus the **purpose and primary functionality** that the structure is organised around.

For each hinted driver, record:
- **Hint chain:** the patterns, tactics and constraints that point to it, each with evidence.

- **Strength:**
  - **Strong:** several independent, deliberate mechanisms, applied consistently, at visible cost 
    (for example retries, circuit breakers, idempotency keys and multi-AZ replicas → availability).
  - **Moderate:** one deliberate mechanism, or several partial ones.
  - **Weak:** a single occurrence, a framework default, or only naming conventions.

- **Counter-signals:** expected tactics that are absent, or choices that work against the driver.

- **Tension:** other hinted drivers it trades against 
  (for example a sync replica helps availability but hurts write latency).

- **Alternative explanations:** team habit, framework convention, copy-paste,
  or legacy constraint rather than a quality goal.

- **Review question:** one concrete question that would confirm or reject the driver.

- **Status:** `proposed` until the user rules on it, then `confirmed`, `rejected`, or `adjusted` (with the user's note).

Keep **stated drivers** (found in docs, [E]) in a separate list.
Where a stated driver has no supporting mechanism, or the evidence contradicts it, flag that.
It's a conformance finding.

From the tensions and counter-signals, derive a short list of **risks and technical debt**:
- **sensitivity points:** settings or elements that a quality critically depends on
- **tradeoff points:** decisions that affect more than one quality
- **risks:** gaps between a hinted driver and the mechanisms that support it

## Phase 6: Review with the User (If Present)

1. Present the hinted drivers, strongest first, and ask the user to assess them.
   When AskUserQuestion is available, batch up to four drivers per round, 
   with options like *Confirmed*, *Not a driver*, or *Partly / adjust*.
   Otherwise list them in the reply with their review questions.

2. Then:
   - Record each ruling in the doc's driver table, with the user's note.
   - For **confirmed quality drivers**, optionally write them up as quality scenarios:
     source, stimulus, artifact, environment, response, and response measure.
     Take measures from SLOs or config, or write `unknown`.
     **Never invent a number.**

  - For rejected drivers, keep the entry and its rejection.
    The mechanism may be accidental complexity, which is worth knowing.

  - If the user is not present, leave every driver as `proposed` and finish the doc.

## Phase 7: Write the Document

Use the outline in `references/output-template.md`.

This template follows the C4 levels from the top down,
with the codemap at the component level, then the analysis sections.
- Small system (one deployable, under about 20k lines): a single `ARCHITECTURE.md`.
- Larger systems: a `docs/architecture/` folder, split as the template shows.
- If an architecture doc already exists, update it in place.
  Keep the human-written sections, and add a "Changes since last snapshot" note.

**Diagram conventions (Mermaid):**
- Use `flowchart` with C4-style labels (`Name<br/>[Container: Tech]<br/>description`),
  not Mermaid's experimental `C4Context` syntax, which renders unreliably.
  If the team already uses Structurizr DSL, write the model there and export to Mermaid instead.
- Label every arrow with a verb and a protocol, such as `|publishes InvoicePosted, Kafka async|`.
- Use cylinders `[( )]` for data stores and mark external systems.
- Use `sequenceDiagram` for runtime flows.
- Keep each diagram to about 12 nodes or fewer.
  Split into a child diagram rather than crowding one.
- Put a `**Key:**` line under every diagram.

## Quality checklist
- [ ] The header has SHA, date, scope and goal. Sources used and known extraction gaps are listed.
- [ ] Phase 1–2 facts exist, and every synthesised element cites them. Spot-check that five cited paths resolve.
- [ ] Context and container diagrams exist. Every element has a name, type, technology and description.
      Every container-level relationship has a protocol.
- [ ] Aggregation rules are written down, and the mapping table covers every container.
- [ ] Every pattern or tactic claim has a tested rule, evidence, a consistency or violation count.
      Every pattern is marked deliberate or incidental.
- [ ] Every hinted driver has a hint chain, strength, counter-signals, alternative explanations, a review question and a status.
- [ ] Stated drivers are kept separate from hinted ones. Contradictions are flagged.
- [ ] No invented response measures. Every [H] is either in the driver table or in Open questions.
- [ ] Every diagram has a key and roughly 12 nodes or fewer.
      Empty sections are removed or marked N/A with a reason.
- [ ] A newcomer could answer:
      Where would I change X? 
      What runs where? 
      What happens if Y fails?
