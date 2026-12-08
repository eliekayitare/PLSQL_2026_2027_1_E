-- STG_NSDS: external table over C:\uhis\data\eicv7_nsds.csv (EICV7 S9D4, nutrition sensitive direct support).
-- Schema-on-read: the data stays in the CSV file; Oracle reads it when queried.
-- Every column is VARCHAR2, so a bad value never stops a row from reaching staging:
-- PKG_IMPORT decides what is valid. source_row = line number in the CSV file.
-- Lines end with LF (0X'0A'): on Windows, DELIMITED BY NEWLINE would expect CR+LF.
CREATE TABLE stg_nsds (
  source_row     NUMBER,
  hhid           VARCHAR2(40),
  pid            VARCHAR2(40),
  s9d4q1         VARCHAR2(40),
  s9d4q8a        VARCHAR2(40),
  s9d4q8b        VARCHAR2(40),
  s9d4q8c        VARCHAR2(40),
  s9d4q8d        VARCHAR2(40)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY uhis_data_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY 0X'0A'
    CHARACTERSET AL32UTF8
    SKIP 1
    BADFILE uhis_data_dir:'stg_nsds.bad'
    LOGFILE uhis_data_dir:'stg_nsds.log'
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    MISSING FIELD VALUES ARE NULL
    (
      source_row     RECNUM,
      hhid           CHAR(40),
      pid            CHAR(40),
      s9d4q1         CHAR(40),
      s9d4q8a        CHAR(40),
      s9d4q8b        CHAR(40),
      s9d4q8c        CHAR(40),
      s9d4q8d        CHAR(40)
    )
  )
  LOCATION ('eicv7_nsds.csv')
)
REJECT LIMIT UNLIMITED;
