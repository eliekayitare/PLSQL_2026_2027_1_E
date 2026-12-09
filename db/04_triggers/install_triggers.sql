-- Installs the phase 5 triggers. Run AFTER the packages: the triggers call pkg_errors,
-- pkg_audit, pkg_security and pkg_scenario. Safe to run again (CREATE OR REPLACE).
-- T6 (forecast alert) comes in phase 6 with the POVERTY_FORECAST data.
PROMPT ----- T1 trg_alloc_budget (compound)
@@01_trg_alloc_budget.sql
PROMPT ----- T2 trg_scenario_lock
@@02_trg_scenario_lock.sql
PROMPT ----- T3 trg_household_review
@@03_trg_household_review.sql
PROMPT ----- T4 trg_program_funds
@@04_trg_program_funds.sql
PROMPT ----- T5 trg_assessment_score
@@05_trg_assessment_score.sql
PROMPT ----- history: trg_audit_*
@@06_trg_audit_history.sql

SELECT trigger_name, table_name, status FROM user_triggers ORDER BY table_name, trigger_name;
