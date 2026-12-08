-- STG_OTHER_EXP: external table over C:\uhis\data\eicv7_other_exp.csv (EICV7 S9C, other expenditure).
-- Schema-on-read: the data stays in the CSV file; Oracle reads it when queried.
-- Every column is VARCHAR2, so a bad value never stops a row from reaching staging:
-- PKG_IMPORT decides what is valid. source_row = line number in the CSV file.
-- Lines end with LF (0X'0A'): on Windows, DELIMITED BY NEWLINE would expect CR+LF.
CREATE TABLE stg_other_exp (
  source_row     NUMBER,
  hhid           VARCHAR2(40),
  s9cq1          VARCHAR2(40),
  s9cq2          VARCHAR2(40)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY uhis_data_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY 0X'0A'
    CHARACTERSET AL32UTF8
    SKIP 1
    BADFILE uhis_data_dir:'stg_other_exp.bad'
    LOGFILE uhis_data_dir:'stg_other_exp.log'
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    MISSING FIELD VALUES ARE NULL
    (
      source_row     RECNUM,
      hhid           CHAR(40),
      s9cq1          CHAR(40),
      s9cq2          CHAR(40)
    )
  )
  LOCATION ('eicv7_other_exp.csv')
)
REJECT LIMIT UNLIMITED;
