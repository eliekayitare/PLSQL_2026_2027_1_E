-- =============================================================
-- Final Project | Phase 11a : model_results
-- Author : Keza Edwina | ID: 28073
-- =============================================================
-- Project : Global Earthquake Monitoring and Alert System
-- Run as  : quake_owner (connection QUAKE_DB), service XEPDB1
-- Purpose : table that stores the comparison of the two prediction
--           methods (written by the 11_ml_prediction notebook)
-- =============================================================

SET SERVEROUTPUT ON

BEGIN
  EXECUTE IMMEDIATE 'DROP TABLE model_results PURGE';
EXCEPTION WHEN OTHERS THEN
  IF SQLCODE != -942 THEN RAISE; END IF;
END;
/

CREATE TABLE model_results (
  result_id  NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  method     VARCHAR2(30) NOT NULL,
  mae        NUMBER(10,4),
  rmse       NUMBER(10,4),
  test_rows  NUMBER,
  is_best    CHAR(1) DEFAULT 'N' NOT NULL,
  run_at     TIMESTAMP DEFAULT SYSTIMESTAMP,
  CONSTRAINT ck_model_best CHECK (is_best IN ('Y','N'))
);

SELECT COUNT(*) AS tables_created FROM user_tables
WHERE table_name NOT IN ('EXT_EARTHQUAKES','STG_EARTHQUAKES');