<p align="center"><img src="docs/logo.png" alt="URUGO-HIS logo" width="420"></p>

# URUGO Household Intelligence System (UHIS)

**INSY 8311 Database Development with PL/SQL, final project (2026-2027/1)**
Student: Sebatware Bonny, ID 28321
Branch: `28321_bonny_sebatware_finalproject`

DEMO VIDEO: https://docs.google.com/videos/d/1u6SptusWbwUQLUsPSygFtSf6D_QyOac7aptxIpZosMo/play?usp=sharing

> This README is also the project Description. The topic was presented and approved in class. The sections *Problem*, *Users and roles*, *Real data*, *Business rules* and *Questions* are the five parts the brief asks a proposal to contain; *Scope* states exactly what is built.

---

## 1. Title and problem

**URUGO Household Intelligence System (UHIS)** is a government decision support system that turns national household survey data into evidence for public spending decisions. *Urugo* means household or home in Kinyarwanda.

In Our Case Study,We Assume that Rwanda collects rich household data, but budget decisions rarely use it in a structured, testable way. Policymakers face four recurring problems:

1. **Budget sharing without evidence.** There is no standard method to split a limited budget across districts according to measured need.
2. **Service pricing without simulation.** When setting the contribution for Mutuelle de Santé (community-based health insurance), there is no quick way to see how many households would be priced out and what subsidies would cost.
3. **Infrastructure placement without ranking.** Water, electricity and digital investments need a clear ranking of where the most unserved households are, per franc spent.

4. **No comparison or audit trail.** Alternatives are not compared side by side, and decisions are hard to trace afterwards.

**For whom.** National policy analysts, district planning officers and programme budget officers.

**The gap UHIS fills.** The IMIBEREHO Dynamic Social Registry (MINALOC, February 2024) records and characterises households. UHIS works one level above it: IMIBEREHO answers *who is this household?*; UHIS answers *what should we fund, where, and at what cost?* UHIS does not register citizens or decide anyone's eligibility. It simulates policy options, shows their consequences and records who approved what.

## 2. Users and roles

| Role | What the role can do |
| --- | --- |
| `ANALYST` (National Policy Analyst) | Create, edit and submit policy scenarios; run allocations and simulations; approve scenarios within their authority; ask UHIS questions |
| `DISTRICT_OFFICER` (District Planning Officer) | View needs, allocations and support coverage for **their own district only**; ask UHIS questions |
| `BUDGET_OFFICER` (Programme and Budget Officer) | Set service costs, Mutuelle tiers and programme budgets; view spending against plan |
| `ADMIN` (System Administrator) | Manage users, roles, reference data and import runs |
| `AUDITOR` | Read-only: scenarios, versions, approvals and the audit log |

Every action checks the caller's role **in PL/SQL** (`pkg_security.require_role`), whether it is called from the interface package or directly in SQL Developer. An inactive account cannot do anything, and a forbidden action stops with a clear error message.

## 3. Real data

**Source:** National Institute of Statistics of Rwanda (NISR), *Integrated Household Living Conditions Survey 7 (EICV7), 2023/24*, cross-section microdata.
Catalogue: <https://microdatabk.statistics.gov.rw/catalog/119> · Data dictionary: <https://microdatabk.statistics.gov.rw/catalog/119/data-dictionary/F1>

The survey ran from October 2023 to October 2024 and is representative at **district** level. Each household carries a survey weight (the number of real households it represents), so every count in UHIS is a weighted sum, never a row count. All files join on the household ID.

**Files used by UHIS and their row counts** (counted from the files):

| EICV7 file | Rows | Columns | Loaded into |
| --- | ---: | ---: | --- |
| `CS_EICV7_poverty_file` (master) | 15,054 | 32 | HOUSEHOLD, LOCATION |
| `CS_S01_S5_S7_Household` | 15,054 | 112 | HOUSEHOLD (housing, water, energy) |
| `CS_S0_S1_S2_S3_S4_S6A_S6B_S6C_Person` | 62,110 | 157 | HOUSEHOLD_MEMBER |
| `CS_S5F_access_to_services` | 225,810 | 22 | SERVICE_ACCESS |
| `CS_S9D1` to `CS_S9D5` (direct support, public works, NSDS, financial services) | 15,054 to 15,057 each | 23 to 46 | BENEFICIARY_SUPPORT |
| `CS_S9B_transfers_in` | 33,353 | 22 | HOUSEHOLD_INCOME |
| `CS_S9C_other_expenditure` (taxes, ceremonies, gifts) | 198,588 | 13 | HOUSEHOLD_EXPENDITURE (SOCIAL, OTHER) |
| `CS_S8A1_Expenditure` (non-food, last 12 months; health items 66-76 loaded) | 1,159,158 | 17 | HOUSEHOLD_EXPENDITURE (HEALTH) |
| `CS_S8A2_Expenditure` (non-food, last 4 weeks; health items 55-65 loaded, x13 to a year) | 978,382 | 17 | HOUSEHOLD_EXPENDITURE (HEALTH) |
| `CS_S10C_Savings` | 43,810 | 19 | HOUSEHOLD_ASSET |

That is more than **2.7 million source rows**, well above the 10,000-row minimum. The full release has 21 files (about 6.4 million rows); the largest ones (food consumption; durables) are outside the scope below.

**History for the forecast:** district poverty rates published in the EICV3 (2010/11), EICV4 (2013/14), EICV5 (2016/17) and EICV7 (2023/24) reports, loaded into POVERTY_HISTORY with the report as the source of each value.

**Licence and privacy.** NISR licenses the microdata for academic use only. **No data file is committed to this repository** (see `.gitignore`); the import reads the files from a local folder same as my Other pictures used in Desktop Demo. Households are anonymised by NISR, and UHIS never identifies an individual household in its outputs.

## 4. Business rules

| # | Rule | Enforced by | Error |
| --- | --- | --- | --- |
| R1 | A household must have a valid district before it can be assessed | Foreign key + check in the import package | -20101 |
| R2 | A household cannot receive the same benefit twice in one period without an authorised exception | Unique key + BENEFIT_EXCEPTION check | -20102 |
| R3 | Total allocations of a scenario cannot exceed its approved budget | Allocation package + trigger | -20103 |
| R4 | A subsidy cannot exceed the configured maximum per household | Mutuelle package | -20104 |
| R5 | Only an **active** user with the ANALYST role can create or approve a scenario | Security package, called first in every procedure | -20012 |
| R6 | An approved scenario is locked; any change creates a new version | Trigger + versioning procedure | -20106 |

All error codes and messages live in one package (`PKG_ERRORS`), as named custom exceptions. Each rule has one test that passes and one that fails on purpose (`db/tests/`).

## 5. Questions UHIS answers

| # | Question | Answered from |
| --- | --- | --- |
| Q1 | Which districts have the greatest need? | District Need Index from poverty, service access, water and sanitation |
| Q2 | How much of a given budget should each district receive, and what changes if health gets 40% instead of 30%? | Two scenarios on the same budget, compared side by side |
| Q3 | How many households cannot afford the Mutuelle contribution, and what would subsidising them cost? | Household size, consumption, contribution tiers |
| Q4 | Where are the most households without safe water or electricity, and with a fixed budget, which districts do we connect first? | Water source, energy, assumed cost per connection |
| Q5 | Does current support (VUP direct support, public works, NSDS) reach the poorest, and which districts are under-served relative to need? | Support records by quintile and district |
| Q6 | Which districts' poverty rate is expected to rise by the next survey round? | Forecast from four EICV rounds (see section 8) |

## 6. Scope

**In scope (built and demonstrated):**

- **Household needs:** import of the files listed in section 3 through staging tables; weighted needs profile per household and per district.
- **District budget allocation:** a budget split across the **30 districts** in proportion to a District Need Index, with the share per service and the indicator weights set by the analyst. Amounts are rounded so that they sum exactly to the budget.
- **Mutuelle simulator:** affordability per household, number priced out, subsidy cost and revenue for given contribution tiers; flag for catastrophic health spending (above 10% of consumption).
- **Infrastructure ranking:** districts ranked by unserved households per franc for water and electricity; a greedy selection funds them until the budget runs out.
- **Scenarios:** draft, submitted and approved, with versions and a lock on approval; four-eyes approval (an analyst cannot approve their own scenario); comparison of up to three scenarios.
- **Monitoring and history:** alerts written by triggers, and an audit log of every important change (who, what, when, old and new value).
- **Prediction:** district poverty rate for the next round, two methods compared on a backtest, used to warn users (section 8).
- **Ask UHIS:** questions in normal words answered by a local AI model from live, role-filtered data (section 10).
- **Interface:** Option B, a PL/SQL package (`PKG_UHIS_CLI`) with one procedure per user action, run in SQL*Plus or SQL Developer, printing formatted results with `DBMS_OUTPUT`.

**Out of scope (and why):**

- **Sector, cell and village level.** EICV7 places households in a province and district only, so no household can be assigned to a sector. LOCATION holds the 5 provinces and 30 districts. Splitting a district's money across sectors (which would need Census 2022 sector indicators) is left as future work.
- **Food consumption and durables files** (2.6 million rows together). They are not needed to answer Q1 to Q6.
- **A website (Option A) and a web API.** The brief gives Option B full marks.
- **Real eligibility decisions.** UHIS recommends; authorised officials decide.

## 7. Design

**Two schemas (decisions D20, D21).**

| Schema | Owns | Rights |
| --- | --- | --- |
| `URUGO` | every table, view, trigger and business package (`PKG_SECURITY`, `PKG_SCENARIO`, `PKG_MUTUELLE`, ...) | owner |
| `URUGO_API` | only the interface packages: `PKG_UHIS_API` (functions and cursors for any client), `PKG_UHIS_CLI` (Option B) and `PKG_ASK` (Ask UHIS) | **EXECUTE on the URUGO packages only**, no table or view grant |

The system is used through `URUGO_API`. Because that schema cannot read or change any table directly, every action passes through the business packages, and with them through the role check and the business rules.

**Tables.** 18 core tables plus support and import tables (26 in all), owned by `URUGO`.

| Group | Tables |
| --- | --- |
| Household data | HOUSEHOLD, HOUSEHOLD_MEMBER, LOCATION, HOUSEHOLD_INCOME, HOUSEHOLD_EXPENDITURE, HOUSEHOLD_ASSET |
| Services and needs | SERVICE_CATEGORY, SERVICE_ACCESS, VULNERABILITY_ASSESSMENT, SERVICE_COST |
| Policy and budget | GOVERNMENT_PROGRAM, PROGRAM_ELIGIBILITY_RULE, POLICY_SCENARIO, SCENARIO_ALLOCATION, BENEFICIARY_SUPPORT, POVERTY_FORECAST |
| Security and audit | SYSTEM_USER, AUDIT_LOG |
| Support | POVERTY_HISTORY, SCENARIO_PARAMETER, BENEFIT_EXCEPTION, ALERT, AI_PROMPT, AI_QUERY_LOG |
| Import | STG_* staging tables, IMPORT_RUN, REJECTED_RECORD |

**ERD and data dictionary:** [docs/erd.md](docs/erd.md). It is generated from Oracle's data dictionary by `db/10_docs/erd.sql` (`USER_CONSTRAINTS`, `USER_TAB_COLUMNS`), so it always matches the installed schema. The cardinality comes from the constraints: a NOT NULL foreign key gives "exactly one" (`||`), a nullable one "zero or one" (`|o`), and a foreign key that is also unique gives a one-to-one link (for example HOUSEHOLD to VULNERABILITY_ASSESSMENT).

**Security.** Passwords are stored as salted hashes, never in clear. Every package procedure starts with `pkg_security.require_role`; an inactive account is refused. All error codes and messages live in `PKG_ERRORS`. No password is stored in any file of this repository: scripts ask for them at run time (`ACCEPT ... HIDE`), and test accounts get random passwords (`DBMS_RANDOM`).

## 8. Prediction

**Target:** each district's poverty rate at the next survey round (2027).

**Data (D17):** district poverty rates published in the EICV3, EICV4, EICV5 and EICV7 reports. EICV7 introduced a new poverty line, so the old-line and new-line rates are kept as two series and never mixed.

| Method | Formula |
| --- | --- |
| `LINEAR` | the same number of points every year |
| `RELATIVE_CHANGE` | the same percentage change every year |

Both are tested on the same backtest (EICV3 and EICV4 predict EICV5, which is known). The method with the lower mean absolute error (MAE) is selected: `RELATIVE_CHANGE`, MAE 10.94 points against 12.22 for `LINEAR`. **Honest result:** "no change" scores 5.07, better than both, so the forecast shows a **direction, not a reliable number** (details in `docs/metrics.md`).

When a district's forecast rises, trigger T6 writes a CRITICAL alert; when it falls by less than 0.5 point a year (D19, a parameter), a WARNING. Five districts are flagged as stalling: Nyanza, Ngoma, Burera, Kicukiro and Nyarugenge.

## 9. Triggers

| Trigger | Table and timing | What it does | Rule |
| --- | --- | --- | --- |
| T1 `trg_alloc_budget` | SCENARIO_ALLOCATION, **compound** | Row: the scenario must still be a DRAFT. End of statement: the allocations may not exceed the budget. Compound, to avoid ORA-04091 (mutating table) | R6, R3 |
| T2 `trg_scenario_lock` | POLICY_SCENARIO, before each row | The workflow DRAFT → SUBMITTED → APPROVED/REJECTED on the table itself; approved and rejected scenarios cannot change or be deleted | R6, R5 |
| T3 `trg_household_review` | HOUSEHOLD, after update | A corrected input value marks the household's assessment `needs_review = 'Y'` | status update |
| T4 `trg_program_funds` | POLICY_SCENARIO, after update/delete | An approval takes the budget from the programme's remaining funds (refused if too little is left, in one atomic UPDATE); alert at 90 % committed | R3, alert |
| T5 `trg_assessment_score` | VULNERABILITY_ASSESSMENT, before each row | Computes `need_score` from the household's flags, so the score can never disagree with them (D16) | calculated value |
| History triggers | SCENARIO_PARAMETER, SERVICE_COST, GOVERNMENT_PROGRAM, SYSTEM_USER | Write the old and new values of every change to AUDIT_LOG, including changes typed straight into SQL Developer | audit |
| T6 `trg_forecast_alert` | POVERTY_FORECAST, after insert | Writes CRITICAL or WARNING alerts from the selected forecast (section 8) | alert |

The triggers protect the tables even when someone bypasses the packages.

## 10. Ask UHIS (AI)

A user types a question in normal words; a local model (Ollama, `qwen2.5:3b`, called from PL/SQL with `UTL_HTTP`) answers it **from the live database**, not from fixed questions and answers.

1. **Classify:** the model chooses one data area (district need, support, forecast, infrastructure, scenarios, alerts, data quality), and optionally districts and a column to sort by. It never writes SQL.
2. **Facts:** `PKG_ASK_DATA` (in `URUGO`) builds the facts as JSON from the views, **filtered by the user's role**: a district officer sees only their district, and some areas are closed to some roles. Only the rows the question needs are kept (D24).
3. **Answer:** the model answers from those facts only. A question with no matching data (for example teachers' salaries) is refused without a second model call.
4. **Log:** every question, its area, the prompt version and the answer are stored in AI_QUERY_LOG.

The prompts are written by the user and versioned in AI_PROMPT (D23). The model's accuracy is measured, not assumed: 4 of 4 test questions answered correctly with prompts v2 (`db/tests/phase8_checks.sql`, `docs/metrics.md`). An answer takes about 20 to 45 seconds on a laptop CPU.

## 11. Findings

What the data says, reproduced from the views by `db/09_findings/findings_data.sql` and `docs/findings/make_charts.py`. Full text and charts: [docs/findings.md](docs/findings.md).

| # | Finding |
| --- | --- |
| F1 | Social protection reaches **14.7 %** of poor households (exclusion error 85.3 %), and barely favours the poorest quintile. |
| F2 | 16 under-served districts hold **64.4 %** of the poor but receive **38.2 %** of the support. |
| F3 | Basic drinking water is the largest household gap: **37.3 %** of households; above 50 % in 8 districts. |
| F4 | Poverty reduction is stalling in five districts, and the forecast is only a direction. |

## 12. Decisions and assumptions

Every choice that was not dictated by the brief is numbered and recorded.

| Decisions | Topic | Where |
| --- | --- | --- |
| D1-D7 | Data cleaning (duplicates, missing travel times, ranges, outliers, expenditure modules) | `docs/data_quality.md` |
| D8-D12 | Need indicators (water, sanitation, health gap, capacity to pay, need score) | `docs/metrics.md` |
| D13 | **Assumption:** connection costs, water 20,000 RWF and electricity 56,000 RWF (minimum WASAC and REG fees, unverified) | `docs/metrics.md` |
| D14 | Only an ADMIN may purge a scenario | `db/03_packages/07_pkg_scenario.sql` |
| D15 | **Assumption:** the DISTRICT_SERVICES programme budget is 50,000,000,000 RWF | `db/migrate/phase5_01_program_budget.sql` |
| D16 | `need_score` is computed by trigger T5 | section 9 |
| D17-D19 | Forecast data, horizon 2027, alert limit 0.5 point a year | section 8 |
| D20-D21 | `URUGO_API` has EXECUTE rights only and owns the interface packages | section 7 |
| D22-D24 | Ask UHIS: data side in `URUGO`, AI side in `URUGO_API`; prompts versioned; the model picks rows, PL/SQL filters them | section 10 |

All limits (thresholds, maximum subsidy, alert levels) are rows in SCENARIO_PARAMETER, not constants in code: changing one is an UPDATE, recorded by the history trigger.

## 13. How to install and run

**Needs:** Oracle Database 21c XE (pluggable database `XEPDB1`), SQL*Plus or SQL Developer, Python 3 with `pandas` (data conversion) and `matplotlib` (charts), and Ollama with `qwen2.5:3b` for Ask UHIS. The EICV7 microdata is **not** in this repository (academic licence): request it from NISR.

Run every SQL script from the `db` folder. In PowerShell write `sqlplus user@localhost:1521/XEPDB1 '@script.sql'`; at the `SQL>` prompt write `@script.sql`. Passwords are asked at run time.

| Step | Script | Run as |
| --- | --- | --- |
| 1 | `00_setup/01_users.sql`, `00_setup/02_acl.sql`: schemas, directories, network permission for Ollama | SYSDBA |
| 2 | `00_setup/03_test_ollama.sql`: the AI connection works | URUGO_API |
| 3 | `python data_prep/convert_eicv.py "<Microdata.zip>" C:\uhis\data`: the .dta files to CSV, unchanged | (PowerShell) |
| 4 | `install.sql`: tables, reference data, views, packages, triggers | URUGO |
| 5 | `02_staging/install_staging.sql`: external and staging tables | URUGO |
| 6 | `create_admin.sql`, then `create_analysts.sql`: the first users | URUGO |
| 7 | `run_import.sql`: loads and cleans the EICV7 data (rejected rows are kept in REJECTED_RECORD) | URUGO |
| 8 | `run_assessment.sql`, `run_scenarios.sql`, `run_mutuelle.sql`, `run_infrastructure.sql`, `run_support.sql`, `run_forecast.sql`: Q1-Q6 | URUGO |
| 9 | `08_api/install_api.sql`: the interface packages | **URUGO_API** |
| 10 | `demo/demo_option_b.sql`: the whole story through Option B | URUGO_API |

**Using Option B, the easy way (menu):** from the `db` folder, `sqlplus urugo_api@localhost:1521/XEPDB1 '@uhis.sql'`. It asks for your UHIS username and password once (hidden), then shows a numbered menu (questions Q1-Q6, scenarios, simulations, Ask UHIS, administration). Every option calls `PKG_UHIS_CLI`, so the database still checks the role: the menu shows all options to everyone on purpose. SQL*Plus has no loop and nests scripts at most 20 deep, so `uhis.sql` repeats the one-pass menu (`db/menu/menu.sql`) instead of calling itself.

**Using Option B directly:** connect as URUGO_API, then:

```sql
SET SERVEROUTPUT ON SIZE UNLIMITED
SET VERIFY OFF
ACCEPT pw CHAR PROMPT 'UHIS password: ' HIDE
EXEC pkg_uhis_cli.login('admin', '&pw')
EXEC pkg_uhis_cli.help
EXEC pkg_uhis_cli.district_need
EXEC pkg_uhis_cli.ask('Which districts have the greatest need?')
```

`uninstall.sql` drops every table (after typing YES), so the install can be tested on an empty schema.

## 14. Tests

Each phase has a check script in `db/tests/` that prints PASS or FAIL for every check, including one test that passes and one that fails on purpose for each business rule. Test accounts get random passwords and are deleted at the end.

| Script | Checks |
| --- | --- |
| `phase1_checks.sql` | tables, keys, grants |
| `phase2_checks.sql`, `phase2_error_test.sql` | import counts, rejected rows, a file with planted errors |
| `phase3_checks.sql` | security (login, roles, inactive account), error codes, audit |
| `phase4_checks.sql` | Q1-Q5, rules R3-R6, four-eyes approval, password reset |
| `phase5_checks.sql` | triggers T1-T5 and the history triggers |
| `phase6_checks.sql` | forecast, backtest, alerts |
| `phase7_checks.sql` | Option B interface, URUGO_API rights |
| `phase8_checks.sql` | Ask UHIS: 29 checks plus the model's accuracy |

## 15. Repository layout

| Folder | Contents |
| --- | --- |
| `db/00_setup` | Users, grants, directories, network ACL, AI connection test |
| `db/01_tables` | One script per table, in dependency order |
| `db/02_staging` | External and staging tables, import run and rejected-record tables |
| `db/03_packages` | Business packages (URUGO) |
| `db/04_triggers` | Triggers |
| `db/05_views` | Views (including the ones Ask UHIS reads) |
| `db/07_seed` | Reference data (provinces, districts, programmes, parameters, costs, poverty history, prompts) |
| `db/08_api` | Interface packages (URUGO_API): `PKG_UHIS_API`, `PKG_UHIS_CLI`, `PKG_ASK` |
| `db/09_findings` | Exports for the findings charts |
| `db/10_docs` | ERD generator |
| `db/migrate` | Changes applied to an existing install between phases |
| `db/tests` | Check scripts for every phase |
| `db/demo` | Option B demo |
| `db/menu` | The menu (`db/uhis.sql` starts it): one script per action |
| `data_prep` | `convert_eicv.py`: Stata to CSV, nothing else |
| `docs` | ERD, metrics, data quality, findings, screenshots |

## 16. Screenshots

All in [docs/screenshots](docs/screenshots). They show district-level results only; no household row and no password.

| # | Shows |
| --- | --- |
| 00-02 | Install, Ollama called from PL/SQL, phase 1 checks |
| 03-11 | Data conversion, data lake zones, staging rows, data profile, import runs, error test, phase 2 checks |
| 12 | First administrator, phase 3 checks |
| 13-19 | Q1 district need, Q2 scenarios (four eyes, lock, comparison, weights), Q3 Mutuelle (R4 refused), Q5 support, Q4 connections, phase 4 checks |
| 20-22 | Triggers installed, programme budget migration, phase 5 checks |
| 23-25 | Phase 6 checks, forecast backtest, 2027 forecast and alerts |
| 26-29 | Phase 7 checks, Option B as a district officer, R6 new version, comparison, Mutuelle, connections, audit |
| 30-33 | Phase 8 checks, Ask UHIS answer, refusal, AI log |
