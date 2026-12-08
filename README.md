# URUGO Household Intelligence System (UHIS)

**INSY 8311 Database Development with PL/SQL, final project (2026-2027/1)**
Student: Sebatware Bonny, ID 28321, AUCA
Branch: `28321_bonny_sebatware_finalproject`

> This README is also the project proposal. The topic was presented and approved in class. The sections *Problem*, *Users and roles*, *Real data*, *Business rules* and *Questions* are the five parts the brief asks a proposal to contain; *Scope* states exactly what is built.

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

**Licence and privacy.** NISR licenses the microdata for academic use only. **No data file is committed to this repository** (see `.gitignore`); the import reads the files from a local folder. Households are anonymised by NISR, and UHIS never identifies an individual household in its outputs.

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
- **Scenarios:** draft, submitted and approved, with versions and a lock on approval; comparison of up to three scenarios.
- **Monitoring and history:** alerts written by triggers, and an audit log of every important change (who, what, when).
- **Prediction:** district poverty rate for the next round, two methods compared, used to warn users.
- **Ask UHIS:** questions in normal words answered by a local AI model from read-only views.
- **Interface:** Option B, a PL/SQL package (`PKG_UHIS_CLI`) with one procedure per user action, run in SQL Developer, printing formatted results with `DBMS_OUTPUT`.

**Out of scope (and why):**

- **Sector, cell and village level.** EICV7 places households in a province and district only, so no household can be assigned to a sector. LOCATION holds the 5 provinces and 30 districts. Splitting a district's money across sectors (which would need Census 2022 sector indicators) is left as future work.
- **Food consumption and durables files** (2.6 million rows together). They are not needed to answer Q1 to Q6.
- **A website (Option A), web API and desktop app.** The brief gives Option B full marks.
- **Real eligibility decisions.** UHIS recommends; authorised officials decide.

## 7. Design

18 core tables plus support and import tables, owned by schema `URUGO`. A second schema, `URUGO_API`, owns the packages and views; only it is used to run the system, so no table can be changed without passing the business rules.

| Group | Tables |
| --- | --- |
| Household data | HOUSEHOLD, HOUSEHOLD_MEMBER, LOCATION, HOUSEHOLD_INCOME, HOUSEHOLD_EXPENDITURE, HOUSEHOLD_ASSET |
| Services and needs | SERVICE_CATEGORY, SERVICE_ACCESS, VULNERABILITY_ASSESSMENT, SERVICE_COST |
| Policy and budget | GOVERNMENT_PROGRAM, PROGRAM_ELIGIBILITY_RULE, POLICY_SCENARIO, SCENARIO_ALLOCATION, BENEFICIARY_SUPPORT, POVERTY_FORECAST |
| Security and audit | SYSTEM_USER, AUDIT_LOG |
| Support | POVERTY_HISTORY, SCENARIO_PARAMETER, BENEFIT_EXCEPTION, ALERT, AI_PROMPT, AI_QUERY_LOG |
| Import | STG_* staging tables, IMPORT_RUN, REJECTED_RECORD |

ERD: `docs/erd.png` *(added in phase 1)*.

## 8. Prediction (planned)

Target: each district's poverty rate at the next survey round.
Method 1: linear trend over the four rounds. Method 2: relative change between the last two rounds. Both are tested on the same held-out round (EICV7), and the method with the lower error is used. When a district's forecast rate rises by more than a set threshold, a trigger writes an alert for its district officer.

## 9. How to install and run

*(Completed as each phase is built.)*

1. Run `db/00_setup/01_users.sql` and `02_acl.sql` as SYSDBA (creates `URUGO`, `URUGO_API`, directory objects and the network permission for the local AI model).
2. Run `db/00_setup/03_test_ollama.sql` as `URUGO_API` to check the AI connection.

## 10. Repository layout

| Folder | Contents |
| --- | --- |
| `db/00_setup` | Users, grants, directories, network ACL, AI connection test |
| `db/01_tables` | One script per table, in dependency order |
| `db/02_staging` | External and staging tables, import run and rejected-record tables |
| `db/03_packages` | PL/SQL packages |
| `db/04_triggers` | Triggers |
| `db/05_views` | Views (including the read-only views used by the AI) |
| `db/07_seed` | Reference data (provinces, districts, roles, service categories) |
| `db/tests` | Pass and fail test for every rule |
| `db/demo` | Demo script |
| `analysis` | Notebook for charts and the forecast comparison |
| `docs` | ERD, screenshots, report |

## 11. Screenshots

*(Added in phase 11.)*
