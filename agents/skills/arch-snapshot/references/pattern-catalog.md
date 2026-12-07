# Pattern, style and tactic catalog

Use this catalog in Phase 1 (tactic sweep) and Phase 4 (matching). For each entry:
- **Signals:** what to search for.
- **Rule to test:** what must hold in the fact base before you claim the entry.
- **Hints at:** the drivers it suggests.
- **Costs / tensions:** what it usually trades away.

Signals are starting points; confirm each match with the rule. Framework defaults and scaffolding count as **weak** evidence.

---

## 1. Architectural styles

| Style | Signals | Rule to test | Hints at | Costs / tensions |
|---|---|---|---|---|
| **Layered / n-tier** | `controllers/ handlers/` → `services/` → `repositories/ dao/` | No `uses` edges from lower to upper layers; count skip-layer edges | Modifiability, separation of concerns, team familiarity | Pass-through code, performance overhead, anaemic domain |
| **Hexagonal / ports & adapters / clean / onion** | `domain/ core/`, `ports/`, `adapters/ infrastructure/`, interfaces at the edge | The domain imports no framework, ORM or IO libraries; dependencies point inward | Testability, swappable infrastructure, a long-lived domain | Indirection, more types, learning curve |
| **Modular monolith** | One deployable; top-level modules with explicit public APIs (`api.py`, `index.ts`, `internal/`) | Cross-module imports go only through public entry points; data owned per module | Modifiability with low operational cost; a future path to services | Discipline needed; boundaries erode without enforcement (look for arch tests) |
| **Microservices** | Several deployables, a database per service, gateway, service discovery, per-service CI | Separate deployables and data stores; no shared tables; network-only interaction | Independent deployability, team autonomy, independent scaling, fault isolation | Operational complexity, distributed consistency, latency, observability burden |
| **Shared-database integration** | Several services with the same DB URL or schema | Two or more deployables read or write the same tables | Simplicity, reporting needs, legacy constraint | Hidden coupling, schema change blocked by consumers |
| **Event-driven / publish-subscribe** | Kafka, SNS/SQS, RabbitMQ, NATS, EventBridge clients; event schemas; consumers | Producers don't know consumers; async connectors are present | Decoupling, scalability, extensibility, temporal decoupling | Eventual consistency, harder debugging, ordering and duplicate handling |
| **CQRS** | Separate command and query models or handlers, read models, projections | Writes and reads go through distinct models or stores | Read scalability or performance, complex domain | Sync lag, duplication |
| **Event sourcing** | Event store, `apply(event)`, rehydrating aggregates, snapshots | State is derived from an append-only event log | Auditability, temporal queries, a regulatory hint | Schema evolution of events, replay cost, complexity |
| **Pipes and filters / pipeline / ETL** | DAG definitions (Airflow, Dagster, dbt, Beam, Spark), staged transforms | Data flows through independent stages with defined inputs and outputs | Throughput, reprocessing, composability | Latency, error propagation across stages |
| **Plugin / microkernel** | Registries, entry points, `load_plugin`, extension interfaces, dynamic import | Core works without plugins; plugins depend on the core, never the reverse | Extensibility, third-party ecosystem, product-line variability | Versioning of the extension API, testing combinations |
| **Serverless / FaaS** | Lambda/Functions handlers, `serverless.yml`, SAM, function per route | Units deploy and scale per function; state is external | Elastic cost, low operations, spiky load | Cold starts, vendor lock-in, local testing |
| **Client-server / BFF / SPA + API** | Front-end app + API; `bff/` per client | Distinct client deployables talking to an API layer | Multi-channel UX, client-specific optimisation | Duplicated logic across BFFs |
| **Batch / scheduled jobs** | cron, k8s CronJob, schedulers | Time-triggered entry points | Cost efficiency, tolerance of latency | Staleness, failure detection |

---

## 2. Tactics by quality attribute

Each tactic is a deliberate design decision that influences one quality. Record **hits** and **expected-but-absent** items.

### Availability / resilience
| Tactic | Signals | Notes |
|---|---|---|
| Health checks, heartbeat | `/health`, `/ready`, liveness/readiness probes | Probes in k8s are moderate evidence; custom deep checks are strong |
| Timeouts | client timeout config, `context.WithTimeout`, `timeout=` | **Check every outbound client.** Missing timeouts are a common risk |
| Retry with backoff | tenacity, resilience4j, Polly, `retry` decorators, SDK retry config | Watch for retries without idempotency |
| Circuit breaker / bulkhead | resilience4j, Polly, Hystrix, istio outlier detection, separate pools | Strong signal of availability concern |
| Idempotency | idempotency keys, dedupe tables, upserts on message handlers | Required for safe retries and at-least-once delivery |
| Redundancy / replication | replicas > 1, multi-AZ, read replicas, active-passive | Infrastructure-level; check the deploy files |
| Graceful degradation / fallback | fallback handlers, cached responses, feature kill switches | |
| Transactions / outbox / saga | `@Transactional`, outbox table and relay, saga orchestrator | Hints at consistency across services |
| Backups / restore | backup jobs, snapshot policies, PITR config | |

### Performance / scalability
| Tactic | Signals |
|---|---|
| Caching | Redis/Memcached clients, `@Cacheable`, HTTP cache headers, CDN config, memoisation |
| Batching / bulk operations | bulk inserts, batched consumers, DataLoader |
| Async processing / queueing | work queues, background workers, `async`/event loops |
| Concurrency and resource pools | thread or connection pool sizing, worker counts |
| Rate limiting / load shedding / backpressure | limiters, 429 handling, bounded queues |
| Data partitioning / sharding | shard keys, partitioned tables or topics |
| Denormalisation / read models / indexes | materialised views, search indexes (Elasticsearch, OpenSearch), migration indexes |
| Horizontal scaling | stateless services + HPA/autoscaling config |
| Benchmarks / load tests | k6, JMeter, Locust, `bench` dirs: often the only source of **response measures** |

### Security
| Tactic | Signals |
|---|---|
| Authentication | OIDC/OAuth libraries, JWT validation middleware, session management |
| Authorisation | RBAC/ABAC policies, OPA, permission checks, row-level security |
| Input validation / output encoding | schema validators, sanitisers, parameterised queries |
| Secrets management | Vault, cloud secret managers, sealed secrets (and the counter-signal: secrets in repo or config) |
| Encryption | TLS config, mTLS/service mesh, at-rest encryption, field-level encryption |
| Audit logging | audit tables or events, immutable logs → may hint at **compliance constraints** |
| Tenant isolation | `tenant_id` on every query, per-tenant schemas or databases |
| Limit exposure | private subnets, network policies, minimal ingress |

### Modifiability / extensibility
| Tactic | Signals |
|---|---|
| Encapsulation / information hiding | public API files, `internal/` packages, module exports |
| Use an intermediary | gateways, adapters, anti-corruption layers, mediators |
| Restrict dependencies | arch tests (ArchUnit, import-linter, dependency-cruiser, eslint boundaries) — **strong** evidence |
| Defer binding | DI containers, config-driven selection, feature flags, plugin loading |
| Abstract common services | shared libraries, platform SDKs |
| Versioned interfaces | `/v1`, protobuf/Avro schema registries, compatibility checks |

### Testability
| Tactic | Signals |
|---|---|
| Dependency injection / ports | interfaces with fake implementations in tests |
| Test seams / hooks | clock and random abstractions, test-only endpoints |
| Contract tests | Pact, schema compatibility tests |
| Environment reproducibility | docker-compose for tests, testcontainers, fixtures and seeds |

### Observability / operability
| Tactic | Signals |
|---|---|
| Structured logging + correlation IDs | JSON loggers, request-ID middleware |
| Metrics | Prometheus/OpenTelemetry metrics, custom counters |
| Distributed tracing | OpenTelemetry/Jaeger/Zipkin instrumentation |
| SLOs / alerts | SLO files, alert rules, dashboards as code |

### Deployability
| Tactic | Signals |
|---|---|
| CI/CD automation | pipeline definitions with deploy stages |
| Progressive delivery | blue/green, canary, Argo Rollouts, feature flags |
| Infrastructure as code | Terraform, Pulumi, CDK, Helm |
| Backward-compatible migrations | expand/contract migrations, migration tooling |
| Immutable artifacts | container images with pinned digests |

### Interoperability / integrability
| Tactic | Signals |
|---|---|
| Published contracts | OpenAPI/AsyncAPI/protobuf specs |
| Adapters / anti-corruption layer | translation layers around external systems |
| Standard protocols | REST, gRPC, standard formats (FHIR, ISO 20022, EDI) → may hint at **domain constraints** |

---

## 3. Design and integration patterns (only if architecturally significant)

| Pattern | Signals | Hints at |
|---|---|---|
| Repository / Unit of Work | repository classes, session/transaction scopes | Persistence independence, testability |
| Saga (orchestration or choreography) | saga coordinators, compensating actions | Cross-service consistency without distributed transactions |
| Transactional outbox | outbox table + relay or CDC (Debezium) | Reliable event publishing (availability + consistency) |
| Strangler fig | proxy routing old vs new, a legacy module behind a facade | Incremental migration; hints at a **legacy constraint** |
| Anti-corruption layer | translation module around a legacy or external model | Protecting the domain model; external constraint |
| API gateway / BFF | gateway config (Kong, Envoy, API Gateway), BFF services | Cross-cutting auth/rate limits; client-specific needs |
| Sidecar / service mesh | Istio, Linkerd, Dapr sidecars | Uniform resilience, security and observability at the platform level |
| Feature flags / toggles | LaunchDarkly, Unleash, flag config | Deployability, experimentation, trunk-based development |
| Multi-tenancy | tenant resolution middleware, tenant-scoped data | SaaS business model; isolation and security |

---

## 4. Constraint signals

Constraints are decisions forced from outside. Mark each as **stated** (found in docs) or **hinted**.

| Signal | Possible constraint |
|---|---|
| Pinned old runtime or framework, vendored legacy libraries | Legacy platform, upgrade cost, compatibility with clients |
| Single cloud's managed services everywhere; on-prem deploy targets | Vendor or platform mandate; deployment environment |
| Audit logs, data retention jobs, PII encryption, region pinning | Regulatory or compliance (GDPR, HIPAA, PCI, SOX) |
| Specific industry formats or protocols (HL7/FHIR, ISO 20022, EDI) | Domain interoperability mandate |
| Air-gapped builds, internal mirrors, licence scanners | Security policy, licensing policy |
| Monorepo tooling (Bazel, Nx), shared org-wide libraries | Organisational standards |
| CODEOWNERS boundaries that match service boundaries | Team structure shaping the architecture (Conway's law) |

---

## 5. Common counter-signals (absences worth recording)

- Outbound network calls without timeouts or retries → weakens an availability hint; a risk.
- Retries without idempotency on consumers → a correctness risk under at-least-once delivery.
- A cache with no invalidation strategy → a stale-data risk; weakens a consistency hint.
- "Microservices" that share a database → integration coupling; weakens an independent-deployability hint.
- Layer folders with frequent upward imports → layering is nominal; weakens a modifiability hint.
- Auth at the gateway only, with internal services trusting all callers → a hint that security is concentrated at the perimeter.
- No tracing or correlation IDs across async hops → weakens an operability hint for distributed flows.
- Load-tested paths with no recorded thresholds → a performance concern exists but its target is unknown.
