-- UHIS install: creates every table, the import tables, grants and reference data.
-- Run as URUGO from the db folder:
--   cd C:\uhis\repo\db
--   sqlplus urugo@localhost:1521/XEPDB1 @install.sql
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
SET ECHO OFF FEEDBACK ON
SPOOL install.log

PROMPT ===== Core and support tables
@@01_tables/01_location.sql
@@01_tables/02_service_category.sql
@@01_tables/03_system_user.sql
@@01_tables/04_household.sql
@@01_tables/05_household_member.sql
@@01_tables/06_household_income.sql
@@01_tables/07_household_expenditure.sql
@@01_tables/08_household_asset.sql
@@01_tables/09_service_access.sql
@@01_tables/10_vulnerability_assessment.sql
@@01_tables/11_service_cost.sql
@@01_tables/12_government_program.sql
@@01_tables/13_program_eligibility_rule.sql
@@01_tables/14_policy_scenario.sql
@@01_tables/15_scenario_allocation.sql
@@01_tables/16_benefit_exception.sql
@@01_tables/17_beneficiary_support.sql
@@01_tables/18_poverty_forecast.sql
@@01_tables/19_audit_log.sql
@@01_tables/20_poverty_history.sql
@@01_tables/21_scenario_parameter.sql
@@01_tables/22_alert.sql
@@01_tables/23_ai_prompt.sql
@@01_tables/24_ai_query_log.sql

PROMPT ===== Import tables
@@02_staging/01_import_run.sql
@@02_staging/02_rejected_record.sql

PROMPT ===== Grants to URUGO_API
@@01_tables/99_grants.sql

PROMPT ===== Reference data
@@07_seed/01_location.sql
@@07_seed/02_service_category.sql
@@07_seed/03_government_program.sql
@@07_seed/04_scenario_parameter.sql
@@07_seed/05_service_cost.sql
@@07_seed/06_poverty_history.sql
@@07_seed/07_ai_prompt.sql

PROMPT ===== Views (phase 4): before the packages, which read some of them
@@05_views/01_v_district_need.sql
@@05_views/02_v_scenario_allocation.sql
@@05_views/03_v_support.sql
@@05_views/04_v_infrastructure_gap.sql
@@05_views/05_v_forecast.sql

PROMPT ===== Packages (phases 3 and 4)
@@03_packages/install_packages.sql

PROMPT ===== Triggers (after the packages they call)
@@04_triggers/install_triggers.sql

PROMPT ===== Check
SELECT COUNT(*) AS tables_created FROM user_tables;
SELECT location_type, COUNT(*) AS n FROM location GROUP BY location_type ORDER BY 1;

SPOOL OFF
PROMPT UHIS install finished.
PROMPT Next, as URUGO_API: @08_api/install_api.sql (the interface packages, Option B)
EXIT
