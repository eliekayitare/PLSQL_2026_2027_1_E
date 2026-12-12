-- Run this one time as a privileged Oracle account.
-- Replace C:\oracle_land_etl with an Oracle-readable local directory.
ALTER SESSION SET CONTAINER = XEPDB1;
ALTER SESSION SET CURRENT_SCHEMA = lecturer;
CREATE OR REPLACE DIRECTORY land_etl_dir AS 'C:\oracle_land_etl';
GRANT READ, WRITE ON DIRECTORY land_etl_dir TO lecturer;

BEGIN
  EXECUTE IMMEDIATE 'DROP TABLE lecturer.ext_raw_land_data';
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE != -942 THEN RAISE; END IF;
END;
/

CREATE TABLE ext_raw_land_data (
  parcel_id VARCHAR2(30),
  province VARCHAR2(100),
  district VARCHAR2(100),
  sector VARCHAR2(100),
  land_right_type VARCHAR2(30),
  current_status VARCHAR2(30),
  holder_name VARCHAR2(150),
  evidence_type VARCHAR2(30),
  occupation_years VARCHAR2(30),
  transaction_date VARCHAR2(30),
  application_status VARCHAR2(30),
  dispute_status VARCHAR2(30),
  officer_assigned_district VARCHAR2(100)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY land_etl_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY NEWLINE
    SKIP 1
    BADFILE land_etl_dir:'land_bad.bad'
    DISCARDFILE land_etl_dir:'land_discard.dis'
    LOGFILE land_etl_dir:'land_load.log'
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    MISSING FIELD VALUES ARE NULL
    (
      parcel_id CHAR(30),
      province CHAR(100),
      district CHAR(100),
      sector CHAR(100),
      land_right_type CHAR(30),
      current_status CHAR(30),
      holder_name CHAR(150),
      evidence_type CHAR(30),
      occupation_years CHAR(30),
      transaction_date CHAR(30),
      application_status CHAR(30),
      dispute_status CHAR(30),
      officer_assigned_district CHAR(100)
    )
  )
  LOCATION ('raw_land_data.csv')
) REJECT LIMIT UNLIMITED;
