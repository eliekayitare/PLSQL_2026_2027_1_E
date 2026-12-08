-- STG_HOUSEHOLD: external table over C:\uhis\data\eicv7_household.csv (EICV7 household file: water, energy, internet, toilet).
-- Schema-on-read: the data stays in the CSV file; Oracle reads it when queried.
-- Every column is VARCHAR2, so a bad value never stops a row from reaching staging:
-- PKG_IMPORT decides what is valid. source_row = line number in the CSV file.
-- Lines end with LF (0X'0A'): on Windows, DELIMITED BY NEWLINE would expect CR+LF.
CREATE TABLE stg_household (
  source_row     NUMBER,
  hhid           VARCHAR2(40),
  s5cq1          VARCHAR2(40),
  s5cq2a         VARCHAR2(40),
  s5cq2b         VARCHAR2(40),
  s5cq14         VARCHAR2(40),
  s5cq16         VARCHAR2(40),
  s5cq20a        VARCHAR2(40),
  s5cq25         VARCHAR2(40)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY uhis_data_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY 0X'0A'
    CHARACTERSET AL32UTF8
    SKIP 1
    BADFILE uhis_data_dir:'stg_household.bad'
    LOGFILE uhis_data_dir:'stg_household.log'
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    MISSING FIELD VALUES ARE NULL
    (
      source_row     RECNUM,
      hhid           CHAR(40),
      s5cq1          CHAR(40),
      s5cq2a         CHAR(40),
      s5cq2b         CHAR(40),
      s5cq14         CHAR(40),
      s5cq16         CHAR(40),
      s5cq20a        CHAR(40),
      s5cq25         CHAR(40)
    )
  )
  LOCATION ('eicv7_household.csv')
)
REJECT LIMIT UNLIMITED;
