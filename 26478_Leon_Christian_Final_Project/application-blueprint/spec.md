# AgriFin Web Application and AI Assistant

> **Status: Draft for student/professor review. Not approved scope.**
> This draft uses the current Oracle PL/SQL source and the user's stated
> direction (Java backend, React frontend, later AI/ML). It does not claim to
> capture verbal requirements that have not been documented.

## Scope Baseline

- **Discovery method**: Reviewed the production schema, validation package,
  business-rule and authorization triggers, and trigger/authorization tests.
- **Total items discovered**: 13 core business tables in the production schema,
  related PL/SQL packages/triggers/views, and SQL tests. No Java, React, or
  existing HTTP API implementation was found.
- **Items in scope**: One proposed end-to-end web MVP: authenticated role-based
  access, officer benchmark entry, farmer harvest submission, and officer
  review of outlier harvests. Loan and repayment journeys are included as
  follow-on requirements because the database already implements those
  business rules. AI/ML is a later, gated capability.
- **Discovery limitations**: No constitution, clarification record, knowledge
  graph, or research artifacts were found. The proposal and course requirement
  PDFs were not parsed during this draft. The professor's additional verbal
  requirements are not available as a written source.

### Scope Decisions Needed

- [NEEDS CLARIFICATION: What exact additional features and acceptance criteria
  did the professor state verbally, and which belong to the current submission
  versus a later application milestone?]
- [NEEDS CLARIFICATION: Does "AI chatbot that learns from the system" mean a
  read-only assistant grounded in approved documentation and data, predictive
  ML trained on historical data, or both? Which data may it access?]
- [NEEDS CLARIFICATION: What identity provider, deployment environment, and
  user-account model are required for the web application and demonstration?]

## User Scenarios & Testing

### User Story 1 - Review a Submitted Harvest (Priority: P1)

As a farmer, I want to submit my harvest details and see its review status so I
can provide the information needed for a loan application.

**Why this priority**: Harvest submission is the core workflow already
represented by the database and is a foundation for the proposed app.

**Independent Test**: Using a farmer test account, submit an in-range harvest
and an outlier harvest. Verify ownership, saved status, and corresponding
review alert without requiring the loan or AI features.

**Acceptance Scenarios**:

1. **Given** an active farmer and valid market/commodity, **When** the farmer
   submits an in-range harvest, **Then** the harvest is saved and its status is
   shown to that farmer.
2. **Given** an active farmer and a current benchmark, **When** the submitted
   price exceeds the configured deviation threshold, **Then** the harvest
   remains pending and a review alert is visible to an authorized officer.
3. **Given** a harvest owned by another farmer, **When** a farmer requests or
   attempts to change it, **Then** the request is denied and no record changes.

### User Story 2 - Maintain a Daily Benchmark (Priority: P1)

As a Market Officer, I want to record a current market/commodity benchmark so
harvest prices can be compared with an authorized reference.

**Why this priority**: The current WFP feed has no observations within the
three-month freshness window; daily officer benchmarks are the current fallback
for exercising BR2.

**Independent Test**: As an officer, create or correct a benchmark for a
permitted market and commodity, then verify the effective benchmark, identity
stamp, and audit record.

**Acceptance Scenarios**:

1. **Given** an authenticated Market Officer, **When** they record a valid
   benchmark for today, **Then** the value is available to BR2 and the
   submitting identity and change are audited.
2. **Given** a user without the officer role, **When** they try to enter or
   change a benchmark, **Then** the request is denied.
3. **Given** no current benchmark and no fresh WFP observation, **When** a
   harvest is submitted, **Then** the system must not invent a reference price
   or claim that a price comparison occurred.

### User Story 3 - Resolve a Price Alert (Priority: P1)

As a Market Officer, I want to review the context for an outlier and record an
explicit decision so harvest verification follows a traceable workflow.

**Why this priority**: A pending alert requires an authorized, auditable
resolution before an outlier can be verified.

**Independent Test**: Create a test outlier, review its alert, approve or reject
it, and verify that the harvest transition and audit entries match the decision.

**Acceptance Scenarios**:

1. **Given** an unresolved outlier alert, **When** an officer attempts to
   verify its harvest before resolving the alert, **Then** verification is
   denied.
2. **Given** an unresolved alert, **When** an officer records an approved
   exception, **Then** the decision is stamped and the harvest may proceed
   through the permitted verification step.
3. **Given** an unresolved alert, **When** an officer rejects it, **Then** the
   harvest is not presented as verified and the rejection remains auditable.

### User Story 4 - Apply for and Service a Loan (Priority: P2)

As a farmer, I want to apply for a loan based on verified harvests and view
repayment and credit history so I can understand my obligations.

**Independent Test**: Apply for a loan using valid test data, exercise approval
or rejection, record a repayment, and verify the resulting status and credit
history.

**Acceptance Scenarios**:

1. **Given** an active farmer and eligible harvest history, **When** they apply
   within the calculated limit, **Then** an application is recorded with the
   database-calculated interest rate.
2. **Given** a request above the calculated limit, **When** the farmer submits
   it, **Then** the request is rejected with a clear explanation.
3. **Given** an authorized repayment, **When** it fully repays a loan, **Then**
   the loan and credit history reflect the configured repayment rule once.

### User Story 5 - Ask an AgriFin Assistant (Priority: P3, gated)

As an authorized user, I want plain-language explanations or summaries from
approved AgriFin information so I can understand system data without receiving
unauthorized records or fabricated answers.

**Independent Test**: Ask role-appropriate questions against a fixed set of
approved documents and aggregate data; verify access controls, factual
grounding, and safe handling of unsupported questions.

**Acceptance Scenarios**:

1. **Given** an authorized user and an answerable question, **When** they ask
   the assistant, **Then** it returns a response grounded in permitted sources
   and identifies those sources.
2. **Given** a question requiring data outside the user's permissions, **When**
   they ask it, **Then** the assistant does not disclose that data.
3. **Given** an unsupported question, **When** they ask it, **Then** the
   assistant states that it cannot answer from approved sources.

### Edge Cases

- No usable current benchmark exists for a market/commodity.
- A benchmark is stale, future-dated, duplicated, or changed after a harvest
  was submitted.
- An officer attempts to verify an outlier before resolving its alert.
- Two officers update or resolve the same record concurrently.
- An application request is retried after a network timeout and must not create
  duplicate harvests, loans, repayments, or alerts.
- The database is unavailable or a PL/SQL business rule rejects an operation.
- An AI request is unavailable, times out, requests disallowed data, or returns
  an answer unsupported by the retrieved sources.
- A user's app identity differs from the Oracle database account used by a
  pooled backend connection.

## Requirements

### Functional Requirements

- **REQ-001**: The application MUST authenticate users and enforce the
  FARMER, MARKET_OFFICER, and SYSTEM_ADMIN permissions for each operation.
- **REQ-002**: The application MUST show a farmer only that farmer's permitted
  harvest, loan, repayment, and credit-history records.
- **REQ-003**: The application MUST allow an authorized Market Officer to
  record and correct a current market/commodity benchmark and MUST retain the
  actor and audit history.
- **REQ-004**: The application MUST allow an active farmer to submit a harvest
  using a market and commodity available in the system.
- **REQ-005**: The application MUST preserve BR2 behavior: when an applicable
  benchmark is available, an out-of-range harvest remains pending and creates
  a review alert; when no benchmark is available, the application MUST NOT
  imply that validation occurred.
- **REQ-006**: The application MUST allow an authorized officer to review and
  resolve a pending price alert, and MUST prevent verification of an outlier
  before the required resolution.
- **REQ-007**: The application MUST present clear success, validation, access,
  conflict, and database-business-rule outcomes without silently converting
  failures into success.
- **REQ-008**: The application MUST allow farmers to apply for eligible loans
  and MUST preserve the database's loan-limit and interest-rate rules.
- **REQ-009**: The application MUST allow authorized loan decisions and
  repayments, and MUST show the resulting loan and credit-history status.
- **REQ-010**: The application MUST expose audit history only to authorized
  users and MUST retain actor, action, and timestamp for protected changes.
- **REQ-011**: The application MUST keep AI access read-only and limited to
  role-authorized data and approved reference documents; the model MUST NOT
  execute arbitrary SQL or make credit decisions.
- **REQ-012**: Any predictive ML feature MUST be separately approved, evaluated,
  and presented as advisory unless the professor explicitly approves another
  decision policy.
- **REQ-013**: Benchmark provenance MUST be visible to officers and retained
  with the benchmark. The current benchmark table does not store a source
  reference, so adding a source-note or evidence field is a proposed schema
  change requiring approval.

### Key Entities

- **User and role**: A farmer, Market Officer, or system administrator and the
  permissions assigned to that user.
- **Market and commodity**: The location and agricultural product used to
  classify benchmarks and harvests.
- **Daily benchmark**: A date-specific reference price recorded by an
  authorized officer, with provenance to be specified.
- **Harvest**: A farmer's submitted quantity, price, location, date, and review
  state.
- **Price alert**: A benchmark deviation, its review outcome, and reviewer.
- **Loan**: A farmer's requested/approved credit, status, term, and rate.
- **Repayment and credit history**: A payment event and its associated score
  changes.
- **Audit event**: A protected data change with actor, action, time, and
  before/after details.
- **Assistant answer and sources**: A user question, authorized source set,
  response, and grounding references; retention rules need approval.

## Success Criteria

### Measurable Outcomes

- **SC-001**: All defined role-authorization tests pass, including negative
  tests for cross-farmer access and officer/admin-only actions.
- **SC-002**: In the acceptance test, every outlier with an available
  benchmark creates exactly one pending alert and cannot be verified before
  resolution.
- **SC-003**: Every benchmark change and alert decision in the acceptance test
  has the correct actor and timestamp in the audit history.
- **SC-004**: At least 90% of test users complete the benchmark-to-harvest
  review journey without direct database editing or facilitator intervention.
- **SC-005**: In the AI evaluation set, every answer cites approved sources;
  unauthorized-data prompts return no protected data, and unsupported prompts
  are identified as unsupported.
- **SC-006**: The application reports database/network failures as failures
  and does not create duplicate financial or harvest records when the same
  request is retried.

## Assumptions

- The existing Oracle schema and PL/SQL business rules remain the system of
  record; Java services do not reimplement BR1-BR6 independently.
- The preferred future stack is a Java backend and React frontend because the
  user is comfortable with Java. Spring Boot is a proposed default, not yet
  professor-approved.
- A single end-to-end harvest/outlier review workflow is the first useful
  application slice; loan servicing follows.
- A retrieval-grounded, read-only assistant is the safest initial AI scope.
  Predictive ML and model training on production transactions are excluded
  until expressly approved.
- Current test success proves fixture-based behavior, not persistent production
  user mappings or live benchmark coverage.
