-- =============================================================
-- Clean Water Access Tracker
-- File   : 05_staging.sql
-- Purpose: Connect Oracle to the C:\water_data folder and read
--          the two CSV files as external tables (raw, no cleaning).
--          Also a table that counts the fixes made during loading.
-- =============================================================

CREATE OR REPLACE DIRECTORY water_data_dir AS 'C:\water_data';

CREATE TABLE stg_households_ext (
  hhid           VARCHAR2(40),
  district_name  VARCHAR2(60),
  province_code  VARCHAR2(10),
  area_code      VARCHAR2(10),
  water_source   VARCHAR2(10),
  minutes_water  VARCHAR2(10),
  treats_water   VARCHAR2(10),
  toilet_type    VARCHAR2(10),
  electricity    VARCHAR2(10),
  hh_size        VARCHAR2(10),
  weight_raw     VARCHAR2(20)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY water_data_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY 0x'0A'
    NOBADFILE NOLOGFILE NODISCARDFILE
    SKIP 1
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    MISSING FIELD VALUES ARE NULL
  )
  LOCATION ('households_raw.csv')
)
REJECT LIMIT UNLIMITED;

CREATE TABLE stg_members_ext (
  hhid           VARCHAR2(40),
  line_no        VARCHAR2(10),
  usual_resident VARCHAR2(10),
  sex_code       VARCHAR2(10),
  age_raw        VARCHAR2(10),
  edu_code       VARCHAR2(10)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY water_data_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY 0x'0A'
    NOBADFILE NOLOGFILE NODISCARDFILE
    SKIP 1
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    MISSING FIELD VALUES ARE NULL
  )
  LOCATION ('members_raw.csv')
)
REJECT LIMIT UNLIMITED;

CREATE TABLE load_fix_counts (
  load_id    NUMBER        CONSTRAINT fk_fix_load REFERENCES load_runs(load_id),
  fix_code   VARCHAR2(30)  CONSTRAINT nn_fix_code NOT NULL,
  fix_text   VARCHAR2(200) CONSTRAINT nn_fix_text NOT NULL,
  row_count  NUMBER        CONSTRAINT nn_fix_count NOT NULL,
  CONSTRAINT pk_load_fix_counts PRIMARY KEY (load_id, fix_code)
);

SELECT COUNT(*) FROM stg_households_ext;
SELECT COUNT(*) FROM stg_members_ext;