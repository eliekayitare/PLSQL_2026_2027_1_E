# AgriFin Application System and API Design

> **Proposed future design, not an inventory of implemented services.** The
> repository currently contains Oracle PL/SQL and tests, but no Java backend,
> React frontend, or HTTP endpoints. Confirm scope and security choices with
> the professor before implementation.

## Proposed System Shape

```text
React web client
       |
       | HTTPS, access token
       v
Java REST API (proposed Spring Boot)
       |
       | authenticated service call; no browser-to-database access
       v
Oracle application facade and existing PL/SQL rules
       |
       +-- AgriFin tables, views, triggers, audit history
       |
       +-- approved read-only query interface for a later assistant
```

The Oracle database remains the source of truth for existing BR1-BR6 behavior.
The Java API owns web authentication, request shaping, and response formatting;
it must not create a second implementation of loan limits, price thresholds,
credit scoring, or other database business rules.

## First Vertical Slice

1. A Market Officer signs in and records a current market/commodity benchmark.
2. A farmer signs in and submits a harvest through the API.
3. Oracle applies the existing business rules. An outlier remains pending and
   creates a price-deviation alert.
4. The officer reviews the alert and records an approved-exception or rejection
   outcome.
5. The officer completes the allowed harvest decision; the farmer sees the
   updated status, and audit history records protected changes.

This slice demonstrates the database rules through real application identities
without requiring the AI component to be built first.

## Proposed API Surface

All paths below are proposals. They are not currently implemented.

| Method | Path | Role | Purpose |
|---|---|---|---|
| POST | `/api/v1/auth/sessions` | Public entry | Establish an authenticated app session; provider and token format need approval |
| GET | `/api/v1/me` | Any authenticated user | Return the authenticated user's role and permitted profile |
| GET | `/api/v1/markets` | Authenticated users | List active markets |
| GET | `/api/v1/commodities` | Authenticated users | List supported commodities |
| GET | `/api/v1/markets/{marketId}/benchmarks` | Authenticated users | Read permitted benchmark history |
| PUT | `/api/v1/officer/markets/{marketId}/benchmarks/{commodityId}/{date}` | Market Officer | Record or correct a daily benchmark; actor must come from authenticated identity |
| POST | `/api/v1/farmer/harvests` | Farmer | Submit a harvest and return its resulting status and any review reference |
| GET | `/api/v1/farmer/harvests` | Farmer | List only the current farmer's harvests |
| GET | `/api/v1/officer/harvests?status=PENDING` | Market Officer, Admin | List harvests awaiting review |
| GET | `/api/v1/officer/price-alerts?resolution=PENDING` | Market Officer, Admin | List unresolved price alerts |
| POST | `/api/v1/officer/price-alerts/{alertId}/resolution` | Market Officer | Resolve a pending alert as approved exception or rejected |
| PATCH | `/api/v1/officer/harvests/{harvestId}/decision` | Market Officer, Admin | Record the permitted harvest verification/rejection decision |
| POST | `/api/v1/farmer/loans` | Farmer | Submit a loan request; Oracle remains authoritative for eligibility and rate |
| POST | `/api/v1/officer/loans/{loanId}/decision` | Market Officer, Admin | Approve or reject a loan application |
| POST | `/api/v1/officer/loans/{loanId}/repayments` | Market Officer | Record a repayment; this matches the current database authorization rule |
| GET | `/api/v1/farmer/loans` | Farmer | List only the current farmer's loan records |
| GET | `/api/v1/farmer/credit-history` | Farmer | Read the current farmer's score history |
| GET | `/api/v1/admin/audit-events` | System Admin | Review permitted transaction audit records |
| POST | `/api/v1/assistant/questions` | Authenticated user, gated | Ask a read-only, role-scoped assistant question after AI scope is approved |

### Proposed API Behavior

- Return `401` for missing/invalid authentication, `403` for insufficient role,
  `404` for inaccessible or missing records, and a consistent `4xx` business
  error for invalid state transitions.
- Return a conflict response when a record has already been resolved or an
  idempotency key indicates the operation was already applied.
- Return a service error when Oracle is unavailable; never report success after
  a failed database operation.
- Do not accept `recorded_by`, `reviewed_by`, `farmer_id`, or role as trusted
  values from the browser. Derive identity from the authenticated principal
  and enforce ownership server-side.

## Critical Oracle Identity Decision

The current authorization package maps `SYS_CONTEXT('USERENV','SESSION_USER')`
to `USER_ACCOUNTS`. With a normal connection pool, all API requests may use the
same Oracle service account, so the database sees the same `SESSION_USER` for
every farmer and officer. The existing mapping cannot by itself distinguish
those web users.

Before implementing authenticated writes, choose and test a trusted identity
bridge. A candidate is a restricted PL/SQL entry point that sets a protected
Oracle application context from a verified API principal, with the context
cleared/reset when a pooled connection is returned. The browser must never be
able to set that context or choose its role. Review Oracle grants, definer
rights, pooling behavior, auditing, and negative tests before relying on this
design. Do not solve this by trusting a request-supplied username or granting
table access to `PUBLIC`.

## AI and ML Boundary

- **Recommended first AI capability**: retrieval-grounded Q&A over approved
  project/business documentation plus pre-defined, role-authorized aggregate
  data queries.
- The Java API, not the language model, enforces identity and allowed data
  access. The model receives only the minimum permitted result set and source
  references needed to answer.
- Never give the model database credentials or a tool that executes arbitrary
  SQL. Do not treat a prompt instruction as an authorization control.
- If an answer cannot be supported by approved sources, return an explicit
  "not enough approved information" response.
- Predictive ML is a separate later workstream: define the target, approved
  training data, leakage/fairness evaluation, monitoring, and advisory-versus-
  decision policy before building it.
- Do not send farmer national IDs, phone numbers, or identifiable transactions
  to an external model without explicit approval and privacy controls.

## Decisions Before Coding

1. Professor-approved feature list, grading scope, and demo acceptance criteria.
2. App authentication provider, user provisioning, and Oracle identity bridge.
3. Which loan, repayment, reporting, and AI/ML features are in the first app
   milestone.
4. Benchmark provenance requirements and whether the schema must retain source
   notes or evidence.
5. Hosting/network plan for the API, Oracle database, and any model service.

<!-- mermaid-checked: every participant uses `participant Id as "Label"`, no \n in aliases/messages/notes, every alt/opt/loop closed by end, no `:` inside any alias -->
```mermaid
sequenceDiagram
    participant Farmer as "Farmer"
    participant React as "React Client"
    participant API as "Java API"
    participant Identity as "Identity and Role Check"
    participant Oracle as "Oracle Database"
    participant Rules as "PL/SQL Rules and Triggers"
    participant Officer as "Market Officer"

    Farmer->>React: Submit harvest details
    React->>API: POST harvest request
    API->>Identity: Validate token and farmer role
    Identity-->>API: Authenticated farmer identity
    API->>Oracle: Set trusted request context and submit
    Oracle->>Rules: Insert harvest and apply BR1 and BR2
    alt Price is within threshold
        Rules-->>Oracle: Harvest accepted without deviation alert
    else Price is an outlier
        Rules-->>Oracle: Harvest pending with alert
    end
    Oracle-->>API: Resulting status and review reference
    API-->>React: Return harvest status
    React-->>Farmer: Show submission result
    Officer->>React: Open pending review
    React->>API: Request authorized pending alerts
    API->>Identity: Validate officer role
    Identity-->>API: Authenticated officer identity
    API->>Oracle: Read permitted alerts
    Oracle-->>API: Pending alerts
    API-->>React: Return review queue
    Officer->>React: Record alert decision
    React->>API: POST alert resolution
    API->>Identity: Recheck officer authorization
    Identity-->>API: Authorized officer
    API->>Oracle: Resolve alert and record audit
    Oracle->>Rules: Enforce transition and identity rules
    Rules-->>Oracle: Decision and audit saved
    Oracle-->>API: Resolution result
    API-->>React: Return updated review status
```
