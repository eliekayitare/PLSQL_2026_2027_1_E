# AgriFin: Intelligent Micro-Credit and Harvest Valuation for Rwandan Smallholders

## Final Project Report — INSY8311 Database Development with PL/SQL & Big Data Analytics

**Student:** 26478 — Abumukiza Leon Christian
**Course:** INSY8311 — Database Development with PL/SQL & Big Data Analytics
**Instructor:** Elie Kayitare
**Academic year:** 2026–2027, Semester 1
**Project branch:** `26478_Leon_Christian_Final_Project`
**Interface option:** Option A (website calling PL/SQL packages), with the Option B PL/SQL demo menu also implemented
**Report date:** 12 December 2026

> **Evidence statement.** Every number in this report was re-verified on 12 December 2026 against the local CSV files, a fresh re-run of the forecasting code, the automated test suites, the live web application, and read-only queries on the development Oracle schema (XEPDB1). Where a check could not be completed, the report says so explicitly instead of claiming success. Synthetic demonstration farmer data is labelled as such throughout; all market-price findings are derived from the real WFP source data.

---

## Abstract

AgriFin is an Oracle-backed micro-credit and harvest-valuation platform for Rwandan smallholders. It combines 157,793 real World Food Programme (WFP) food-price observations (15 January 2000 – 15 August 2026, 65 commodities, 320 registered markets) with farmer, harvest, sale, loan and repayment workflows. A Python/Pandas pipeline profiles, transforms and loads the data into Oracle through a PL/SQL `BULK COLLECT`/`FORALL` path, preserving raw snapshots and logging rejected and screened rows. Business rules — who may act, harvest-price tolerance, the two-season loan ceiling, interest-rate and credit-risk policy, lifecycle transitions and immutable auditing — are enforced in PL/SQL packages and triggers, not in the browser. A React/TypeScript interface backed by a Django JSON API serves three roles (Farmer, Market Officer, System Administrator). Exploratory analysis shows incomplete and uneven market coverage (only 109 of 320 registered markets have price observations) and persistent regional price differences. A chronological model comparison finds Linear Regression on log-price clearly beats a naïve baseline and Random Forest for forecasting the Rwanda-wide monthly median maize price (holdout MAE 143.02 RWF/kg vs 242.99 for the baseline), producing Q1 2027 forecasts of 528.41, 507.35 and 488.19 RWF/kg, persisted in Oracle. A local, read-only AI assistant answers natural-language questions in two privacy-scoped paths.

**Keywords:** Oracle PL/SQL; ETL; BULK COLLECT; business rules; triggers; audit trail; WFP food prices; price forecasting; role-based access; local LLM.

## 1. Introduction and problem statement

Smallholder farmers in Rwanda sell produce into local markets where prices are rarely published in a form farmers can check before selling, and they typically lack the formal credit history that banks require. The practical consequences are information asymmetry at the point of sale — a farmer cannot easily tell whether an offered price is fair — and exclusion from formal micro-credit because there is no verified record linking production (harvests) to repayment behaviour.

AgriFin addresses both gaps with one system:

1. **Verified production records** — harvests submitted by farmers, benchmarked against WFP market prices and verified by a market officer.
2. **Transparent credit** — loan ceilings derived deterministically from verified harvest value (50% over the two latest configured seasons), a documented interest-rate and credit-risk policy, amortisation schedules, and repayment allocation enforced in PL/SQL.
3. **Market intelligence** — historical WFP prices, district/provincial comparisons, charts and a persisted price forecast, so farmers, officers and administrators reason from the same data.
4. **Accountability** — every important change is written to an immutable audit trail by database triggers.

The system is a coursework prototype running on a development Oracle XE schema. WFP prices are retail/wholesale market observations, not guaranteed farm-gate prices; credit rules are transparent policy arithmetic, not a trained lending model; and the farmer loan/harvest records used in demonstrations are clearly labelled synthetic test fixtures. These boundaries are restated with the relevant results below.

## 2. Objectives and research questions

The approved proposal (*26478_Leon_Christian_Proposal.pdf*) posed five questions. Each is answered in this report and in the running system:

| # | Proposal question | Where answered |
|---|---|---|
| Q1 | Historical average price for Irish Potatoes in Musanze vs Huye District | §8, Figure 7 — Musanze median RWF 141.00/kg (n=191) vs Huye RWF 176.75/kg (n=337), 2008–2015 |
| Q2 | Which farmers are eligible for a micro-loan this month from verified harvests in the last two seasons? | §6 (BR3) and §11 — PL/SQL `fn_calc_max_loan`; portal shows the live ceiling per farmer |
| Q3 | Predicted maize price trend for Q1 2027 (Linear Regression vs last-observation baseline) | §9 — three-model chronological comparison; LR forecasts 528.41 / 507.35 / 488.19 RWF/kg |
| Q4 | Harvest listings flagged for price deviation (>±20%) in the last 30 days | §6 (BR2), `V_RECENT_HARVEST_PRICE_DEVIATIONS`; live deviation-attempt log held 0 entries at verification (12 Dec 2026) |
| Q5 | Outstanding loan portfolio and default rate by district | §8/§11, `V_DISTRICT_LOAN_PORTFOLIO`; live demo-portfolio values in §12 (synthetic data — see caveat) |

Two factual corrections to the proposal were established by inspecting the actual source files and are used throughout: the price file begins on **15 January 2000** (not 2008) and contains **65 distinct commodity IDs** (not 64). The proposal's early outlier description (31 outliers >5× national median) was superseded by the implemented, documented screening rule in §7.

## 3. Users and roles

Access is enforced twice: the Django API authenticates the user and checks the application role, and the PL/SQL package/trigger re-checks role, record state and ownership inside Oracle. Roles are stored in AgriFin tables (`APP_ROLES`, `APP_USER_ROLES`) rather than Oracle `SESSION_ROLES`, because the API connects through a shared Oracle service account; the browser token is random, only its SHA-256 hash is stored in Oracle, and each pooled connection calls `SET_CURRENT_SESSION`/`CLEAR_CURRENT_SESSION` so no identity leaks between requests.

| Role | Capabilities (enforced server-side) |
|---|---|
| **Farmer** | View market prices and forecasts; record harvests (benchmarked server-side, never client-supplied); record partial sales against verified inventory; apply for loans (purpose, target commodity, term); view own loans, repayment schedule and payments; ask the farmer-scoped AI assistant about own records only |
| **Market Officer** | Verify/reject pending harvests; approve/reject pending loans; record repayment receipts against disbursed loans; inspect flagged price deviations and market analytics |
| **System Administrator** | Disburse officer-approved loans; create/link app accounts and synthetic demo farmers; assign roles; activate/suspend accounts and revoke sessions; configure harvest seasons, commodity price guides and credit-risk policy; monitor package/trigger health and audit activity; export scoped CSV reports |
| **AI Analyst** (system role) | Natural-language queries over database records through validated, read-only paths only (§10); never writes data |

Lifecycle separation is deliberate: approval (Officer) and disbursement (Admin) are different steps by different roles, and both are guarded by PL/SQL state-transition triggers, so skipping the web form cannot bypass them.

## 4. System architecture

![Figure 1 — AgriFin architecture](image/final_report/architecture_diagram.png)

*Figure 1: Sources → Python ETL/EDA/ML → Oracle (raw staging + normalised tables + PL/SQL rules + audit) → Django API → React portal; local Ollama AI in two scoped paths. PL/SQL is the authority for business rules.*

Layer responsibilities:

- **Python (Big Data)** — profiling (`inspect_wfp_data.py`), deterministic transformation with provenance (`transform.py`), the Oracle bulk loader (`load.py`), full/incremental orchestration (`pipeline.py`), read-only EDA/forecasting (`eda_ml/`), and the standalone AI analyst (`ai_assistant/`). Python never contains the credit or pricing business rules; it calls PL/SQL packages.
- **Oracle XE 21c / PL/SQL** — schema, constraints, packages (`AGRIFIN_UTILS_PKG`, `AGRIFIN_WORKFLOW_PKG`, `AGRIFIN_ADMIN_PKG`, `AGRIFIN_AUTH_PKG`, `AGRIFIN_EXCEPTIONS_PKG`, `AGRIFIN_AUDIT_PKG`), 35 valid triggers, views, raw staging, rejection/screening logs, forecast persistence and the immutable audit trail.
- **Django 5.2 API** — same-origin JSON endpoints under `/api/v1/`, signed HttpOnly session cookie, CSRF protection, form validation, error mapping from PL/SQL exception codes, and the server-side WFP-benchmark resolution (latest comparable per-kg retail price for the farmer's district/commodity).
- **React/TypeScript SPA (Vite)** — role-aware screens (Overview, Markets & forecasts, Insights & analytics, My harvests, Loan applications, Review queue, Loan disbursement, People & access, Seasons & price guides, Record repayments, Reports & exports, AgriFin assistant). The browser never connects to Oracle.
- **Local AI (Ollama)** — loopback-only local model; farmer questions use server-built context scoped to the signed-in farmer, staff/CLI questions use validated single-`SELECT` queries in read-only transactions with a 100-row cap (§10).

Credentials live only in ignored local `.env`/`.credentials` files and environment variables; no secret appears in source, notebooks, screenshots or this report.

## 5. Database design

The core schema (`PLSQL/schema/00-schema.sql`) defines 17 tables with primary keys, foreign keys, unique constraints and CHECK constraints, normalised so geography, markets, commodities and price facts are stored once and referenced by key. Additive migrations add application authentication (4 tables), raw WFP staging (2 tables), forecast persistence (1 table) and credit-risk structures (policy, schedules, allocations, score history — 4 tables). At live verification the development schema held **28 AgriFin tables** (36 tables in total including 8 unrelated university sample/tooling tables, which AgriFin does not use), 22 views and 35 valid `TRG_*` triggers. One documented gap: `WFP_TRANSFORM_ERRORS` (script `etl/03-transform-errors.sql`) had not yet been applied to the live schema at verification — with zero database rejections in the current snapshot this is latent rather than active, but it must be applied before any reload containing bad rows (§12).

![Figure 2 — Simplified ER diagram](image/final_report/er_diagram.png)

*Figure 2: Core entities and key relationships (simplified). Full DDL: `Agrifin/Final/PLSQL/schema/00-schema.sql` and the migration scripts.*

Key design points:

- **Geography and markets:** `PROVINCES → DISTRICTS → MARKETS`; market geography is validated against the registry during ETL (the transformer observed 5 provinces and 31 districts).
- **Price facts:** `FOOD_PRICES` carries market, commodity, date, RWF price (CHECK > 0), optional USD price, price flag and Retail/Wholesale type; indexes on (market, date) and (commodity, date) support the analytical queries. The commodity's source unit is held on `COMMODITIES` with a `unit_type` classification (WEIGHT/VOLUME/PACKAGE/COUNT/OTHER) and a non-comparable flag for count-based prices.
- **Credit domain:** `FARMERS` (ACTIVE/INACTIVE status), `FARMER_PSEUDONYMS` (random token so AI views need not expose sequential farmer IDs), `HARVEST_SEASONS` (configured date boundaries), `HARVESTS` (listing price, WFP benchmark, deviation flag, verification status), `HARVEST_PRICE_DEVIATION_LOG` (immutable record of rejected over/under-priced attempts), `HARVEST_SALES` (CHECK: gross = quantity × price per kg), `LOANS` (status lifecycle CHECK, purpose, target commodity), `REPAYMENTS`, schedules/allocations and score history from the credit-risk migration, and `COMMODITY_PRICE_POLICIES` (administrator reference bands, kept separate from observed WFP prices and from actual sale prices).
- **Audit:** `TRANSACTION_AUDIT` (table, action, old/new CLOB values, changed_by/at) written by autonomous triggers; a protection trigger rejects UPDATE/DELETE on audit rows. Credential and session-token hashes are excluded from audit values.
- **Raw vs normalised:** `WFP_RAW_PRICES`/`WFP_RAW_MARKETS` preserve source snapshots (with filename, SHA-256 hash and source row IDs) exactly as loaded; normalised tables are built from them, so any loaded or rejected record can be traced back to its source row.

![Figure 3 — Schema creation output](image/26478_leon_christian_report/00-schemas%20creation.png)

*Figure 3: VS Code / Oracle XEPDB1 script output confirming core table and index creation.*

## 6. Business rules in PL/SQL

All proposal rules are enforced in PL/SQL packages and triggers with custom exceptions (`AGRIFIN_EXCEPTIONS_PKG` centralises codes/messages; the API maps them to user-readable errors). The table maps each rule to its mechanism and to independent trigger defence-in-depth.

| Rule | Statement | PL/SQL implementation | Independent guard |
|---|---|---|---|
| BR1 | Only ACTIVE farmers with the FARMER role can submit harvests/loans | `AGRIFIN_AUTH_PKG.is_active_farmer` / `validate_farmer_active`; `require_role`; ownership check `require_farmer_access` | Session-context checks in every mutating package procedure |
| BR2 | Harvest listing price within tolerance of benchmark | `validate_harvest_price` + `LOG_HARVEST_PRICE_DEVIATION`: administrator commodity policy band if configured, otherwise the WFP district benchmark ±20%; out-of-band attempts are committed to the deviation log by an autonomous log before rejection (30-day monitoring via `V_RECENT_HARVEST_PRICE_DEVIATIONS`) | `TRG_VALIDATE_HARVEST_PRICE` (BEFORE INSERT/UPDATE); deviation-log immutability trigger |
| BR3 | Loan ≤ 50% of benchmarked harvest value, two latest configured seasons, both seasons must contain a benchmarked harvest | `fn_calc_max_loan` / `calc_max_loan_core` in `AGRIFIN_UTILS_PKG` | `TRG_VALIDATE_LOAN_CAP` |
| BR4 | Interest = policy base + late/default premiums, capped (policy maximum itself ≤ 15%) | `calculate_credit_metrics` reading `CREDIT_RISK_POLICY`; `validate_interest_rate` | `TRG_VALIDATE_LOAN_RATE` |
| BR5 | Every important change immutably audited (who/what/when, old/new) | `AGRIFIN_AUDIT_PKG.log_change` (autonomous transaction) | Audit triggers on farmers, harvests, loans, repayments, sales, users, roles, sessions, policies, schedules, allocations; `TRG_PROTECT_TRANSACTION_AUDIT` blocks UPDATE/DELETE |
| BR6 | Repayment behaviour updates credit standing | Rules-based score in `calculate_credit_metrics`: start 650; +10 per on-time instalment, −15 per late, −50 per defaulted; bounded 300–850; persisted to score history | Schedule/allocation triggers and audit triggers |

Workflow enforcement (`AGRIFIN_WORKFLOW_PKG`) implements the loan lifecycle: a disbursed loan receives a flat-interest monthly schedule (total due = principal × (1 + rate/100), final instalment absorbs rounding); `allocate_repayment` assigns receipts to the earliest outstanding instalments and rejects amount beyond the scheduled balance (overpayment); `record_harvest_sale` only accepts verified inventory in quantities no greater than what remains and stores gross proceeds = quantity × price/kg. State transitions are independently guarded: `TRG_GUARD_HARVEST_VERIFICATION` allows only PENDING → VERIFIED/REJECTED by an active Market Officer; `TRG_GUARD_LOAN_WORKFLOW` allows PENDING → APPROVED/REJECTED (Officer) and APPROVED → DISBURSED (Admin). In total the trigger file defines over twenty triggers covering validation, transition guards, audit capture for every financial/auth table, audit immutability, and season/policy change guards — well above the four required — and 35 `TRG_*` triggers were VALID in the live schema at verification.

The credit score is deliberately a **transparent rules-based prototype** (default policy: 8% base rate, +0.5 points per late instalment, +2 per defaulted instalment, maximum configurable but never above 15%), reconstructible by hand from instalment outcomes. It is not a trained machine-learning credit model, and no real lending decision should be taken from it.

## 7. Data source, cleaning and ETL

**Source.** World Food Programme Rwanda food prices and market registry via the Humanitarian Data Exchange (`Data_Set/wfp_food_prices_rwa.csv`, `Data_Set/wfp_markets_rwa.csv`). Verified local facts: **157,793 price observations**, **65 commodity IDs** in 8 categories, **320 registered markets**, priced dates **15 Jan 2000 – 15 Aug 2026**, UTF-8, all rows in RWF, zero missing values in required date/price fields in the checked snapshot. Price observations reference only **109 distinct markets**.

![Figure 4 — Source inspection (1)](image/26478_leon_christian_report/000_inspect_wfp_data.png)

*Figure 4: `inspect_wfp_data.py` output — raw structure, shape 157,793 × 16, null check, price statistics. The IQR upper fence (RWF 1,685) motivates the screening threshold below.*

![Figure 5 — Source inspection (2)](image/26478_leon_christian_report/000_inspect_wfp_data_1.png)

*Figure 5: Inspection confirms the date range (2000-01-15 to 2026-08-15), dimension cardinalities (5 provinces, 29 districts in priced data, 109 markets, 65 commodities, 8 categories) and UTF-8 encoding.*

**Transform.** `transform.py` reads both CSVs as text (so the parser controls every conversion), computes SHA-256 file hashes, assigns source row IDs, validates required columns, dates, positive prices, coordinate ranges, currency/type domains, and cross-checks every price row's market against the valid registry (name/geography/coordinates must agree). Invalid rows go to `WFP_TRANSFORM_ERRORS` with source type, filename/hash, row ID and reason; they are never silently dropped, and file-level failures (missing file/columns/unusable registry) still stop the load. Units are classified WEIGHT/VOLUME/PACKAGE/COUNT/OTHER; count-based `Unit` commodities are marked non-comparable.

**Non-destructive screening.** Comparable per-unit prices above **RWF 1,685** (the IQR upper fence found in inspection) are flagged in `PRICE_OUTLIERS_LOG` for review but **remain in `FOOD_PRICES`**: 14,502 flags = 9.19% of normalized prices. (Counting every unit including livestock-per-head gives 20,664 rows above 1,685 RWF; the comparable-only subset is the flagged 14,502.) A flag is a review signal, not proof of error — e.g. the highest raw prices are livestock sold per head, which is exactly why count-unit rows are excluded from the threshold.

![Figure 6 — Transformation summary](image/26478_leon_christian_report/001_transform.png)

*Figure 6: Transformation output — 5 provinces, 29 districts, 109 priced markets, 8 categories, 65 commodities, 157,793 food_prices, 14,502 screening flags; “all source price observations remain in food_prices”.*

**Load (required PL/SQL technique).** `load.py` merges dimensions idempotently (`MERGE`), stores raw snapshots guarded against duplicate complete loads, and inserts price facts in batches of 1,000 through an Oracle PL/SQL block: the JSON payload is parsed by `JSON_TABLE`, `BULK COLLECT` fills PL/SQL collections, and `FORALL SAVE EXCEPTIONS` inserts the batch, with per-row failures captured from `SQL%BULK_EXCEPTIONS` into the rejection log. Python serializes and orchestrates; Oracle performs the bulk load — satisfying the specification that the actual load use PL/SQL. The pipeline (`pipeline.py`) defaults to incremental mode using a max-`price_date` watermark and refuses a full load into a populated table. Known limitation: the watermark cannot detect corrected historical rows on/before the latest loaded date; a reconciliation/upsert is required for such corrections.

![Figure 7 — Bulk load evidence](image/26478_Len_Christian_report/002_load_tests.png)

*Figure 7: Loader run output — 157,793 price rows inserted, 14,502 screening flags recorded, 0 database rejections; loader unit tests pass.*

![Figure 8 — Incremental pipeline evidence](image/26478_Len_Christian_report/003_pipline_tests.png)

*Figure 8: Incremental pipeline run — logs the date-watermark warning, reports no newer rows, totals 157,793 prices / 14,502 flags; pipeline tests pass.*

**Reconciliation (live, 12 Dec 2026).** `FOOD_PRICES` = **157,793** = `WFP_RAW_PRICES` **157,793**; `MARKETS` = **320** = `WFP_RAW_MARKETS` **320**; `PRICE_OUTLIERS_LOG` = **14,502**; `COMMODITIES` = **65**. Raw and clean counts agree exactly; no source price row was lost in loading.

## 8. Answers, charts and findings

The companion notebook `eda_and_ml.ipynb` (saved report: `Report/eda_and_ml.pdf`) runs read-only `SELECT`s over the loaded Oracle data. Three findings are required; five evidence-backed findings are documented here. Each figure caption states what the chart does and does not establish.

### Finding 1 — Coverage is geographically incomplete (limits every national claim)

Only **109 of 320 registered markets (34.1%)** have price observations, unevenly by province (Eastern 31/59 observed; Kigali City 8/34). Any district/national summary therefore describes *observed* markets, not all Rwandan markets — a limitation carried into the portal's analytics wording.

![Figure 9 — Market coverage by province](image/26478_leon_christian_report/market_coverage_by_province.png)

*Figure 9: Registered vs observed markets by province. Grey = registry (320), blue = markets with price observations (109).*

### Finding 2 — Maize prices rose strongly over 26 years with sharp regime swings

Maize (commodity 51, per-kg) has **6,661 observations**. The Rwanda-wide monthly median rises from roughly RWF 100–200/kg in the early 2000s to RWF 500–700/kg in the 2020s, with pronounced spikes (2016, 2020, 2022–23) and falls. This is a 2000–2026 historical pattern in WFP retail/wholesale observations — not a current farm-gate quote and not evidence of cause.

![Figure 10 — Monthly median maize price](image/26478_leon_christian_report/maize_monthly_median.png)

*Figure 10: Monthly median maize price (RWF/kg), 2000–2026. Long-run increase with volatility; historical observations only.*

### Finding 3 — Regional maize medians differ by ~22% (full-period)

Full-period provincial medians for per-kg maize: Northern **232.45**, Kigali City **245.47**, Eastern **250.00**, Western **250.00**, Southern **283.88** RWF/kg — Southern is 22.1% above Northern relative to the Northern median. Independently recomputed from the CSV for this report (Figure 11) and consistent with the saved Oracle EDA. These are whole-period medians, useful for context, not today's district prices.

![Figure 11 — Maize regional medians (recomputed)](image/final_report/maize_regional_median.png)

*Figure 11: Full-period median per-kg maize price by province, recomputed directly from `wfp_food_prices_rwa.csv` on 12 Dec 2026 (n=6,661).*

### Finding 4 (Q1) — Irish potatoes: Huye materially above Musanze (2008–2015)

For *Potatoes (Irish)*, KG (commodity 148): **Musanze** median **RWF 141.00/kg** (mean 144.17, n=191) vs **Huye** median **RWF 176.75/kg** (mean 178.43, n=337), observations spanning 2008–2015 in both districts. Huye's median is about 25% above Musanze's. Recomputed from the CSV for this report; the portal's Insights screen plots the same monthly medians in-app (§11).

![Figure 12 — Irish potatoes Musanze vs Huye](image/final_report/irish_potatoes_musanze_huye.png)

*Figure 12: Irish-potato (KG) Musanze vs Huye — median and mean RWF/kg with observation counts; historical WFP observations, 2008–2015.*

### Finding 5 — Screening flags concentrate in a minority of comparable observations

14,502 of 157,793 comparable prices (9.19%) exceed the RWF 1,685 screening fence yet remain in the fact table (§7). Analysts must therefore decide explicitly — per question — whether flagged-but-retained observations belong in an average, and say so; the AI views expose a screening summary for exactly this reason.

## 9. Prediction: maize price forecasting with model comparison

**Task.** Predict the Rwanda-wide **monthly median retail price of maize (commodity 51, RWF/kg)**. Monthly medians (294 months, Jan 2000–Aug 2026) are ordered chronologically and split **80/20** (235 train / **59 holdout** months, Oct 2021–Aug 2026) — never randomly shuffled, so no future information leaks into training. Features are a time index plus cyclical month sin/cos terms. Linear Regression and Random Forest (300 trees, min leaf 5, seed 42) are fitted to **log(price)** and exponentiated back; the naive baseline repeats the last training median. The winning method is refitted on all data to forecast Jan–Mar 2027, and all nine model/month forecasts with holdout metrics are persisted to `MAIZE_PRICE_PREDICTIONS` via `MERGE` (accessible in the portal Markets screen, which showed “Saved forecasts: 9”).

| Model | Holdout MAE (RWF) | Holdout RMSE (RWF) | Holdout MAPE | Holdout months |
|---|---:|---:|---:|---:|
| Linear Regression | **143.02** | **166.65** | **26.06%** | 59 |
| Random Forest | 225.01 | 249.10 | 41.85% | 59 |
| Naive-last-value | 242.99 | 268.18 | 45.23% | 59 |

These metrics were **independently reproduced** for this report by calling `forecast_maize_prices` on CSV-derived monthly medians: LR MAE 143.02 / RMSE 166.65 / MAPE 26.06%, RF 225.01 / 249.10 / 41.85%, naive 242.99 / 268.18 / 45.23% — identical to the saved Oracle rows (verified live in `MAIZE_PRICE_PREDICTIONS`, 9 rows, training end Aug 2026).

![Figure 13 — Holdout MAE comparison](image/26478_leon_christian_report/forecast_model_mae.png)

*Figure 13: Chronological-holdout MAE (lower is better). Linear Regression beats both the baseline and Random Forest on this holdout.*

**Q1 2027 forecasts (Linear Regression, refit on all data):** January **RWF 528.41/kg**, February **RWF 507.35/kg**, March **RWF 488.19/kg** (naive: 555.56 flat; Random Forest: 583.64 / 551.10 / 538.11). Honest reading: even the best model has MAPE ≈ 26% on the holdout, the series is spike-driven, and features contain no weather, supply or policy inputs. The forecasts are planning aids with wide uncertainty — not quotations, guarantees, or farm-gate prices — and the portal labels them as saved model output from Oracle, distinct from observed prices.

## 10. Ask Your System (AI interface)

AgriFin implements the natural-language requirement in two distinct, privacy-scoped paths sharing one safety principle: **the model proposes, the validator and Oracle dispose — the LLM never writes to the database.**

**Path A — signed-in farmer (in-portal assistant).** The question is answered from server-built context containing only that farmer's own records (harvests, sales, loans, schedule, ceiling), with a deterministic loan-cap answer path that calls the same PL/SQL cap function. A farmer cannot ask about another farmer through this path.

**Path B — standalone/staff analyst.** A local Ollama model (`llama3.2:3b` in testing) receives live schema metadata, returns a structured query plan, and the code then: parses with SQLGlot; allows exactly one `SELECT`; rejects DML/DDL, multiple statements, package calls, system schemas and blocked objects (credential/session tables and the internal DB-tools log are excluded from discovery); executes in an Oracle **read-only transaction**; caps context at **100 rows**; and shows the user only the plain-language answer. Out-of-scope questions (e.g. “How many countries are there in the world?” on a Rwanda-only dataset) return a scope message instead of a fabricated answer. Earlier live checks answered “How many markets do we have?” → 320. Latency tuning (30-minute model keep-alive, capped output tokens, 300 s timeout) brought warm answers to ≈12 s; cold starts remain slow and the model classifies probabilistically, so tests keep permanent in-scope/out-of-scope cases.

**Views and honest status.** Curated read-only views are defined in `04-ai-read-only-views.sql` (`V_AI_FOOD_PRICES`, `V_AI_MARKETS`, `V_AI_SCREENING_SUMMARY`, `V_AI_MAIZE_PREDICTIONS`, `V_AI_MARKET_INTELLIGENCE`, `V_AI_FARMER_ELIGIBILITY`, `V_AI_DISTRICT_LOAN_PORTFOLIO`, `V_AI_BUSINESS_RULES`); six `V_AI_*` views were present live at verification, plus `V_LOAN_REPAYMENT_STATUS` and `V_DISTRICT_LOAN_PORTFOLIO` used by Path B's named-balance query. The current CLI instead introspects queryable schema objects minus blocked names, so live AI-account grants were **not** re-verified in this reporting pass and the report does not claim deployed view-only grant compliance. Before the demo, apply `07-ai-security.sql` as DBA in a development schema, confirm the AI role holds `SELECT` only on approved views, and confirm Oracle itself denies base-table queries — code validation alone is not the security boundary (§12).

## 11. Easy interface (Option A website, plus Option B menu)

The specification allows either a website **or** a PL/SQL menu; AgriFin implements both. The authenticated portal is the primary interface (React/TypeScript + Django JSON API + PL/SQL); `demo_menu/run_menu.sql` with `AGRIFIN_DEMO_PKG` provides the SQL Developer / `DBMS_OUTPUT` BR1–BR4 walkthrough for viva demonstration.

![Figure 14 — Sign-in screen](image/final_report/app_login.png)

*Figure 14: AgriFin sign-in (live capture, 12 Dec 2026). Authentication is against Oracle-backed app accounts; the browser receives only a signed HttpOnly cookie.*

![Figure 15 — Farmer overview](image/final_report/farmer_overview.png)

*Figure 15: Farmer workspace — PL/SQL-computed loan ceiling (RWF 1,849,750 for this demo farmer = 50% of benchmarked two-season harvest value), open requests, harvest records, sales proceeds and payments recorded, with season-by-season field-to-market tracker. Demo data.*

![Figure 16 — Markets & forecasts](image/final_report/farmer_markets.png)

*Figure 16: Markets screen — 50 comparable per-kg retail quotes shown, 9 saved forecasts loaded from Oracle, WFP source labelling. Quotes are the newest observation per market/commodity, so a “latest” price can be historical (dates shown).*

![Figure 17 — Insights & analytics](image/final_report/farmer_analytics.png)

*Figure 17: Analytics — monthly median trend, latest-month provincial comparison, and the Musanze vs Huye Irish-potato monthly medians (Q1) computed from Oracle.*

![Figure 18 — Farmer harvests](image/final_report/farmer_harvests.png)

*Figure 18: Harvest inventory — total/sold/remaining quantities, gross proceeds, listing vs WFP benchmark, verification status. Partial sales accumulate against verified lots.*

![Figure 19 — Farmer loans](image/final_report/farmer_loans.png)

*Figure 19: Loan applications with purpose/crop, rates and lifecycle states, above the repayment schedule (expected/paid/remaining/status per instalment). “Peak demo”/“Synthetic demo” purposes mark the non-real fixtures.*

![Figure 20 — Review work queue (Officer)](image/final_report/officer_queue.png)

*Figure 20: Market Officer queue — pending loans/harvests (0/0 at capture; all reviewed), flagged-harvest watch with listing/benchmark detail. Decisions call PL/SQL workflow procedures and are audited.*

![Figure 21 — Admin overview & platform health](image/final_report/admin_overview.png)

*Figure 21: System Administrator overview — 7 application users, 39 loan records, 157,793 WFP price observations, 481 audit events; platform-health panel reports its monitored AgriFin packages/triggers VALID with 0 compiler errors (see §12 for the full-schema nuance).*

![Figure 22 — AgriFin assistant](image/final_report/farmer_assistant.png)

*Figure 22: Assistant screen — role-scoped context note (“farmer questions stay limited to your records”), starter questions, local-model labelling.*

Remaining role screens (farmer reports; admin disbursement, people & access, seasons & price guides, repayments, reports; officer overview/markets/repayments) are reproduced in Appendix A. All screens were captured from the running application against the live development schema on 12 December 2026; no credential is visible in any screenshot.

## 12. Testing and verification

**Fresh local verification (12 December 2026, this machine):**

| Check | Command | Result |
|---|---|---|
| Big Data / ETL / ML / AI unit tests | `python -m unittest discover -s Agrifin\Final\Big_data\Tests -v` | **48 tests, OK** |
| Django system check | `manage.py check` | **No issues** |
| Django portal tests | `manage.py test` | **47 tests, OK** |
| Frontend lint | `npm run lint` (oxlint) | **Passed** |
| Frontend production build | `npm run build` (tsc + Vite) | **Passed** (2,213 modules; assets written to `webapp/static/portal-ui/`) |
| Forecast reproduction | `forecast_maize_prices` on CSV medians | Metrics/forecasts identical to saved Oracle rows (§9) |
| Live logins | API login for admin / officer / 3 farmers | All authenticated with correct roles; farmer records correctly scoped |

**Live Oracle verification (read-only queries, 12 Dec 2026):** `FOOD_PRICES` 157,793 = `WFP_RAW_PRICES` 157,793; `MARKETS`/`WFP_RAW_MARKETS` 320/320; `PRICE_OUTLIERS_LOG` 14,502; `FARMERS` 9; `HARVESTS` 52; `HARVEST_SALES` 70; `LOANS` 39 (APPROVED 13, DISBURSED 13, CLOSED 10, REJECTED 3, PENDING 0); `REPAYMENTS` 87; `TRANSACTION_AUDIT` 481 rows (matching the admin dashboard); `MAIZE_PRICE_PREDICTIONS` 9 rows with exactly the §9 values; instalment statuses across 276 schedule rows: PAID 195, PAID_LATE 19, DEFAULTED 38, OVERDUE 1, PARTIAL 4, PENDING 19. District demo portfolio (`V_DISTRICT_LOAN_PORTFOLIO`, synthetic seed data — **not** real credit risk): Bugesera 13 loans (principal RWF 3,726,000), Gatsibo 12 (RWF 2,497,000), Kayonza 12 (RWF 1,133,000), all other districts 0; defaulted-loan counts 4/3/2 respectively, reflecting deliberately seeded default histories. Deviation-attempt log (`HARVEST_PRICE_DEVIATION_LOG`): 0 rows in total and in the last 30 days at verification; the officer dashboard's “flagged” count (1) is the `deviation_flag` on harvests, a different signal.

**Object-validity nuance (stated plainly).** The admin platform-health panel monitors an expected set of 38 current packages/triggers and reported all valid, 0 compiler errors — consistent with the direct scan showing every `TRG_*` trigger VALID (35) and the six application packages (specs and bodies for Utils, Workflow, Auth, Admin, Exceptions, Audit) VALID. A full-schema scan also found five legacy objects still INVALID from earlier iterations (`AGRIFIN_DEMO_PKG` body, `AGRIFIN_ETL_PKG` body, `AGRIFIN_MENU`, `AGRIFIN_VALIDATION_FNS` spec/body) and eleven legacy `VW_*` views invalid; the current portal does not depend on them, but they should be recompiled or dropped before submission so the schema is clean under any inspection.

**Not yet verified — do not claim otherwise:**

1. `13-authenticated-integration-tests.sql` has not been run in its dedicated development session (it creates/removes fixtures and leaves autonomous audit evidence). Run it before the demo; complement it with the BR1–BR4 menu walkthrough and one browser invalid-case (e.g. over-ceiling loan, out-of-band listing price) showing the PL/SQL error.
2. `etl/03-transform-errors.sql` is not yet applied live (`WFP_TRANSFORM_ERRORS` absent). Apply it before any reload; the current snapshot needed no rejection rows (0 database rejections).
3. AI least-privilege grants (§10) and Oracle-level denial of base-table queries remain unverified live.
4. Two legacy synthetic receipts on an older demo loan exceed its scheduled total and remain unallocated from the backfill; they were left untouched rather than rewritten. Review/repair with the lecturer's guidance if time permits.
5. Saved EDA/forecast snapshots are dated; re-running the notebook refreshes them (the §9 reproduction shows they still match the CSV).

## 13. Limitations and risks

- **Coverage:** 65.9% of registered markets have no price observations; findings generalise only to observed markets/commodities.
- **Prices are observations, not offers:** WFP retail/wholesale medians (sometimes years old for a given market/commodity — dates are displayed in-portal) must not be presented as today's farm-gate price.
- **Forecast uncertainty:** best-model MAPE 26% on the holdout; spikes dominate; no exogenous drivers. Forecasts must carry their training-end date and metric context wherever shown.
- **Rules-based credit:** the score/rate policy is transparent arithmetic over synthetic histories, not validated lending practice; demo defaults were seeded to exercise the rules.
- **Incremental ETL:** date-watermark mode misses historical corrections (§7).
- **Local AI:** probabilistic classification and CPU latency; security rests on Oracle grants + SQL validation + read-only transactions, and the grant step is still open (§10).
- **Prototype tenancy:** the development schema-owner account runs the demo locally for convenience; production would require the least-privilege `AGRIFIN_APP` runtime grants already scripted (`03-app-runtime-grants.sql`) and HTTPS cookies.

## 14. Conclusion

AgriFin delivers the full specification chain end-to-end: a 28-table AgriFin Oracle schema (17 core) with keys and constraints; real WFP data (157,793 rows) loaded through PL/SQL `BULK COLLECT`/`FORALL` with raw preservation, non-destructive screening and rejection logging; six proposal business rules plus workflow and credit-risk policy enforced in packages and 35 valid triggers with custom exceptions and an immutable audit trail; role-based access re-checked in PL/SQL; evidence-backed findings and charts; a three-model chronological forecast comparison with persisted predictions; a dual-path local AI assistant; and an Option A React/Django portal (with the Option B PL/SQL menu retained). Fresh verification on 12 December 2026 (48 + 47 automated tests, lint/build, live logins, screenshots and read-only DB reconciliation) supports the claims above, with the remaining pre-demo actions listed honestly in §12. The student must be able to explain and modify this system live — Appendix D provides the walkthrough.

## 15. References

1. Kayitare, E. *INSY8311: Database Development with PL/SQL & Big Data Analytics — Final Project Specification*, 2026–2027/S1 (40-mark rubric; submission, branching and demo rules).
2. Abumukiza Leon Christian (26478). *AgriFin Proposal* (`Project_Overview_&_Proposal/26478_Leon_Christian_Proposal.pdf`) — problem, roles, BR1–BR6, questions Q1–Q5.
3. World Food Programme / Humanitarian Data Exchange. *WFP Food Prices — Rwanda* (`wfp_food_prices_rwa.csv`, `wfp_markets_rwa.csv`; https://data.humdata.org/dataset/wfp-food-prices).
4. Oracle Database XE 21c documentation — PL/SQL packages/triggers, `BULK COLLECT`/`FORALL SAVE EXCEPTIONS`, `JSON_TABLE`, autonomous transactions.
5. Project source guides in-repo: `PROJECT_JOURNEY_AND_REPRODUCTION_GUIDE.md`, `AGRIFIN_VIVA_STUDY_GUIDE.md`, `Agrifin/Final/PLSQL/README.md`, `Agrifin/Final/webapp/README.md`, `Agrifin/Final/Big_data/README.md`; companion EDA report `Report/eda_and_ml.pdf`.

## Appendix A — Remaining interface screens

![Figure A1 — Farmer reports](image/final_report/farmer_reports.png)

*Figure A1: Farmer Reports & exports — scoped CSV report catalogue (harvest, sales, loan, repayment reports scoped to the signed-in farmer).*

![Figure A2 — Admin disbursement](image/final_report/admin_disburse.png)

*Figure A2: Loan disbursement queue (System Administrator) — only APPROVED loans can be disbursed, by this role.*

![Figure A3 — Admin people & access](image/final_report/admin_people.png)

*Figure A3: People & access — account creation/linking, role assignment, activation and session revocation (passwords never displayed).*

![Figure A4 — Admin seasons & price guides](image/final_report/admin_policies.png)

*Figure A4: Seasons & price guides — harvest-season configuration and administrator commodity reference bands, separate from WFP observations.*

![Figure A5 — Admin repayments](image/final_report/admin_repayments.png)

*Figure A5: Record repayments (staff) — dated receipts against DISBURSED loans only, allocated in PL/SQL.*

![Figure A6 — Admin reports](image/final_report/admin_reports.png)

*Figure A6: Reports & exports for administrators, plus audit/platform-health context.*

![Figure A7 — Officer overview](image/final_report/officer_overview.png)

*Figure A7: Market Officer overview.*

![Figure A8 — Officer markets](image/final_report/officer_markets.png)

*Figure A8: Markets & forecasts as seen by the Market Officer (shared read views).*

![Figure A9 — Officer repayments](image/final_report/officer_repayments.png)

*Figure A9: Record repayments as seen by the Market Officer.*

## Appendix B — Reproduction (setup and demo commands)

Prerequisites: Oracle XE 21c reachable on the configured DSN with the schema scripts applied in the order in `Agrifin/Final/PLSQL/README.md` (including `etl/03-transform-errors.sql` before first load — see §12); Python 3.11+; Node 20.19+; local Ollama for the AI paths. Credentials only in ignored local env files.

```powershell
# Big Data tests + ETL (check DB counts before any load; pipeline writes to Oracle)
C:\Python314\python.exe -m unittest discover -s Agrifin\Final\Big_data\Tests -v
C:\Python314\python.exe -m Agrifin.Final.Big_data.etl.pipeline          # incremental
C:\Python314\python.exe Agrifin\Final\Big_data\eda_ml\inspect_wfp_data.py

# Web application: two terminals, then open http://127.0.0.1:8000/
.\Agrifin\Final\webapp\.venv\Scripts\python.exe .\Agrifin\Final\webapp\manage.py runserver
Set-Location Agrifin\Final\Agrifin-frontend; npm.cmd run dev

# Checks
.\Agrifin\Final\webapp\.venv\Scripts\python.exe .\Agrifin\Final\webapp\manage.py check
.\Agrifin\Final\webapp\.venv\Scripts\python.exe .\Agrifin\Final\webapp\manage.py test

# Standalone AI analyst (Ollama running locally)
C:\Python314\python.exe Agrifin\Final\Big_data\ai_assistant\ai_chatbot.py
```

## Appendix C — Rubric evidence map (40 marks)

| Component (marks) | Evidence in this submission |
|---|---|
| Proposal (2) | Approved one-page proposal PDF in repo; problem/roles/rules/questions/real data (§2) |
| Database design (5) | 17 core + 11 supporting AgriFin tables, PK/FK/CHECK/UNIQUE, indexes, raw staging; ERD Figure 2 (§5) |
| Business rules, roles & access (12) | Six packages, BR1–BR6 + workflow/credit policy, 35 valid triggers, custom exceptions, immutable audit (§6, §12) |
| Real data loaded & cleaned (5) | 157,793 WFP rows via PL/SQL `BULK COLLECT`/`FORALL`; screening + rejection logging; reconciliation (§7, Figures 4–8) |
| Answers, charts, findings & prediction (4) | Q1–Q5 answered; 5 findings with charts; 3-model comparison, persisted forecasts (§8–§9) |
| Ask Your System AI (3) | Two scoped local-LLM paths, SQLGlot validation, read-only transactions, row caps (§10) — grant deployment still to verify (§12) |
| Easy interface (3) | Option A React/Django portal, role-aware screens (§11, Appendix A) + Option B PL/SQL menu |
| Final demo (6) | Appendix D walkthrough; student to demonstrate and modify live code |

## Appendix D — Suggested live demonstration (viva walkthrough)

1. **Data lineage (2 min):** inspect output (Figs. 4–5) → transform summary (Fig. 6) → raw-vs-clean counts query (157,793 = 157,793) → one screening-log row explained as non-destructive.
2. **Rules (3 min):** open `10-business-rules-pkg.sql` (`fn_calc_max_loan`) beside `TRG_VALIDATE_LOAN_CAP`; submit an over-ceiling loan in the portal and show the PL/SQL error; submit an out-of-band listing price and show the deviation-log entry; show an audit row and the UPDATE/DELETE protection trigger.
3. **Workflows (2 min):** farmer submits harvest → officer verifies → farmer applies → officer approves → admin disburses → staff records repayment → schedule allocation updates; emphasise role checks at each hop.
4. **Intelligence (2 min):** analytics Q1 chart; forecast table (LR vs naive vs RF, MAPE caveat); one in-scope AI question and one out-of-scope refusal; state the open grant-verification step honestly.
5. **Close (1 min):** test results (48 + 47, lint/build), platform-health screenshot, limitations (§13), synthetic-data disclosure.

## Academic-integrity and authorship note

This report and parts of the current codebase were prepared/refined with AI assistance during development. The student must review this text against the course policy, correct the proposal's tool-usage statement if required, and be able to explain, defend and modify every claim below during the individual demonstration. No credential, token or private password is reproduced anywhere in this report or its screenshots.