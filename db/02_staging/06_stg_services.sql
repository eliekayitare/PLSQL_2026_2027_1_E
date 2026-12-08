-- STG_SERVICES: external table over C:\uhis\data\eicv7_services.csv (EICV7 section 5F, access to 15 basic services).
-- Schema-on-read: the data stays in the CSV file; Oracle reads it when queried.
-- Every column is VARCHAR2, so a bad value never stops a row from reaching staging:
-- PKG_IMPORT decides what is valid. source_row = line number in the CSV file.
-- Lines end with LF (0X'0A'): on Windows, DELIMITED BY NEWLINE would expect CR+LF.
CREATE TABLE stg_services (
  source_row     NUMBER,
  hhid           VARCHAR2(40),
  s5fq0          VARCHAR2(40),
  s5fq1          VARCHAR2(40),
  s5fq3a         VARCHAR2(40),
  s5fq3b         VARCHAR2(40),
  s5fq4          VARCHAR2(40),
  s5fq6          VARCHAR2(40)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY uhis_data_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY 0X'0A'
    CHARACTERSET AL32UTF8
    SKIP 1
    BADFILE uhis_data_dir:'stg_services.bad'
    LOGFILE uhis_data_dir:'stg_services.log'
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    MISSING FIELD VALUES ARE NULL
    (
      source_row     RECNUM,
      hhid           CHAR(40),
      s5fq0          CHAR(40),
      s5fq1          CHAR(40),
      s5fq3a         CHAR(40),
      s5fq3b         CHAR(40),
      s5fq4          CHAR(40),
      s5fq6          CHAR(40)
    )
  )
  LOCATION ('eicv7_services.csv')
)
REJECT LIMIT UNLIMITED;
