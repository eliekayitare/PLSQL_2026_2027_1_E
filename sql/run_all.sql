-- =====================================================================
-- run_all.sql   (connect as RSAMS to XEPDB1, then: @run_all.sql)
-- Builds the whole system in order. 00_setup_users.sql must have been
-- run as SYSTEM first.
-- In SQL Developer: open this file and press F5 (Run Script) - the
-- working directory must be this sql/ folder.
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE ON
WHENEVER SQLERROR CONTINUE

PROMPT ===== 01 tables =====
@@01_tables.sql
PROMPT ===== 02 staging (external tables) =====
@@02_staging.sql
PROMPT ===== 03 lookups =====
@@03_lookups.sql
PROMPT ===== 04 security + errors =====
@@04_pkg_security.sql
PROMPT ===== 05 triggers =====
@@05_triggers.sql
PROMPT ===== 06 ETL package =====
@@06_pkg_etl.sql
PROMPT ===== 07 data officer package =====
@@07_pkg_data_ops.sql
PROMPT ===== 08 admin package =====
@@08_pkg_admin.sql
PROMPT ===== 09 views =====
@@09_views.sql
PROMPT ===== 10 analyst package =====
@@10_pkg_analyst.sql
PROMPT ===== 11 prediction + chatbot packages =====
@@11_pkg_prediction_chat.sql
PROMPT ===== 12 grants =====
@@12_grants.sql
PROMPT ===== 17 hotspot finder (innovation) =====
@@17_hotspots.sql

PROMPT ===== invalid objects (should be none) =====
SELECT object_type, object_name FROM user_objects WHERE status = 'INVALID';
SHOW ERRORS

PROMPT ===== 13 users =====
@@13_seed_users.sql
PROMPT ===== 14 ETL load =====
@@14_run_etl.sql
PROMPT Done. Next: notebooks/03_prediction.ipynb (or sql/15_predictions_data.sql), then sql/16_demo_tests.sql
