-- STG_VUP_FS: external table over C:\uhis\data\eicv7_vup_fs.csv (EICV7 S9D5, VUP financial services).
-- Schema-on-read: the data stays in the CSV file; Oracle reads it when queried.
-- Every column is VARCHAR2, so a bad value never stops a row from reaching staging:
-- PKG_IMPORT decides what is valid. source_row = line number in the CSV file.
-- Lines end with LF (0X'0A'): on Windows, DELIMITED BY NEWLINE would expect CR+LF.
CREATE TABLE stg_vup_fs (
  source_row     NUMBER,
  hhid           VARCHAR2(40),
  pid            VARCHAR2(40),
  s9d5q1         VARCHAR2(40),
  s9d5q2         VARCHAR2(40),
  s9d5q4         VARCHAR2(40)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY uhis_data_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY 0X'0A'
    CHARACTERSET AL32UTF8
    SKIP 1
    BADFILE uhis_data_dir:'stg_vup_fs.bad'
    LOGFILE uhis_data_dir:'stg_vup_fs.log'
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    MISSING FIELD VALUES ARE NULL
    (
      source_row     RECNUM,
      hhid           CHAR(40),
      pid            CHAR(40),
      s9d5q1         CHAR(40),
      s9d5q2         CHAR(40),
      s9d5q4         CHAR(40)
    )
  )
  LOCATION ('eicv7_vup_fs.csv')
)
REJECT LIMIT UNLIMITED;
