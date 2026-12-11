# AgriFin PL/SQL

SQL scripts are grouped by their role:

- `schema/` — core AgriFin tables, additive workflow and credit-risk migrations, and
  optional least-privilege app-runtime grants.
- `business_rules/` — authorization, business-rule and audit packages/triggers.
- `etl/` — raw WFP staging tables.
- `analytics/` — forecast persistence and aggregate harvest-price deviation
  views.
- `ai_assistant/` — AI views, farmer-context schema, and read-only role/grants.
- `demo_data/` — synthetic development fixtures and row-count verification.
- `demo_menu/` — SQL*Plus/SQL Developer prompt scripts for the rule demo.

For a fresh development schema, apply the current schema objects in this order:

1. `schema/00-schema.sql`
2. `schema/01-app-auth-tables.sql`
3. `schema/04-credit-risk-migration.sql`
4. `etl/01-wfp-raw-staging.sql`
5. `etl/02-wfp-markets-staging.sql`
6. `etl/03-transform-errors.sql`
7. `analytics/03-maize-predictions.sql`
8. `analytics/04-harvest-price-deviations.sql`
9. `ai_assistant/04-ai-read-only-views.sql`
10. Optionally run `demo_data/06-demo-data.sql` to seed test records.
11. Have a DBA run `ai_assistant/07-ai-security.sql` when provisioning the
    dedicated AI account and role; it revokes old object grants and grants
    `SELECT` only on the curated `V_AI_*` views.
12. `business_rules/08-exceptions-pkg.sql`
13. `business_rules/09-auth-pkg.sql`
14. `business_rules/10-business-rules-pkg.sql`
15. `business_rules/11-business-rule-triggers.sql`
16. `business_rules/15-workflow-pkg.sql`
17. `business_rules/16-admin-pkg.sql`
18. `business_rules/14-demo-menu-pkg.sql`
19. Optionally run `business_rules/13-authenticated-integration-tests.sql` in a
    dedicated development schema to test the full authenticated workflow.

Run the optional demo-data script before installing the business-rule triggers.
The current synthetic fixtures include a loan for an inactive farmer and a
farmer without benchmarked harvests in both latest seasons; the new package
intentionally rejects those as new loan applications.

`00-schema.sql` creates the core schema; do not rerun it against a populated
database. It includes the farmer pseudonym and harvest-season objects,
workflow metadata, `COMMODITY_PRICE_POLICIES`, `HARVEST_SALES`, and the loan
purpose/crop fields, plus the immutable harvest-price deviation event log.
Rejected attempts priced more than 20% above or below the WFP benchmark are
committed to that log independently of the rejected harvest transaction and summarized through
`V_RECENT_HARVEST_PRICE_DEVIATIONS` for the web analytics. Existing schemas
created before the web workflows should run the additive, rerunnable
`schema/02-workflow-columns-migration.sql`, then
`schema/04-credit-risk-migration.sql` before recompiling
`business_rules/10-business-rules-pkg.sql`,
`11-business-rule-triggers.sql`, `15-workflow-pkg.sql`, and `16-admin-pkg.sql`
in that order. Create `analytics/04-harvest-price-deviations.sql` after the
workflow migration and before applying the runtime grants. Run the additive
`etl/03-transform-errors.sql` on both fresh and
existing schemas before running the Big Data ETL; it records malformed source
rows while preserving the original raw snapshots. Skip the workflow migration
on a fresh schema. The credit-risk migration adds repayment schedules and
allocates existing receipts to installments for already disbursed or closed
loans; review it against a development copy before applying it to a populated
schema.
`schema/01-app-auth-tables.sql` is a one-time DDL migration. Before running it
against the live schema, check whether any of its tables already exist:

```sql
SELECT table_name
FROM user_tables
WHERE table_name IN (
    'APP_USERS', 'APP_ROLES', 'APP_USER_ROLES', 'APP_SESSIONS'
)
ORDER BY table_name;
```

Do not rerun the DDL if those tables already exist; compare their definitions
with the script first.

For a least-privilege web runtime account, have a DBA create `AGRIFIN_APP`,
then run `schema/03-app-runtime-grants.sql` as the AgriFin schema owner after
the credit-risk migration creates its reporting views. The script grants
required read access and package execution, but no direct
business-table DML. Set the webapp's `ORACLE_USER=AGRIFIN_APP` and
`ORACLE_SCHEMA_OWNER` to the schema owner. For local class-project development,
the existing `LECTURER` schema-owner account can run the webapp, but it has
broader privileges and should not be used as a production service account.

The AI query planner and `AGRIFIN_AI_READONLY` role are restricted to curated
`V_AI_*` views. Apply `ai_assistant/04-ai-read-only-views.sql` before the
security script. The AI account should have only `CREATE SESSION` and
`AGRIFIN_AI_READONLY`; verify effective grants and deny direct queries to base
tables before claiming view-only compliance.

`ai_assistant/05-ai-farmer-context.sql` is a migration for an older schema that
does not yet have those objects and the `HARVESTS.SEASON_CODE` column; review
the live schema before applying it, and apply it before `04-ai-read-only-views.sql`
when the migration is needed. Review all migration scripts before applying
them to a live schema.
`06-demo-data.sql` is for development/testing, affects only AgriFin tables,
and commits on success. Run it as a standalone script with no unrelated
uncommitted transaction.

The application roles (`FARMER`, `MARKET_OFFICER`, and `SYSTEM_ADMIN`) are
stored in AgriFin tables, not Oracle's `SESSION_ROLES`. This is intentional:
a Python API normally connects through a shared Oracle service account. The
API must authenticate users, store only password hashes, create random
sessions, register only their SHA-256 hashes, and call
`set_current_session`/`clear_current_session` for each pooled database
connection. Keep the service-account credentials on the backend; do not expose
them to the frontend. Grant `EXECUTE` on the auth and business-rule packages
only to the trusted API service account. Do not grant that account direct DML
on `FARMERS`, `HARVESTS`, or `LOANS`; use `AGRIFIN_UTILS_PKG` operations so role,
ownership, and active-farmer checks cannot be bypassed by the application.
The API must also obtain the WFP benchmark from a trusted source rather than
accepting a client-supplied benchmark. Password hashes and session-token hashes
are deliberately excluded from audit values.

Application permissions are enforced both by Django and the PL/SQL packages:

- `FARMER` — view market prices and forecasts, manage only their own harvest
  and loan requests, and view their repayments.
- `MARKET_OFFICER` — verify or reject pending harvests, approve or reject
  pending loans, record receipts for disbursed loans, and inspect flagged
  deviations.
- `SYSTEM_ADMIN` — create linked farmer accounts and staff logins, manage
  account status and role assignments, disburse officer-approved loans, and
  review audit and package/trigger status. Admins can also create harvest
  seasons and set per-commodity price guidance.

`AGRIFIN_UTILS_PKG` exposes farmer harvest and loan operations, the
maximum-loan function, and the rule validators. `AGRIFIN_WORKFLOW_PKG` exposes
loan review, disbursement, harvest verification, and repayment recording.
`AGRIFIN_WORKFLOW_PKG.RECORD_HARVEST_SALE` supports multiple partial sales
against verified inventory and rejects quantities exceeding the remaining
harvest. `AGRIFIN_ADMIN_PKG` exposes app-account creation, farmer onboarding,
role assignment, account activation controls, season creation, and price-policy
upsert. Admin price guidance is separate from WFP observations and actual
sale prices. Loan status transitions are guarded by database triggers and
require the matching active application role.
The current BR3 policy
limits each new loan request independently to 50% of benchmarked harvest value
across the two latest configured seasons; both seasons must contain at least
one benchmarked harvest for that farmer. BR4 validates a supplied rate against
the 15% ceiling; the schema has no risk-tier field, so no tier-based rate is
inferred. The repayment table stores dated amounts only; no outstanding
principal, interest accrual, fee, or overpayment rule is inferred without a
defined repayment policy. The audit triggers cover business and authentication
tables, exclude credential/token hashes, and prevent UPDATE/DELETE of
`TRANSACTION_AUDIT`.
`TRUNCATE` and DDL privileges must still be withheld from application accounts.

For each target schema, run the scripts and verify object status and behavior.
They do not provision application users or sessions. The React/TypeScript
portal and Django API in `../webapp/` implement sign-in, farmer submissions,
Officer review queues, Admin disbursement and account management, repayment
receipts, shared market/forecast analytics, scoped reports, local assistant
access, and an admin view of AgriFin package/trigger status and audit metadata.
Bootstrap accounts still need to be provisioned by a trusted schema owner.
Credit-score history, a repayment schedule/interest allocation policy, and
configurable credit parameters are not modeled by the current schema.

The developer demo menu is in `demo_menu/run_menu.sql`; run it with
SQL*Plus/SQLcl or SQL Developer's Run Script (F5) after compiling
`business_rules/14-demo-menu-pkg.sql`. It calls the existing BR1-BR4
validators and does not insert, update, or commit business records. The
`ACCEPT` prompts are handled by the SQL script because a stored PL/SQL package
cannot read interactive terminal input. This menu is a development/demo aid,
not the authenticated application interface; do not grant its package to the
application service account. Use the authenticated integration script or the
Django portal in `../webapp/` for end-to-end session flows.

The authentication schema seeds role names only; it creates no user accounts.
After compiling the packages and triggers in a development schema, check for
compiler errors and object status with:

```sql
SELECT name, type, line, position, text
FROM user_errors
WHERE name IN (
    'AGRIFIN_EXCEPTIONS_PKG',
    'AGRIFIN_AUTH_PKG',
    'AGRIFIN_UTILS_PKG',
    'AGRIFIN_AUDIT_PKG',
    'AGRIFIN_DEMO_PKG',
    'TRG_VALIDATE_HARVEST_PRICE',
    'TRG_VALIDATE_LOAN_CAP',
    'TRG_VALIDATE_LOAN_RATE',
    'TRG_AUDIT_FARMERS',
    'TRG_AUDIT_HARVESTS',
    'TRG_AUDIT_LOANS',
    'TRG_AUDIT_REPAYMENTS',
    'TRG_AUDIT_APP_USERS',
    'TRG_AUDIT_APP_ROLES',
    'TRG_AUDIT_APP_USER_ROLES',
    'TRG_AUDIT_APP_SESSIONS',
    'TRG_PROTECT_TRANSACTION_AUDIT'
)
ORDER BY name, sequence;
```

`USER_ERRORS` should return no rows, and all five packages plus all triggers
should be `VALID` in `USER_OBJECTS`. Test boundary prices at exactly 80% and
120% of the benchmark, reject values outside that range, test loan requests
against the cap and missing two-season history, and reject interest rates
above 15%. Audit rows are autonomous and persist even if the initiating
transaction is rolled back. After compiling the package and triggers, run
`business_rules/12-business-rule-tests.sql` for the harvest-price, interest-rate,
and missing-farmer validator cases. Loan-cap tests require a farmer with
benchmarked harvests in both latest configured seasons. Run
`business_rules/13-authenticated-integration-tests.sql` in a dedicated
development session for the authenticated end-to-end cases. It creates and
removes temporary farmers, seasons, an app user, role assignment, session,
harvests, and a loan. It commits its setup and cleanup, so run it without
unrelated uncommitted work. Its autonomous, immutable audit records remain as
test evidence even after the temporary data is deleted. The test account uses
a non-login marker and registers a session directly; it is not a real API login
or a production credential.
