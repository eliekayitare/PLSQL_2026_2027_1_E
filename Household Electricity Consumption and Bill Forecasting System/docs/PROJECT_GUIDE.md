# Project guide - how each requirement is met (for the live defence)

| # | Requirement | Where | How to show it |
|---|---|---|---|
| 1 | >= 10 related tables | `sql/01_schema_ddl.sql` (13 tables) | `SELECT table_name FROM user_tables` |
| 2 | Staging -> clean load, rejects kept | `04_etl_cleaning_pkg.sql`, tab *Billing & Data Quality* | 16-row dirty feed -> 2 loaded, 14 rejected with code + reason |
| 3 | Business rules with clear errors | `05_business_pkg.sql`, `03_...triggers.sql` | Submit -2 kWh -> ORA-20003; same hour twice -> ORA-20004 |
| 4 | Roles checked in PL/SQL | `PKG_SECURITY_CTX.REQUIRE_ACTIVE_ROLE` | Suspended user -> ORA-20001; consumer updates tariff -> ORA-20002 |
| 5 | >= 4 non-audit triggers | guard, budget alert (03), bill total/lock, alert flag (08) | Save budget 10 kWh, add 9 kWh -> 80 % alert row appears |
| 6 | History | `TRG_AUDIT_*` -> `AUDIT_HISTORY` | Officer changes a rate -> row with old/new/who/when |
| 7 | Answers + charts + 3 findings | tab *Insights*, `reports/` | Q1-Q5 charts, three finding cards |
| 8 | Prediction, two methods, used in system | `VW_Q4...`, `GENERATE_MONTHLY_BILL` | Moving average 0.46 % vs regression 0.73 % error; FORECAST_OVERRUN alert |
| 9 | Ask your system | `scripts/ask_your_system.py` | See below |
| 10 | Easy interface (Option A) | `app/streamlit_app.py` | Switch users in the sidebar, trigger rule errors |

## The assistant in one minute
1. Guards: greeting/help/write-attempt/prompt-injection get canned replies, no database access.
2. Router: keyword rules pick one of 14 question types; if Ollama is up it may pick from the same closed list.
3. SQL comes from a fixed catalogue (slot values such as customer id are validated first). Free-form model SQL is a last
   resort and must pass the validator.
4. Execution is read-only: embedded mode runs in an in-memory copy containing only the `VW_*` views; Oracle mode can use
   the SELECT-only `assistant_ro` user.
5. The answer text is computed from the rows. A model re-wording is kept only if every number in it exists in the data.

## Likely questions
* *Why not let the model write all SQL?* Small local models get column names/aggregations wrong; a wrong average looks
  right. A closed catalogue is correct by construction and testable (`scripts/test_system.py`).
* *Why weighted averages in the views' roll-ups?* Averaging per-group averages is wrong when groups differ in size; we use
  SUM(total)/SUM(count).
* *Why is the per-household forecast noisy?* The dataset has ~20 readings per household, so few days are observed.
* *What if Oracle is down?* The embedded SQLite twin has the same tables, views, triggers and rules.
