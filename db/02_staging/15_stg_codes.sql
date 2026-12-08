-- STG_CODES: external table over C:\uhis\data\eicv7_codes.csv (code lists (value labels) exported with the data).
-- Schema-on-read: the data stays in the CSV file; Oracle reads it when queried.
-- Every column is VARCHAR2, so a bad value never stops a row from reaching staging:
-- PKG_IMPORT decides what is valid. source_row = line number in the CSV file.
-- Lines end with LF (0X'0A'): on Windows, DELIMITED BY NEWLINE would expect CR+LF.
CREATE TABLE stg_codes (
  source_row     NUMBER,
  file_key       VARCHAR2(40),
  column_name    VARCHAR2(40),
  code           VARCHAR2(40),
  label          VARCHAR2(200)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY uhis_data_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY 0X'0A'
    CHARACTERSET AL32UTF8
    SKIP 1
    BADFILE uhis_data_dir:'stg_codes.bad'
    LOGFILE uhis_data_dir:'stg_codes.log'
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    MISSING FIELD VALUES ARE NULL
    (
      source_row     RECNUM,
      file_key       CHAR(40),
      column_name    CHAR(40),
      code           CHAR(40),
      label          CHAR(200)
    )
  )
  LOCATION ('eicv7_codes.csv')
)
REJECT LIMIT UNLIMITED;
