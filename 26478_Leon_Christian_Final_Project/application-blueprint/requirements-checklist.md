# Final Project Rubric Completion Checklist

> **Working status as of 2026-12-01.** This maps the supplied INSY8311
> requirements to repository evidence. "Implemented" does not mean the final
> submission package or live demonstration is complete.

## Rubric Status

| Requirement | Current status | Evidence or remaining work |
|---|---|---|
| Approved proposal, real problem, roles, data source, six rules, five questions (2 marks) | **Proposal exists; coverage needs final traceability** | The proposal PDF is in the repository and the topic was presented. Make one matrix mapping its exact six rules and five questions to SQL/tests, notebook charts, and report findings. |
| At least 10 related tables with keys and constraints (5 marks) | **Implemented** | `01_production_schema.sql` defines 13 core tables with PK/FK/check constraints. `Tests/01_prod_check.sql` now checks all 13. |
| PL/SQL rules, roles/access, exceptions, packages, procedures/functions/cursors (12 marks) | **Core implemented and tested; proposal traceability remains** | Packages, validation functions, custom exceptions, and 20 enabled triggers are present. Trigger and authorization tests passed with rollback-only fixtures. Map each exact proposal rule to a test and verify any uncovered rule. |
| Inactive accounts and unauthorized actions blocked in PL/SQL | **Implemented in code; application identity design still required** | Authorization resolves an active `USER_ACCOUNTS` row and role using Oracle `SESSION_USER`. This works for DB-user tests but a Java connection pool shares a service account, so web-user identity needs a trusted bridge before app writes. |
| At least four automatic triggers | **Implemented and tested** | More than four business/audit/authorization triggers are present; the trigger behavior test passed. |
| Important actions audited | **Implemented for current protected records; tested** | Harvest, loan, repayment, benchmark, and price-alert changes have audit triggers. The authorization test now verifies that an alert resolution records actor, old/new values, and the decision. |
| Real public data over 10,000 rows, cleaned through PL/SQL ETL (5 marks) | **ETL changes implemented; isolated Oracle verification pending** | Read-only check of the loaded schema found 157,793 external/raw/staging rows; clean has 157,359; staging has 434 `Price outlier (>50k RWF)` rejects. The updated package detects duplicates by `(date, market_id, commodity_id, category, unit, priceflag, pricetype, currency)` and logs full rejected-row snapshots by run. Fixture, test-schema setup/install scripts, and a guarded final-load script are present. The live package has not been replaced or rerun; compile/test in `AGRIFIN_ETL_TEST` first. The current feed ends 2026-08-15, so do not claim fresh WFP observations. |
| Answer all five proposal questions with charts; report at least three real findings (4 marks) | **Missing** | No notebook, analysis charts, question-to-answer evidence, or documented findings were found. Build these from the loaded real dataset and cite the query/data window behind each finding. |
| Predict a relevant future value, compare two methods, integrate prediction | **Missing** | No forecasting notebook/model or in-system prediction warning was found. Implement two comparable forecasting baselines, evaluate on a held-out period, select/report the better method, and surface its prediction or warning in the system. |
| Natural-language AI over read-only views only (3 marks) | **Partially prepared; chatbot missing** | Role-filtered read-only views exist, but no natural-language interface exists. Implement the required Python notebook or PL/SQL/UTL_HTTP path using only approved read-only views; test grounding, unauthorized questions, unsupported questions, and no-write behavior. |
| Easy interface, choose Option A or B (3 marks) | **Missing** | No website or SQL Developer user-action menu was found. The proposed Java/React app can be Option A only if it calls PL/SQL for business rules; confirm the stack with the instructor if needed. Do not duplicate business rules in Java. |
| Final report, README/screenshots, Jupyter notebook | **Missing/incomplete** | Screenshots exist, but there is no root `README.md`, no `.ipynb`, and the report Markdown is effectively empty; no final report PDF was found. Produce all required deliverables after the findings, prediction, AI, and interface are real. |
| Progressive Git history and correct branch | **Progressive history exists; branch name needs checking** | Recent commits show progressive work, but the current branch is `26478_Leon_Christian_Final_Project`, which does not match the specified example format `student_id_firstname_lastname_project`. Confirm the instructor's exact required branch name and use that personal branch; never push to `main` or create a PR. |
| Live demo and Q&A (6 marks) | **Not yet prepared** | Create a short demo script that proves ETL, one success and one rejection, role enforcement, a trigger/audit event, one data finding/chart, the prediction, and a grounded AI answer. Practice explaining and modifying the code live. |

## Remaining Work - Do This Order

### 1. Finish the PL/SQL and Data Foundation

- [x] Use the WFP observation key `(date, market_id, commodity_id, category,
  unit, priceflag, pricetype, currency)`; treat `price` as the value, not part
  of the key. Reject every row in a repeated key group with a reason that
  distinguishes repeated values from conflicting prices; do not silently pick
  one.
- [x] Add an append-only rejection log containing run ID, source-row snapshot,
  reason, and timestamp.
- [x] Update the production structural check to count all 13 core tables.
- [x] Add and test audit logging for price-alert resolution.
- [x] Add fixture data and regression scripts for identical duplicates,
  conflicting prices, different price types, and history persistence.
- [ ] Run the fixture tests and verify history persists after a second run;
  confirm duplicates/conflicts are rejected and different price types stay valid.
- [ ] Run the full-source tests in `AGRIFIN_ETL_TEST`; the schema
  must be provisioned by a DBA and the SQL package compiled there first.
- [ ] Run ETL and the full SQL test suite against a disposable/test schema;
  verify object validity, trigger status, row counts, and zero fixture residue.
- [ ] Document that WFP has no observations after 2026-08-15 in the available
  feed; retain the freshness guard and do not fabricate officer benchmark data.

### 2. Complete the Data Questions and Prediction

- [ ] Map each of the proposal's five exact questions to its SQL query,
  chart/table, and written answer.
- [ ] Produce at least three evidence-backed findings from the real dataset.
- [ ] In a Jupyter notebook, compare two forecasting methods on the same
  held-out time period using suitable error measures.
- [ ] Integrate the selected forecast into the system as a visible,
  appropriately caveated user warning or insight.

### 3. Complete AI and the User Interface

- [ ] Build the rubric-required natural-language feature over allow-listed,
  read-only views; never let the model execute arbitrary SQL or modify data.
- [ ] Build one interface option. Preferred direction is Java/React as a thin
  website/API over PL/SQL; the database remains authoritative for business
  rules.
- [ ] Resolve the pooled Java database-account identity problem before
  role-protected writes are enabled.
- [ ] Test role separation and ensure personal data is not exposed to the AI
  unless explicitly authorized.

### 4. Package and Demonstrate

- [ ] Create a root `README.md` with setup/run instructions and final screenshots.
- [ ] Produce the required short report PDF: problem, design, data cleaning,
  results, three findings, and prediction.
- [ ] Include the Jupyter notebook and required SQL/application files.
- [ ] Capture proof for every rubric row and rehearse a live demo/Q&A.
- [ ] Push progressive commits to the personal branch only; do not create a PR
  or push to `main`.

## Current Limits to State Honestly

- The BR2 fixture tests passed, but that is not proof of persistent production
  officer mappings or a live benchmark price.
- WFP's latest available observation is 2026-08-15; no data should be
  date-shifted or presented as newer.
- The two unrelated invalid database procedures found during validation are
  `PROC_CALCULATE` and `PROC_DEPARTMENT_EMPLOYEES`; distinguish these from the
  AgriFin objects and do not silently claim the whole schema has zero invalid
  objects.
- Disclose AI assistance truthfully in the submission according to the
  institution's policy.
