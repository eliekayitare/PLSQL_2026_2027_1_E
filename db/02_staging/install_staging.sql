-- Phase 2.3: create the external tables over the CSV files in C:\uhis\data, then check
-- that Oracle reads exactly as many rows as the converter wrote (eicv7_manifest.csv).
-- Run as URUGO from the db folder:  sqlplus urugo@localhost:1521/XEPDB1 '@02_staging/install_staging.sql'
WHENEVER SQLERROR EXIT FAILURE
SET FEEDBACK ON

-- re-runnable: drop the external tables first (they hold no data, only the definition)
BEGIN
  FOR t IN (SELECT table_name FROM user_external_tables) LOOP
    EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name;
  END LOOP;
END;
/
@@03_stg_poverty.sql
@@04_stg_household.sql
@@05_stg_person.sql
@@06_stg_services.sql
@@07_stg_vup_ds.sql
@@08_stg_vup_cpw.sql
@@09_stg_vup_epw.sql
@@10_stg_nsds.sql
@@11_stg_vup_fs.sql
@@12_stg_transfers_in.sql
@@13_stg_other_exp.sql
@@14_stg_savings.sql
@@15_stg_codes.sql
@@16_stg_manifest.sql
@@17_stg_exp_12m.sql
@@18_stg_exp_4w.sql

PROMPT ===== Rows Oracle reads vs rows in the manifest (all 14 lines must say OK)
SET LINESIZE 120 PAGESIZE 50 FEEDBACK OFF
COLUMN file_key  FORMAT A14
COLUMN in_file   FORMAT 999,999,999
COLUMN read_by_oracle FORMAT 999,999,999
COLUMN result    FORMAT A6
WITH counted AS (
  SELECT 'poverty' k, COUNT(*) n FROM stg_poverty UNION ALL
  SELECT 'household',    COUNT(*) FROM stg_household UNION ALL
  SELECT 'person',       COUNT(*) FROM stg_person UNION ALL
  SELECT 'services',     COUNT(*) FROM stg_services UNION ALL
  SELECT 'vup_ds',       COUNT(*) FROM stg_vup_ds UNION ALL
  SELECT 'vup_cpw',      COUNT(*) FROM stg_vup_cpw UNION ALL
  SELECT 'vup_epw',      COUNT(*) FROM stg_vup_epw UNION ALL
  SELECT 'nsds',         COUNT(*) FROM stg_nsds UNION ALL
  SELECT 'vup_fs',       COUNT(*) FROM stg_vup_fs UNION ALL
  SELECT 'transfers_in', COUNT(*) FROM stg_transfers_in UNION ALL
  SELECT 'other_exp',    COUNT(*) FROM stg_other_exp UNION ALL
  SELECT 'savings',      COUNT(*) FROM stg_savings UNION ALL
  SELECT 'exp_12m',      COUNT(*) FROM stg_exp_12m UNION ALL
  SELECT 'exp_4w',       COUNT(*) FROM stg_exp_4w
)
SELECT m.file_key,
       TO_NUMBER(m.row_count) AS in_file,
       c.n                    AS read_by_oracle,
       CASE WHEN c.n = TO_NUMBER(m.row_count) THEN 'OK' ELSE 'DIFF' END AS result
FROM stg_manifest m
JOIN counted c ON c.k = m.file_key
ORDER BY m.file_key;
EXIT
