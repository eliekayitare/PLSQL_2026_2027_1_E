# AgriFin Web Application

AgriFin uses a responsive React/TypeScript interface, a Django 5.2 JSON API,
and Oracle/PL/SQL for application identity, business rules, state transitions,
and audit. React never connects to Oracle. Django uses the same-origin,
HttpOnly signed session cookie and CSRF-protected API; Oracle stores the
revocable session-token hash and checks the active application role again in
every mutation package.

## Features

- Role-aware Farmer, Market Officer, and System Admin workspaces.
- Farmer-specific harvests, loans, repayments, local market prices, and a
  PL/SQL-calculated loan ceiling.
- Server-resolved WFP harvest benchmarks; BR1-BR4 remain enforced in Oracle.
- Admin-managed harvest seasons and per-commodity minimum, agreed, and maximum
  reference prices, kept separate from observed WFP prices and actual sale prices.
- Verified harvest inventory with multiple partial sale receipts, quantities
  remaining, and gross proceeds per sale and across each lot.
- Loan applications capture the farmer's stated purpose and planned commodity.
- Officer review of pending loan applications and harvest submissions.
- Separate System Admin disbursement of officer-approved loans.
- Staff entry of dated repayment receipts against disbursed loans.
- Admin account creation, synthetic farmer onboarding, role assignment,
  activation/suspension, and active-session revocation.
- Oracle-backed EDA charts, persisted ML forecasts, scoped CSV reports, and
  the role-scoped local AI assistant.
- Admin package/trigger health, compiler errors, and recent audit activity.

Financial records use guarded lifecycle transitions rather than general-purpose
edit/delete endpoints. Repayments are stored as dated receipts. The current
schema has no repayment schedule, fee policy, or principal/interest allocation,
so the portal intentionally does not calculate an outstanding balance or
enforce an invented overpayment rule. BR3's existing loan ceiling is
deterministic: 50% of benchmarked harvest value in the two latest configured
seasons. It is not a learned credit score and does not infer on-time repayment
from dated receipts.

## Database setup

For a fresh schema, run `PLSQL/schema/00-schema.sql` and
`PLSQL/schema/01-app-auth-tables.sql`, then
`PLSQL/schema/04-credit-risk-migration.sql` before compiling the business-rule
packages and triggers. Also run
`PLSQL/etl/03-transform-errors.sql` before loading WFP data so malformed source
rows are recorded instead of aborting the entire transformation.

For an existing AgriFin schema created before the web workflows:

1. As the AgriFin schema owner, run
   `PLSQL/schema/02-workflow-columns-migration.sql`. It is additive and
   rerunnable: it adds workflow metadata, loan purpose/crop columns,
   `COMMODITY_PRICE_POLICIES`, and `HARVEST_SALES`; it does not delete or rewrite
   existing business rows. It also creates the immutable harvest-price
   deviation event log.
2. Review and run `PLSQL/schema/04-credit-risk-migration.sql` in a development
   schema first. It adds repayment schedules and backfills them for existing
   disbursed/closed loans, allocating historical receipts to installments.
3. Run `PLSQL/analytics/04-harvest-price-deviations.sql` to create the aggregate
   view used by the 30-day analytics metric.
4. Recompile `PLSQL/business_rules/10-business-rules-pkg.sql`, then
   `11-business-rule-triggers.sql`, `15-workflow-pkg.sql`, and
   `16-admin-pkg.sql` in that order.
5. Check `USER_ERRORS` and `USER_OBJECTS` for invalid AgriFin objects before
   starting the app.

Do not run the additive migration on a fresh schema whose `00-schema.sql`
already created the workflow columns. These are Oracle DDL scripts, not Django
migrations; do not run `manage.py migrate` for business data.

For local class-project development, the configured `LECTURER` schema-owner
account can run the web app and bootstrap demo logins. This is convenient but
has broad database privileges; do not use it as a production runtime account.
For a restricted runtime account, have a DBA create `AGRIFIN_APP`, then run
`PLSQL/schema/03-app-runtime-grants.sql` as the schema owner and set
`ORACLE_USER=AGRIFIN_APP` plus `ORACLE_SCHEMA_OWNER=LECTURER` in the webapp
environment. The grants allow required reads and package execution, not direct
business-table DML. Run it after the credit-risk migration has created its
reporting views. The grants script does not create the Oracle login.

## Local development

Requirements: Python 3.11+ supported by the installed Django 5.2 release, and
Node.js 20.19+ (the current Vite toolchain also works with Node 26).

From PowerShell:

```powershell
Set-Location Agrifin\Final\webapp
C:\Python314\python.exe -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
Copy-Item .env.example .env
notepad .env
```

Set a fresh `DJANGO_SECRET_KEY`, the local Oracle DSN/user/password, and
`ORACLE_SCHEMA_OWNER` in `webapp/.env`. Keep this file private and untracked.
For a local HTTP demo, set `DJANGO_DEBUG=True`; the signed session and CSRF
cookies are marked secure automatically when debug is false, so a deployed
configuration must use HTTPS.

Install the frontend dependencies from another PowerShell terminal:

```powershell
Set-Location Agrifin\Final\Agrifin-frontend
npm.cmd install
npm.cmd run lint -- --deny-warnings
```

For live frontend development, leave Vite running in that terminal:

```powershell
npm.cmd run dev
```

In the first terminal, start Django:

```powershell
Set-Location Agrifin\Final\webapp
.\.venv\Scripts\python.exe manage.py check
.\.venv\Scripts\python.exe manage.py test
.\.venv\Scripts\python.exe manage.py runserver
```

Open `http://127.0.0.1:8000/`. Django serves the React shell and API; Vite
serves the React modules and proxies `/api/` requests to Django during
development. You can use `http://127.0.0.1:5173/` to preview Vite directly,
but it is the same app, not a second backend or separate login. Prefer the
Django URL for the demo, and use the same host spelling (`127.0.0.1`) in both
URLs so the browser uses the same cookies. For a production/static build
instead, run `npm.cmd run build` in
`Agrifin\Final\Agrifin-frontend`; Vite writes the bundle into
`webapp/static/portal-ui/`. Then run Django with `DJANGO_DEBUG=False` behind
HTTPS and run `manage.py collectstatic` as part of deployment.

## Bootstrap and demo accounts

The database seeds role names, not passwords or users. Before the first web
login, a trusted schema owner can provision a bootstrap account from the
webapp directory. This one-time management command uses direct DML and must
not be exposed through the web runtime account:

```powershell
.\.venv\Scripts\python.exe manage.py provision_app_user --username demo_admin --role SYSTEM_ADMIN
```

Enter and confirm a unique password at the hidden prompt. Sign in with
`demo_admin` and the password you entered. The admin workspace can then create
staff accounts and clearly labeled synthetic demo farmers. A farmer login
created for an existing farmer must be linked to an ACTIVE farmer record with
no existing login. Never label synthetic demo records as real people.

If needed, the trusted bootstrap command can also create a Market Officer or
link a Farmer login to an existing active record:

```powershell
.\.venv\Scripts\python.exe manage.py provision_app_user --username demo_officer --role MARKET_OFFICER
.\.venv\Scripts\python.exe manage.py provision_app_user --username demo_farmer --role FARMER --farmer-id 2
```

Replace `2` with an eligible farmer ID. For staff accounts, omit `--farmer-id`.
The website's admin user-creation actions call `AGRIFIN_ADMIN_PKG`; the
bootstrap command remains reserved for the initial trusted administrator.

## Data, privacy, and limitations

- Farmer reads and CSV exports are scoped to the `farmer_id` linked to the
  authenticated Oracle session. Client-supplied farmer IDs are not trusted.
- Every API mutation requires CSRF and application-role authorization; the
  PL/SQL package independently checks its required role and current record
  state. The audit triggers capture account and business changes.
- Loan review is `PENDING → APPROVED/REJECTED` by a Market Officer.
  Disbursement is `APPROVED → DISBURSED` by a System Admin.
- Harvest verification is `PENDING → VERIFIED/REJECTED` by a Market Officer.
- Payments can be recorded only against a `DISBURSED` loan. The system reports
  payments recorded; it does not claim a computed remaining debt.
- Financial records are not deleted or silently edited through the portal.
- - Shared prices, EDA, saved forecasts, and reports are read from Oracle; there
  are no notebook-fixture fallbacks. Historical EDA supports comparable
  per-kilogram retail commodities available in the WFP data. The persisted ML
  forecast model currently covers maize only; a historical price trend for
  another commodity is descriptive, not an ML forecast.
- Admin-agreed price bands are reference guidance, not a forced sale price;
  actual partial-sale receipts keep the price the farmer reports receiving.
- The built-in `06-demo-data.sql` fixtures are synthetic test records, not
  two-year repayment histories or validated model-training examples. Do not
  present synthetic data as real farmer behavior or use it to imply an
  automated credit decision.
- The AI assistant uses local Ollama. Farmer context is built from that
  farmer's records; staff AI queries use the separately configured read-only
  AI Oracle account. Do not reuse the app account for AI access.   Free-form model answers can take several seconds on CPU.

Configure the assistant separately in `Agrifin/Final/Big_data/.env`, install
the configured local Ollama model if needed, and start `ollama serve` before
the demo. The main webapp's `.env` only controls the application/API database
connection.

## Oracle session handling

Each authenticated request calls `SET_CURRENT_SESSION`, loads the principal
and active application roles from Oracle, then clears the Oracle session
identifier before returning the pooled connection. Sign-in stores a random
token in Django's signed, HttpOnly cookie and stores only its SHA-256 hash in
Oracle. Application passwords are Django password hashes; Oracle credentials,
passwords, and session tokens are not sent to React or written to application
logs.
