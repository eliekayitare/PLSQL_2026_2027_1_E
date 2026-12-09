-- Compile the packages. Order matters: errors, then the two SPECS, then the two
-- BODIES (each body uses the other package's spec). PKG_IMPORT is compiled by
-- run_import.sql, because it needs the staging tables of phase 2.
@@01_pkg_errors.sql
@@02_pkg_audit_spec.sql
@@03_pkg_security_spec.sql
@@04_pkg_audit_body.sql
@@05_pkg_security_body.sql
@@06_pkg_assessment.sql
@@07_pkg_scenario.sql
@@08_pkg_mutuelle.sql
@@09_pkg_infrastructure.sql
@@10_pkg_forecast.sql
@@11_pkg_reports.sql
@@12_pkg_ask_data.sql
@@99_api_grants.sql
