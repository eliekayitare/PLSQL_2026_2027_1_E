# AgriFin — Intelligent Micro-Credit & Harvest Valuation for Rwandan Smallholders

**INSY8311 · Database Development with PL/SQL & Big Data Analytics · Final Project (40 marks)**
**Student:** 26478 — Abumukiza Leon Christian · **Instructor:** Elie Kayitare · AY 2026–2027/I

AgriFin links real WFP food-price data to verified farmer harvests and a transparent, PL/SQL-enforced micro-credit workflow. Farmers record harvests benchmarked against market prices and apply for loans capped by their verified production; market officers verify and approve; administrators disburse, configure policy and monitor audit/health. A Python ETL/EDA/ML pipeline loads 157,793 real price observations into Oracle through a PL/SQL `BULK COLLECT`/`FORALL` path, forecasts maize prices, and a local AI assistant answers questions over the data — read-only, by design.

![AgriFin sign-in](Report/image/final_report/app_login.png)

*Sign-in screen (live capture). Authentication is against Oracle-backed application accounts; the browser never connects to Oracle.*

| | |
|---|---|
| **Database** | Oracle XE 21c — 17 core tables (+ auth, staging, prediction, credit-risk tables), packages, triggers, immutable audit |
| **Big Data** | Python/Pandas ETL, read-only EDA notebook, 3-model price forecast persisted to Oracle |
| **Interface** | Option A website: React/TypeScript SPA + Django 5.2 JSON API (Option B PL/SQL demo menu also included) |
| **AI** | Local Ollama assistant — farmer-scoped context + validated read-only analyst queries |
| **Verified** | 48 Big-Data tests + 47 Django tests passing; lint & production build passing; live DB reconciled 12 Dec 2026 |

> **Honest boundaries:** WFP prices are market observations, not guaranteed farm-gate prices. Credit scores/rates are transparent policy rules, not a trained lending model. Farmer/harvest/loan demo records are synthetic and labelled as such; all price findings use real WFP data.

---

## Table of contents

- [Features](#features) · [Users & roles](#users--roles) · [Tech stack](#tech-stack) · [Architecture](#architecture)
- [Repository structure](#repository-structure) · [Data & ETL](#data--etl) · [Database & business rules](#database--business-rules-plsql)
- [Findings & forecast](#findings--forecast) · [AI assistant](#ai-assistant--ask-your-system) · [Screenshots](#interface-screenshots)
- [Setup & running](#setup--running) · [Testing](#testing) · [Challenges we met](#challenges-we-met--and-how-we-fixed-them)
- [Limitations & pending items](#limitations--pending-items-before-demo) · [Demo walkthrough](#suggested-demo-walkthrough) · [Docs & report](#documentation)

## Features

- **Harvest valuation** — farmer-listed prices checked against the WFP district benchmark (or an admin price band), ±20% tolerance, deviations logged immutably
- **Micro-credit workflow** — loan ceiling = 50% of benchmarked harvest value over the two latest configured seasons; officer approval → admin disbursement → flat-interest monthly schedule → repayment allocation to earliest instalments (overpayment rejected)
- **Rules-based credit policy** — score from instalment outcomes (start 650, +10 on-time / −15 late / −50 defaulted, bounds 300–850); base rate 8% + risk premiums, configurable cap ≤15%
- **Partial sales** — multiple sales against verified inventory; gross proceeds = quantity × price/kg (DB CHECK)
- **Market intelligence** — live WFP prices, EDA charts in-portal, district portfolio analytics, scoped CSV report exports
- **Price forecast** — Linear Regression vs Random Forest vs naïve baseline on monthly maize medians; Q1 2027 forecasts persisted in Oracle
- **Role-based access** — Farmer / Market Officer / System Administrator, re-checked in PL/SQL on every mutation; inactive accounts blocked
- **Immutable audit trail** — autonomous triggers record who/what/when with old/new values; audit rows cannot be updated or deleted
- **Ask Your System (AI)** — local LLM answers over database records through validated, read-only paths only
- **Admin platform health** — package/trigger validity, compiler errors and recent audit activity in the portal

## Users & roles

| Role | Can do |
|---|---|
| **Farmer** | View prices/forecasts; record harvests & partial sales; apply for loans; view own schedule/repayments; ask assistant about own records |
| **Market Officer** | Verify/reject harvests; approve/reject loans; record repayments; inspect flagged deviations & analytics |
| **System Administrator** | Disburse loans; manage accounts/roles/sessions; configure seasons, price guides & credit policy; health/audit monitoring; reports |
| **AI Analyst** (system) | Natural-language queries via validated read-only paths; never writes data |

## Tech stack

- **Oracle XE 21c / PL/SQL** — schema, constraints, `AGRIFIN_UTILS_PKG`, `AGRIFIN_WORKFLOW_PKG`, `AGRIFIN_ADMIN_PKG`, `AGRIFIN_AUTH_PKG`, `AGRIFIN_EXCEPTIONS_PKG`, `AGRIFIN_AUDIT_PKG`, 35 valid triggers, views
- **Python 3.11+** — Pandas, `oracledb` (Thin), scikit-learn; ETL, EDA notebook, forecasting, AI CLI, tests
- **Django 5.2** — JSON API (`/api/v1/`), signed HttpOnly session cookie, CSRF, server-side benchmark resolution
- **React + TypeScript + Vite** — role-aware SPA; production build served from Django
- **Ollama (local)** — loopback-only LLM for the assistant paths (`llama3.2:3b` used in testing)

## Architecture

![Architecture](Report/image/final_report/architecture_diagram.png)

*Sources → Python ETL/EDA/ML → Oracle (raw staging + normalised tables + PL/SQL rules + audit) → Django API → React portal. Business rules live in PL/SQL — never in the browser.*

Request trace (loan application): `React → POST /api/v1/farmer/loans → Django api.py (auth + role + form) → services.py → AGRIFIN_UTILS_PKG.APPLY_FOR_LOAN (active? cap? rate?) → triggers re-guard → audit row → JSON back`.

## Repository structure

```text
.
├── Data_Set/                         # untouched WFP source CSVs (real data)
├── Project_Overview_&_Proposal/      # approved one-page proposal (PDF)
├── Final Project Requiremets.pdf     # official INSY8311 specification (40 marks)
├── Report/                           # final report (PDF + MD) and evidence images
│   ├── 26478_Abumukiza_Leon_Christian_Final_Report.pdf
│   └── image/final_report/           # live app screenshots + generated charts/diagrams
├── Agrifin/Final/
│   ├── Big_data/                     # Python: etl/ (transform/load/pipeline), eda_ml/, ai_assistant/, Tests/
│   ├── PLSQL/                        # Oracle scripts: schema/, etl/, business_rules/, analytics/, ai_assistant/, demo_data/, demo_menu/
│   ├── webapp/                       # Django API + portal (see webapp/README.md)
│   └── Agrifin-frontend/             # React/TypeScript SPA (Vite)
└── README.md                         # this file
```

Sub-READMEs: [`PLSQL/README.md`](Agrifin/Final/PLSQL/README.md) · [`webapp/README.md`](Agrifin/Final/webapp/README.md) · [`Big_data/README.md`](Agrifin/Final/Big_data/README.md)

## Data & ETL

**Source:** WFP Rwanda food prices + market registry via HDX — `Data_Set/wfp_food_prices_rwa.csv` (**157,793 observations**, 65 commodities, **15 Jan 2000 – 15 Aug 2026**) and `wfp_markets_rwa.csv` (**320 markets**; only **109** have price observations). UTF-8, RWF, zero missing required date/price values in the checked snapshot. (Proposal corrections: the file starts in 2000, not 2008, and has 65 commodity IDs, not 64.)

**Pipeline** (`Agrifin/Final/Big_data/etl/`):

1. `inspect_wfp_data.py` — profile first (shape, nulls, dates, cardinality, IQR fence) before designing anything.
2. `transform.py` — reads CSVs as text, SHA-256 hashes + source row IDs for provenance, validates dates/prices/coordinates/currency/type and cross-checks each price row against the market registry. Invalid rows → `WFP_TRANSFORM_ERRORS` with reasons (never silently dropped); file-level failures stop the load. Units classified WEIGHT/VOLUME/PACKAGE/COUNT/OTHER; count-unit prices marked non-comparable.
3. **Screening (non-destructive):** comparable prices above **RWF 1,685** (inspection IQR fence) are flagged in `PRICE_OUTLIERS_LOG` — **14,502 (9.19%)** — but *remain* in `FOOD_PRICES`. A flag is a review signal, not proof of error.
4. `load.py` — idempotent dimension `MERGE`s, guarded raw-snapshot merge, then price facts in batches of 1,000 via Oracle PL/SQL: `JSON_TABLE` → `BULK COLLECT` → `FORALL SAVE EXCEPTIONS`, per-row failures captured from `SQL%BULK_EXCEPTIONS`. Python orchestrates; **Oracle performs the bulk load** (course requirement).
5. `pipeline.py` — full load (empty table only, duplicate-guarded) or incremental by latest-`price_date` watermark. *Limitation:* watermark mode cannot see corrected historical rows — needs reconciliation/upsert for those.

![ETL inspection](Report/image/26478_leon_christian_report/000_inspect_wfp_data.png)
*Inspection output: 157,793 × 16, no nulls in required fields, IQR upper fence RWF 1,685.*

![Transform summary](Report/image/26478_leon_christian_report/001_transform.png)
*Transform output: 5 provinces, 109 priced markets, 65 commodities, 157,793 prices, 14,502 flags — all observations retained.*

**Live reconciliation (12 Dec 2026):** `FOOD_PRICES` 157,793 = `WFP_RAW_PRICES` 157,793 · `MARKETS` 320 = `WFP_RAW_MARKETS` 320 · `PRICE_OUTLIERS_LOG` 14,502.

## Database & business rules (PL/SQL)

Core schema `PLSQL/schema/00-schema.sql`: **17 tables** (provinces, districts, markets, categories, commodities, food_prices + indexes, price_outliers_log, farmers, farmer_pseudonyms, harvest_seasons, commodity_price_policies, harvests, harvest_price_deviation_log, harvest_sales, loans, repayments, transaction_audit) with PK/FK/UNIQUE/CHECK constraints. Migrations add app auth (4 tables), workflow columns/sales/policies, credit-risk structures (policy, schedules, allocations, score history) and reporting views. Live schema at verification: **28 AgriFin tables, 35 valid triggers**.

![ER diagram](Report/image/final_report/er_diagram.png)
*Simplified ERD. Raw snapshots (`WFP_RAW_*`) are preserved separately from normalised tables so any row traces to its source.*

| Rule | Enforcement (PL/SQL) | Trigger guard |
|---|---|---|
| **BR1** Only ACTIVE farmers, correct role | `AGRIFIN_AUTH_PKG` (`is_active_farmer`, `require_role`, ownership) | Session checks in mutating procedures |
| **BR2** Listing price in band (admin policy, else WFP benchmark ±20%) | `validate_harvest_price` + deviation logging (autonomous) | `TRG_VALIDATE_HARVEST_PRICE` |
| **BR3** Loan ≤ 50% of benchmarked value, latest 2 seasons | `fn_calc_max_loan` | `TRG_VALIDATE_LOAN_CAP` |
| **BR4** Rate = base + premiums, capped ≤15% | `calculate_credit_metrics`, `CREDIT_RISK_POLICY` | `TRG_VALIDATE_LOAN_RATE` |
| **BR5** Immutable audit of every important change | `AGRIFIN_AUDIT_PKG` (autonomous transactions) | Audit triggers on all financial/auth tables; audit table UPDATE/DELETE blocked |
| **BR6** Score updates from instalment outcomes | Score 650 +10/−15/−50, bounds 300–850, history table | Schedule/allocation triggers |

Workflow (`AGRIFIN_WORKFLOW_PKG`): officer review → admin disbursement (schedule created: principal × (1+rate/100) split monthly) → repayments allocated to earliest instalments, overpayment rejected → partial sales only against verified remaining inventory. State transitions are independently trigger-guarded (`TRG_GUARD_HARVEST_VERIFICATION`, `TRG_GUARD_LOAN_WORKFLOW`).

## Findings & forecast

Read-only EDA lives in `Big_data/eda_ml/eda_and_ml.ipynb` (companion PDF: `Report/eda_and_ml.pdf`).

1. **Coverage is incomplete:** only 109/320 registered markets (34.1%) have prices, unevenly by province — national claims must say "observed markets".
   ![Coverage](Report/image/26478_leon_christian_report/market_coverage_by_province.png)
2. **Maize rose and swung over 26 years:** monthly median from ~RWF 100–200/kg (early 2000s) to 500–700/kg (2020s), with spikes in 2016/2020/2022–23 (6,661 per-kg observations).
   ![Maize trend](Report/image/26478_leon_christian_report/maize_monthly_median.png)
3. **Regional gap ≈22%:** full-period maize medians Northern 232.45 → Southern 283.88 RWF/kg.
   ![Regional medians](Report/image/final_report/maize_regional_median.png)
4. **Q1 Irish potatoes:** Musanze median 141.00 RWF/kg (n=191) vs Huye 176.75 (n=337), 2008–2015.
   ![Potatoes](Report/image/final_report/irish_potatoes_musanze_huye.png)
5. **Flags ≠ errors:** 9.19% of comparable prices exceed the fence yet stay in the facts — analysts must state whether flagged rows are included.

**Forecast** (`ml_prediction.py`): Rwanda monthly median maize price (commodity 51), 294 months, chronological 80/20 split (**59 holdout months**), features = time index + month sin/cos, log-price target.

| Model | MAE (RWF) | RMSE (RWF) | MAPE |
|---|---:|---:|---:|
| **Linear Regression** | **143.02** | **166.65** | **26.06%** |
| Random Forest (300 trees) | 225.01 | 249.10 | 41.85% |
| Naïve-last-value | 242.99 | 268.18 | 45.23% |

![Forecast MAE](Report/image/26478_leon_christian_report/forecast_model_mae.png)

Refit on all data, LR predicts **Q1 2027: Jan 528.41 · Feb 507.35 · Mar 488.19 RWF/kg**; all 9 model/month rows persisted to `MAIZE_PRICE_PREDICTIONS` and shown in-portal. Metrics independently reproduced from the CSV for the final report. *Caveat: best-model MAPE ≈26% — planning aid with wide uncertainty, not a quotation.* Note the conceptual split: **price forecasting is ML; the credit score is rules arithmetic, not a trained model.**

## AI assistant — Ask Your System

Two privacy-scoped paths, one principle: *the model proposes, the validator and Oracle dispose.*

- **Farmer (in-portal):** answers from server-built context containing only the signed-in farmer's records (+ deterministic loan-cap path calling the PL/SQL cap).
- **Staff/CLI analyst** (`Big_data/ai_assistant/ai_chatbot.py`): local Ollama model plans from schema metadata → SQLGlot validation (exactly one `SELECT`; DML/DDL, multi-statements, package calls, system schemas and credential/session tables rejected) → Oracle **read-only transaction** → ≤100 rows → plain-language answer only (no SQL/raw tables shown). Out-of-scope questions get a scope message. Warm answers ≈12s after tuning (model keep-alive, token caps, 300s timeout); cold starts are slower.

Curated `V_AI_*` read-only views are defined in `PLSQL/ai_assistant/04-ai-read-only-views.sql` (6 present live). ⚠️ **Honest status:** live AI-account grant deployment (`07-ai-security.sql`) still needs DBA verification — code validation is not claimed as deployed view-only compliance. See [Limitations](#limitations--pending-items-before-demo).

## Interface screenshots

![Farmer overview](Report/image/final_report/farmer_overview.png)
*Farmer workspace: PL/SQL loan ceiling, harvest/sales tracker (demo data).*

![Markets and forecasts](Report/image/final_report/farmer_markets.png)
*Markets: latest per-kg quotes with observation dates + 9 saved forecasts from Oracle.*

![Analytics](Report/image/final_report/farmer_analytics.png)
*Insights: maize trend, provincial comparison, Musanze vs Huye potatoes.*

![Farmer loans](Report/image/final_report/farmer_loans.png)
*Loan applications + repayment schedule (expected/paid/remaining/status).*

![Officer queue](Report/image/final_report/officer_queue.png)
*Officer review queue with flagged-deviation watch.*

![Admin overview](Report/image/final_report/admin_overview.png)
*Admin overview: 7 users, 39 loans, 157,793 prices, 481 audit events; monitored packages/triggers VALID.*

![Assistant](Report/image/final_report/farmer_assistant.png)
*Assistant: role-scoped context, local model.*

More screens (reports, disbursement, people & access, seasons & price guides, repayments) are in the final report appendix and `Report/image/final_report/`. The Option B PL/SQL menu (`PLSQL/demo_menu/run_menu.sql`, `AGRIFIN_DEMO_PKG`) demos BR1–BR4 in SQL Developer without the website.

## Setup & running

### Prerequisites

- Oracle XE 21c (XEPDB1 in development) with a schema you may create objects in
- Python 3.11+ and Node 20.19+
- Optional, for AI features: [Ollama](https://ollama.com) running locally (loopback only) with a pulled model
- Work on the personal branch: `26478_Leon_Christian_Final_Project` (never push to `main`)

### 1 · Environment variables (names only — never commit values)

Create ignored local env files; **no credential belongs in Git, code, notebooks or screenshots.**

| File | Variables |
|---|---|
| `Agrifin/Final/Big_data/.env` | `ORACLE_USER`, `ORACLE_PASSWORD`, `ORACLE_DSN` (ETL) · `AI_ORACLE_USER`, `AI_ORACLE_PASSWORD`, `AI_ORACLE_DSN`, `AI_ORACLE_SCHEMA`, `OLLAMA_MODEL`, `OLLAMA_BASE_URL` (AI) |
| `Agrifin/Final/webapp/.env` | `DJANGO_SECRET_KEY`, `DJANGO_DEBUG`, `ORACLE_USER`, `ORACLE_PASSWORD`, `ORACLE_DSN`, `ORACLE_SCHEMA_OWNER` |

> Gotcha learned the hard way: an already-set Windows process variable overrides `.env` (`load_dotenv(override=False)`). If settings look right but the connection is stale, check the terminal environment — never print values to debug.

### 2 · Database scripts (fresh schema, in order)

Full notes in [`PLSQL/README.md`](Agrifin/Final/PLSQL/README.md). Summary:

1. `schema/00-schema.sql` → `schema/01-app-auth-tables.sql` → `schema/04-credit-risk-migration.sql`
2. `etl/01-wfp-raw-staging.sql` → `etl/02-wfp-markets-staging.sql` → `etl/03-transform-errors.sql`
3. `analytics/03-maize-predictions.sql` → `analytics/04-harvest-price-deviations.sql`
4. (Optional demo fixtures) `demo_data/06-demo-data.sql` — *before* triggers; fixtures include intentionally ineligible cases
5. `business_rules/08-exceptions-pkg.sql` → `09-auth-pkg.sql` → `10-business-rules-pkg.sql` → `11-business-rule-triggers.sql` → `15-workflow-pkg.sql` → `16-admin-pkg.sql` → `14-demo-menu-pkg.sql`
6. Verify: `SELECT name,type,line,position,text FROM user_errors …` returns no rows for current packages/triggers; check `USER_OBJECTS` statuses.

Existing pre-workflow schemas: run the additive `schema/02-workflow-columns-migration.sql` + `04-credit-risk-migration.sql`, recreate `analytics/04…`, then recompile 10 → 11 → 15 → 16. For a least-privilege runtime account, a DBA creates `AGRIFIN_APP`, then run `schema/03-app-runtime-grants.sql` as schema owner (no direct business-table DML).

### 3 · Load the real data (writes to Oracle — check counts first)

```powershell
C:\Python314\python.exe -m pip install -r Agrifin\Final\Big_data\requirements.txt
C:\Python314\python.exe Agrifin\Final\Big_data\eda_ml\inspect_wfp_data.py   # profile first
C:\Python314\python.exe -m Agrifin.Final.Big_data.etl.pipeline --full        # empty table only
C:\Python314\python.exe -m Agrifin.Final.Big_data.etl.pipeline               # incremental thereafter
```

### 4 · Run the web application (two terminals)

```powershell
# Terminal 1 — Django API (from webapp folder; create .venv + pip install -r requirements.txt first)
Set-Location Agrifin\Final\webapp
.\.venv\Scripts\python.exe manage.py runserver

# Terminal 2 — React/Vite frontend
Set-Location Agrifin\Final\Agrifin-frontend
npm.cmd install        # first time only
npm.cmd run dev
```

Open **http://127.0.0.1:8000/** (keep the `127.0.0.1` spelling in both servers or cookies split). ⚠️ Blank page + `ERR_CONNECTION_REFUSED` for port 5173 almost always means Vite isn't running — start Terminal 2 and reload; the missing `/favicon.ico` log line is unrelated. Production build instead: `npm.cmd run build` writes assets to `webapp/static/portal-ui/`, then serve Django with `DJANGO_DEBUG=False` behind HTTPS.

**Accounts:** the schema seeds role *names*, not users. Bootstrap the first admin as schema owner (hidden password prompt, never commit it):

```powershell
.\.venv\Scripts\python.exe manage.py provision_app_user --username demo_admin --role SYSTEM_ADMIN
```

Then create staff/demo-farmer accounts from the Admin → People & access screen (calls `AGRIFIN_ADMIN_PKG`), or link a FARMER login to an existing ACTIVE farmer with `--farmer-id`. Live development accounts from the demo (`admin`, `officer`, three farmers) authenticate against passwords kept only in the local `.credentials` file — the seed script's old demo password no longer matches the live accounts (verified 401), so re-provision rather than relying on it.

### 5 · AI assistant (optional)

```powershell
ollama serve                                   # Terminal 1 (skip if already a service)
ollama list                                    # confirm the configured model tag is pulled
C:\Python314\python.exe Agrifin\Final\Big_data\ai_assistant\ai_chatbot.py
```

Restart Django after changing the Big Data `.env` so staff-assistant settings reload.

## Testing

Run from the repository root (PowerShell). Results at last verification (12 Dec 2026):

```powershell
C:\Python314\python.exe -m unittest discover -s Agrifin\Final\Big_data\Tests -v   # 48 tests OK
Set-Location Agrifin\Final\webapp
.\.venv\Scripts\python.exe manage.py check                                        # no issues
.\.venv\Scripts\python.exe manage.py test                                         # 47 tests OK
Set-Location ..\Agrifin-frontend
npm.cmd run lint                                                                  # passes
npm.cmd run build                                                                 # passes (tsc + Vite)
git diff --check                                                                  # passes
```

In Oracle, also run `business_rules/12-business-rule-tests.sql`, and — in a **dedicated development schema only** — `business_rules/13-authenticated-integration-tests.sql` (creates/removes fixtures, commits, retains autonomous audit evidence; run with no unrelated uncommitted work). Boundary checks: prices at exactly 80%/120% of benchmark pass, outside fails; loan at/over cap; rate >15% rejected; inactive-farmer and wrong-role cases rejected with PL/SQL errors; audit UPDATE/DELETE blocked.

## Challenges we met — and how we fixed them

| Problem | Diagnosis | Fix |
|---|---|---|
| Inspection script "CSV not found" | Paths depended on the shell's working directory | Resolve `Data_Set` from the script's own location |
| CSV headers ≠ first assumptions | Actual header row differed (and risked being counted as data) | Align parser to inspected headers; header excluded, verified by row counts |
| Proposal vs reality mismatch | Proposal said 2008 start / 64 commodities / "31 outliers" | Re-inspected source: **2000 start, 65 commodities**; replaced outlier idea with documented non-destructive screening |
| First schema too small | Few dimension tables couldn't support credit workflow | Expanded to 17 core tables + staging/auth/credit-risk before loading |
| `DPY-3013` on CLOB bind | Python driver needs explicit CLOB sizing | `cursor.setinputsizes(..., DB_TYPE_CLOB)`, pass JSON string directly |
| `ORA-01460` on large JSON test | Standalone SQL expression ≠ real loader path | Tested the actual `JSON_TABLE` + bulk-collect block on small/empty batches first |
| `ORA-00911` at `%` in `SQL%BULK_EXCEPTIONS` | `%` parsing inside the block | Copied error code/`SQLERRM` to PL/SQL locals before logging rejects |
| Stale credentials despite correct `.env` | Process env overrides `.env` (`override=False`) | Check terminal variables (without printing values); restart process |
| AI: `ORA-01017`, missing-setting errors | Wrong/blank AI env keys or account | Dedicated `AI_ORACLE_*` settings; never the broad owner account as a shortcut |
| AI: `WinError 10061` to Ollama | Model installed ≠ server running | Start Ollama, verify `ollama list` + `/api/tags` |
| AI timeouts (90s) | Cold local inference + two sequential LLM calls | 300s timeout, 30-min keep-alive, token caps, "Thinking locally…" — warm ≈12s |
| Model returned SQL + out-of-scope flag together | Small-model structured-output inconsistency | Treat flag as no-query result, discard SQL, validate-or-reject safely |
| Blank web page | Django debug mode loads React from Vite :5173 — Vite wasn't running | Run both terminals; reload (favicon 404 is a red herring) |
| Loan fixtures rejected by new rules | Seed data included inactive farmer / missing seasons (by design) | Seed demo data *before* triggers; document intentionally-ineligible fixtures |
| Legacy receipts exceed schedule total | Pre-migration synthetic receipts, backfill left unallocated | Left untouched (not silently rewritten); flagged in report §12 |

## Limitations & pending items (before demo)

Stated plainly — these are open, not hidden:

1. **`WFP_TRANSFORM_ERRORS` not yet applied to the live schema** (script exists; current snapshot had 0 DB rejections). Apply `etl/03-transform-errors.sql` before any reload with bad rows.
2. **`13-authenticated-integration-tests.sql` not yet run** — run in a dedicated dev schema; complements the menu + browser invalid-case demos.
3. **Legacy invalid objects remain** in the dev schema (`AGRIFIN_DEMO_PKG` body, `AGRIFIN_ETL_PKG` body, `AGRIFIN_MENU`, `AGRIFIN_VALIDATION_FNS`, 11 legacy `VW_*` views). Current app packages/triggers are VALID (admin health panel: monitored set green); recompile/drop legacy objects for a clean inspection.
4. **AI grant deployment unverified live** — apply `04-ai-read-only-views.sql` (post credit-risk migration) + `07-ai-security.sql` as DBA in dev first; confirm the AI role holds `SELECT` on approved views only and Oracle denies base-table queries.
5. **Deviation-attempt log currently empty** (0 rows live); officer "flagged harvests" count is the per-harvest `deviation_flag`, a different signal. Demo a rejected over-band listing to populate the log live.
6. **Incremental ETL watermark** misses corrected historical rows (see §Data & ETL); **forecast MAPE ≈26%**; **coverage 34.1%** of registered markets.
7. Seed-script demo password no longer matches live accounts (see Setup) — re-provision demo logins before recording the demo video.

## Suggested demo walkthrough

1. **Lineage:** inspection output → transform summary → raw=clean counts (157,793) → one screening-log row.
2. **Rules:** `fn_calc_max_loan` + trigger; submit over-ceiling loan and out-of-band price in-portal → PL/SQL errors + audit/deviation rows.
3. **Workflow:** farmer harvest → officer verify → farmer loan → officer approve → admin disburse → staff repayment → schedule updates.
4. **Intelligence:** Q1 Musanze/Huye chart → forecast table (state MAPE) → one in-scope AI answer + one out-of-scope refusal.
5. **Close:** tests (48 + 47), platform-health screenshot, limitations above, synthetic-data disclosure.

## Documentation

- **Final report (submit):** [`Report/26478_Abumukiza_Leon_Christian_Final_Report.pdf`](Report/26478_Abumukiza_Leon_Christian_Final_Report.pdf) (+ `.md` source, with screenshot appendix)
- **Sub-guides:** [`PLSQL/README.md`](Agrifin/Final/PLSQL/README.md) · [`webapp/README.md`](Agrifin/Final/webapp/README.md) · [`Big_data/README.md`](Agrifin/Final/Big_data/README.md)
- **Specification & proposal:** `Final Project Requiremets.pdf` (sic) · `Project_Overview_&_Proposal/26478_Leon_Christian_Proposal.pdf`

## Authorship note

Individual coursework project (INSY8311, Elie Kayitare). Development used AI assistance for drafting/refinement alongside manual design, coding and verification — disclose per course policy and be ready to explain and modify the system live. No real farmer, lending or credential data is included; demo identities are synthetic. WFP/HDX data remains under its source terms.

