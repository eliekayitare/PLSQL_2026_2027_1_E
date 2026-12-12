-- =====================================================================
-- 02_staging.sql : raw data goes here first, untouched (all VARCHAR2)
--
-- STEP A (once, as SYS / DBA):
--   CREATE OR REPLACE DIRECTORY tsa_dir AS 'C:\sllpas\data';   -- folder on the DB server
--   GRANT READ, WRITE ON DIRECTORY tsa_dir TO <your_user>;
--   Put tsa_claims.csv in that folder.
--
-- STEP B: run this script as your project user.
--
-- NO DIRECTORY ACCESS? (e.g. Oracle XE in Docker, cloud DB)
--   Skip the external table. Create a normal table with the SAME name and
--   columns and import the CSV with SQL Developer (right-click table >
--   Import Data), or SQL*Loader:
--     CREATE TABLE ext_tsa_claims (claim_number VARCHAR2(60), date_received VARCHAR2(40),
--       incident_date VARCHAR2(40), airport_code VARCHAR2(20), airport_name VARCHAR2(200),
--       airline_name VARCHAR2(200), claim_type VARCHAR2(200), claim_site VARCHAR2(200),
--       item VARCHAR2(400), claim_amount VARCHAR2(40), status VARCHAR2(100),
--       close_amount VARCHAR2(40), disposition VARCHAR2(100));
--   The load package works the same either way.
--
-- IMPORTANT: open the CSV header and check the column order matches below.
-- If the file has a different order, change the order here, not in the CSV.
-- =====================================================================

BEGIN EXECUTE IMMEDIATE 'DROP TABLE ext_tsa_claims'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

CREATE TABLE ext_tsa_claims (
  claim_number  VARCHAR2(60),
  date_received VARCHAR2(40),
  incident_date VARCHAR2(40),
  airport_code  VARCHAR2(20),
  airport_name  VARCHAR2(200),
  airline_name  VARCHAR2(200),
  claim_type    VARCHAR2(200),
  claim_site    VARCHAR2(200),
  item          VARCHAR2(1000),   -- longest value in the file is 834 characters
  claim_amount  VARCHAR2(40),
  status        VARCHAR2(400),    -- 5,381 rows have a 125-character "Insufficient; one of..." status
  close_amount  VARCHAR2(40),
  disposition   VARCHAR2(100)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY tsa_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY NEWLINE
    NOLOGFILE NOBADFILE NODISCARDFILE
    SKIP 1
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    MISSING FIELD VALUES ARE NULL
    REJECT ROWS WITH ALL NULL FIELDS
  )
  LOCATION ('tsa_claims.csv')
)
REJECT LIMIT UNLIMITED;

-- Quick check: must show exactly 204,267 rows (the number of records in the CSV).
-- If it shows fewer, Oracle is silently skipping rows (a column here is too short):
-- widen that column. No row may disappear before the load report.
-- SELECT COUNT(*) FROM ext_tsa_claims;
-- SELECT * FROM ext_tsa_claims FETCH FIRST 10 ROWS ONLY;
