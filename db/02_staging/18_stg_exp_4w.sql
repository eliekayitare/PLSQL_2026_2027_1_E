-- STG_EXP_4W: external table over C:\uhis\data\eicv7_exp_4w.csv (EICV7 S8A2, non-food items bought in the last 4 weeks).
-- Schema-on-read: the data stays in the CSV file; Oracle reads it when queried.
-- Every column is VARCHAR2, so a bad value never stops a row from reaching staging:
-- PKG_IMPORT decides what is valid. source_row = line number in the CSV file.
-- Lines end with LF (0X'0A'): on Windows, DELIMITED BY NEWLINE would expect CR+LF.
CREATE TABLE stg_exp_4w (
  source_row     NUMBER,
  hhid           VARCHAR2(40),
  s8a2q0         VARCHAR2(40),
  s8a2q2         VARCHAR2(40),
  s8a2q3         VARCHAR2(40)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY uhis_data_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY 0X'0A'
    CHARACTERSET AL32UTF8
    SKIP 1
    BADFILE uhis_data_dir:'stg_exp_4w.bad'
    LOGFILE uhis_data_dir:'stg_exp_4w.log'
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    MISSING FIELD VALUES ARE NULL
    (
      source_row     RECNUM,
      hhid           CHAR(40),
      s8a2q0         CHAR(40),
      s8a2q2         CHAR(40),
      s8a2q3         CHAR(40)
    )
  )
  LOCATION ('eicv7_exp_4w.csv')
)
REJECT LIMIT UNLIMITED;
