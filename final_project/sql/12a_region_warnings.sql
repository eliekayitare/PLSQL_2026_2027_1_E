-- =============================================================
-- Final Project | Phase 12a : region_warnings
-- Author : Keza Edwina | ID: 28073
-- =============================================================
-- Project : Global Earthquake Monitoring and Alert System
-- Run as  : quake_owner (connection QUAKE_DB), service XEPDB1
-- Purpose : table and view for the warnings raised from the
--           next-month prediction
-- =============================================================

SET SERVEROUTPUT ON

BEGIN
  EXECUTE IMMEDIATE 'DROP TABLE region_warnings PURGE';
EXCEPTION WHEN OTHERS THEN
  IF SQLCODE != -942 THEN RAISE; END IF;
END;
/

CREATE TABLE region_warnings (
  warning_id       NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  region_id        NUMBER NOT NULL REFERENCES regions(region_id),
  target_year      NUMBER(4) NOT NULL,
  target_month     NUMBER(2) NOT NULL,
  method           VARCHAR2(30) NOT NULL,
  predicted_count  NUMBER(10,2) NOT NULL,
  normal_count     NUMBER(10,2) NOT NULL,
  ratio            NUMBER(8,2),
  risk_level       VARCHAR2(10) NOT NULL,
  created_by       VARCHAR2(50) DEFAULT USER,
  created_at       TIMESTAMP DEFAULT SYSTIMESTAMP,
  CONSTRAINT ck_warning_risk CHECK (risk_level IN ('ELEVATED','HIGH'))
);

CREATE OR REPLACE VIEW v_q5_region_warnings AS
SELECT r.region_name, w.target_year, w.target_month, w.method,
       w.predicted_count, w.normal_count, w.ratio, w.risk_level
FROM   region_warnings w
JOIN   regions r ON r.region_id = w.region_id;

SELECT COUNT(*) AS tables_created FROM user_tables
WHERE table_name NOT IN ('EXT_EARTHQUAKES','STG_EARTHQUAKES');