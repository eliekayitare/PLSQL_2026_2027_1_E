-- =====================================================================
-- File    : 00_build_schema.sql
-- Purpose : builds the whole database (tables, seed data, packages,
--           triggers, views) in the right order.
-- Run     : SQL Developer, connection Agri_prod_Management (danny@xepdb1),
--           open this file and press F5 (Run Script).
--           Then load the data (see README "How to run"), then run
--           12_load_and_forecast.sql and 10_demo_data_and_tests.sql.
-- WARNING : file 01 DROPS and recreates every project table.
-- =====================================================================
SET DEFINE OFF
SET SERVEROUTPUT ON SIZE UNLIMITED
@@01_create_tables.sql
@@02_seed_reference.sql
@@03_security_pkg.sql
@@04_ops_pkg.sql
@@05_etl_pkg.sql
@@06_triggers.sql
@@07_views.sql
@@08_analytics_pkg.sql
@@09_ui_pkg.sql
@@11_ai_pkg.sql

EXEC DBMS_UTILITY.compile_schema(USER, FALSE)

PROMPT === Objects that are NOT valid (should be none) ===
SELECT object_type, object_name FROM user_objects WHERE status <> 'VALID' ORDER BY 1, 2;
