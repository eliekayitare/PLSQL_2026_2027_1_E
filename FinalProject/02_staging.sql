/*
  Project : Youth Jobs Tracker
  Student : Keza Uluat Kendra (29083)
  Course  : INSY 8311 Database Development with PL/SQL
  File    : 02_staging.sql
  Purpose : Read the raw NISR CSV through an external table and copy it into STG_LFS
  Run as  : youth_jobs
*/

CREATE TABLE ext_lfs (
  person_id      VARCHAR2(50),
  household_id   VARCHAR2(50),
  province       VARCHAR2(100),
  district       VARCHAR2(100),
  urban_rural    VARCHAR2(50),
  sex            VARCHAR2(50),
  age            VARCHAR2(50),
  education      VARCHAR2(100),
  labour_status  VARCHAR2(100),
  occupation     VARCHAR2(200),
  sector         VARCHAR2(100),
  usual_hours    VARCHAR2(50),
  survey_weight  VARCHAR2(50),
  survey_year    VARCHAR2(50)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY lfs_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY NEWLINE
    CHARACTERSET AL32UTF8
    SKIP 1
    BADFILE lfs_dir:'ext_lfs.bad'
    LOGFILE lfs_dir:'ext_lfs.log'
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    MISSING FIELD VALUES ARE NULL
  )
  LOCATION ('lfs2023_staging.csv')
)
REJECT LIMIT UNLIMITED;

INSERT INTO stg_lfs
SELECT * FROM ext_lfs;

COMMIT;

SELECT COUNT(*) AS rows_in_staging FROM stg_lfs;

SELECT * FROM stg_lfs WHERE ROWNUM <= 5;
