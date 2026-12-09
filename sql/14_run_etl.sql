-- =====================================================================
-- 14_run_etl.sql  (run as RSAMS)
-- Runs the big-data pipeline as the Data Officer:
--   CSV -> EXT_* (external) -> STG_* (staging) -> production tables
-- Takes about 1-3 minutes for 413 356 rows.
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET VERIFY OFF
SET TIMING ON
ACCEPT officer_pw PROMPT 'Password for officer "officer1": ' HIDE

BEGIN
  pkg_security.login('officer1', '&officer_pw');
  pkg_etl.run_full_load(p_stage => TRUE);
  pkg_security.logout;
END;
/

PROMPT
PROMPT Row counts after the load:
SELECT 'COLLISIONS' t, COUNT(*) n FROM collisions UNION ALL
SELECT 'VEHICLES',      COUNT(*)   FROM vehicles   UNION ALL
SELECT 'CASUALTIES',    COUNT(*)   FROM casualties UNION ALL
SELECT 'ETL_REJECTS',   COUNT(*)   FROM etl_rejects;

PROMPT Rejected / cleaned / flagged rows by reason:
SELECT source_table, action_taken, reason_code, COUNT(*) n
  FROM etl_rejects GROUP BY source_table, action_taken, reason_code ORDER BY 1, 2, 4 DESC;

-- gather optimizer statistics so the analysis views are fast
BEGIN
  DBMS_STATS.GATHER_SCHEMA_STATS(USER);
END;
/
SET TIMING OFF
