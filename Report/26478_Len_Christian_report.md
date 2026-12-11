# AgriFin: Intelligent Micro-Credit and Harvest Valuation for Rwandan Smallholders

**Short project report — evidence-based draft for student review**<br>
**Student:** 26478 — Abumukiza Leon Christian<br>
**Course:** INSY8311 — Database Development with PL/SQL & Big Data Analytics<br>
**Instructor:** Elie Kayitare

> **Evidence boundary:** This report distinguishes verified dataset/test
> results and the deployed LECTURER development-schema migration from work that
> still needs verification. The current AgriFin workflow objects compile and
> the three demo farmer dashboards and record APIs have been smoke-tested; the
> standalone authenticated PL/SQL regression script has not yet been run.

## 1. Problem and objective

Smallholder farmers often lack formal credit histories and have limited access
to reliable market-price information. AgriFin combines public Rwanda food-price
observations with farmer harvest, sales, and loan workflows. The goal is to
provide farmers with price context and a transparent loan-application process,
while giving market officers and administrators tools to review records and
monitor financial activity.

The application is a prototype for demonstration and coursework. WFP retail
prices are market observations, not guaranteed farm-gate prices. Credit scores,
rates, and synthetic account histories are not real lending decisions.

## 2. Users and system design

| Role | Main capabilities |
|---|---|
| Farmer | Review market prices and forecasts, record harvests and partial sales, request loans, and view repayment information. |
| Market officer | Review harvests and loan requests, record repayments, and inspect market analytics. |
| System administrator | Manage accounts and roles, configure harvest-price and credit policies, and inspect system/audit status. |
| AI analyst | Ask questions over an explicitly curated, read-only view surface; it has no intended direct base-table access. Deployment of the revised grants remains to be verified. |

The repository contains an Oracle schema, PL/SQL packages and triggers, a
Python/Pandas data pipeline, a React/TypeScript interface, and a Django API.
Business decisions are intended to remain in PL/SQL. The frontend calls
server-side endpoints, and the endpoints call database packages for protected
actions. The project proposal selected the PL/SQL menu option, while the
implementation also includes a website; the course specification permits
either option, but the instructor's approval of this scope should be confirmed.

The core schema defines more than the required ten related tables, with
primary/foreign keys and constraints for farmers, harvests, seasons, markets,
commodities, loans, repayments, users, roles, and audit records. Additional
staging, analytics, and credit-risk objects support the data workflow.

## 3. Data source and preparation

The project uses the public
[WFP Rwanda food-price dataset](https://data.humdata.org/dataset/wfp-food-prices)
and a WFP market registry. The local source file
`Data_Set/wfp_food_prices_rwa.csv` contains **157,793 observations**, **65
commodities**, and dates from **15 January 2000 through 15 August 2026**.
The market registry contains **320 markets**. These figures were checked
against the local files; the saved Oracle EDA output also reports 157,793 raw
and 157,793 normalized price rows.

The transformation preserves raw source snapshots and classifies comparable
units. Automated checks recorded zero missing required date and RWF-price
values in the verified snapshot. The pipeline's RWF 1,685 threshold produced
14,502 non-destructive screening flags (9.19% of normalized prices). A flag is
a review signal, not proof that a source price is wrong; flagged prices remain
in the price facts. Invalid individual source rows are retained in the raw
snapshot and recorded in `WFP_TRANSFORM_ERRORS` with reasons rather than
discarded silently. The Oracle load uses PL/SQL `BULK COLLECT` and `FORALL` for
price-fact insertion.

The saved EDA query reports that **109 of 320 registered markets (34.1%)** have
price observations. Price coverage is therefore incomplete and differs by
province; conclusions should not be generalized to every market or farmer.

## 4. Business rules and financial workflow

The database-side rules include:

1. Only active farmers with the appropriate application role can submit
   harvests or loan requests.
2. Harvest listing prices are checked against the WFP benchmark and any
   administrator-set commodity price policy. Attempts beyond the WFP
   tolerance are rejected and retained in an immutable event log for a
   30-day monitoring metric.
3. The loan ceiling is based on 50% of benchmarked harvest value across the two
   latest configured seasons.
4. The current credit-risk prototype calculates a score from scheduled
   installment outcomes and a capped interest rate. Its initial score is 650;
   on-time installments add 10 points, late installments subtract 15, and
   installments unpaid past the grace period subtract 50. The score is bounded
   from 300 to 850. The default policy uses an 8% base rate, 0.5 percentage
   points per late installment, 2 points per defaulted installment, and a
   configurable maximum no higher than 15%.
5. Loan requests record a purpose, planned commodity, and repayment term.
   Disbursed loans receive a flat-interest monthly schedule; repayment receipts
   are allocated to the earliest outstanding installments, and overpayment is
   rejected.
6. Harvest sales can be recorded in portions. Gross RWF proceeds are stored
   from quantity multiplied by the per-kilogram sale price.
7. Important changes are written to the transaction audit trail, which is
   protected against direct update and delete operations.

The score and rate are transparent rules-based calculations, not a trained
machine-learning credit model. The additive workflow/credit-risk migrations
and current AgriFin packages and triggers were applied and compiled in the
configured LECTURER development schema. Farmer API smoke tests verified
dashboard, harvest, sales, and loan data for all three synthetic profiles.
The standalone authenticated PL/SQL regression script remains unrun.

Three synthetic farmer profiles are provided for demonstration. The seed
scripts define 10 harvests and 10 loan records per profile across 2024–2026,
with simulated sales and repayment receipts. These are invented test fixtures,
not actual borrowers, production data, or model-training examples. Whether the
scripts have been applied to the current Oracle database has not been verified
in this work segment.

## 5. EDA findings

The charts below are embedded from the local WFP source and saved EDA/model
results. The companion EDA report is [eda_and_ml.pdf](./eda_and_ml.pdf).

### Finding 1 — The normalized snapshot retained all source price rows

The verified snapshot contains 157,793 raw and 157,793 normalized rows, with
zero missing required date or RWF-price values. The 14,502 threshold flags
remain in the dataset and should be interpreted as review candidates.

### Finding 2 — Price coverage is geographically incomplete

Only 109 of the 320 registered markets have recorded prices. Eastern Province
has observations in 31 of 59 markets, while Kigali City has observations in 8
of 34. This uneven coverage limits how representative a district or national
summary can be.

![Registered and observed WFP markets by province](./image/26478_leon_christian_report/market_coverage_by_province.png)

### Finding 3 — Maize prices vary over time and by region

The source contains 6,661 per-kilogram maize observations. In the saved Oracle
analysis, the full-period provincial median ranges from RWF 232.45/kg in
Northern Province to RWF 283.875/kg in Southern Province, a 22.1% difference
relative to the Northern median. This is a historical difference, not a current
price quote.

![Monthly median maize price in Rwanda](./image/26478_leon_christian_report/maize_monthly_median.png)

The original proposal's data description should be reconciled with the checked
source: the available file begins in 2000, not 2008, and contains 65 distinct
commodity IDs, not 64.

## 6. Price forecasting

The forecasting task predicts the Rwanda-wide monthly median retail price for
maize (commodity ID 51, RWF/kg). Monthly observations are ordered
chronologically and divided into an 80/20 train/holdout split; the saved
evaluation used 59 holdout months. Models compared:

- **Naive-last-value:** repeats the final training median.
- **Linear Regression:** fits log price against a time index and cyclical
  month features.
- **Random Forest:** uses the same features with 300 trees, a minimum leaf size
  of five, and a fixed random seed.

| Model | Holdout MAE (RWF) | Holdout RMSE (RWF) | Holdout MAPE | Holdout months |
|---|---:|---:|---:|---:|
| Linear Regression | 143.02 | 166.65 | 26.06% | 59 |
| Random Forest | 225.01 | 249.10 | 41.85% | 59 |
| Naive-last-value | 242.99 | 268.18 | 45.23% | 59 |

Linear Regression had the lowest error in this holdout. Refitted on data
through August 2026, its Q1 2027 forecasts are RWF 528.41/kg for January,
RWF 507.35/kg for February, and RWF 488.19/kg for March. These are uncertain
model estimates, not observed values or guaranteed future market prices. The
saved notebook reports that all three models' forecasts (nine rows) were
persisted to Oracle.

![Chronological holdout MAE comparison](./image/26478_leon_christian_report/forecast_model_mae.png)

## 7. Verification and limitations

Local checks completed for the current source changes:

- Big Data, ETL, forecasting, and AI-query tests: **43 passed** in the earlier
  run.
- Django portal tests: **47 passed**; Django system checks reported no issues.
- Frontend lint and production TypeScript/Vite build: **passed**.
- `git diff --check`: **passed**.

These checks do not substitute for full database regression testing. In
particular:

- The workflow and credit-risk migrations were applied in the configured
  LECTURER development schema. Current AgriFin packages, triggers, and expected
  views are valid; the farmer dashboard and record APIs succeeded for all
  three synthetic profiles.
- `13-authenticated-integration-tests.sql` has not been run. It is intended
  only for a dedicated development schema because it creates and removes
  temporary test records and leaves autonomous audit evidence.
- The revised AI query planner and grant script restrict source access to
  curated `V_AI_*` views, and unit tests reject base-table queries. The earlier
  live check found 17 direct `SELECT` grants on application tables; the revised
  grant script has not been applied and Oracle denial of base-table queries
  has not been verified. Do not claim deployed view-only AI compliance until
  that check passes.
- Two repayment receipts belonging to an older synthetic demo farmer exceed
  that loan's scheduled total and remain unallocated. They were not changed as
  part of validating the three current demonstration profiles.
- The saved Oracle EDA and forecast outputs are dated snapshots. Re-run the
  notebooks and Oracle queries before presenting them as current.
- Synthetic farmer data must be disclosed during the demonstration and removed
  before any real deployment.
- The course requires a README with setup instructions and screenshots,
  progressive commits, and a push to the student's personal branch. Those
  submission and instructor-approval checks are outside the local test results.

## 8. Academic-integrity and authorship note

This draft and the current code changes were prepared with AI assistance.
Review the course policy and disclose assistance as required. In particular,
the original proposal says AI was used only for explanation/debugging and not
for generating core code or report text; that statement must not be repeated
as a description of this work without correction. The student should verify
each result, understand the implementation, and be able to explain and modify
it during the individual project demonstration.
