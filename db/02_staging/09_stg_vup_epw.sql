-- STG_VUP_EPW: external table over C:\uhis\data\eicv7_vup_epw.csv (EICV7 S9D3, VUP expanded public works).
-- Schema-on-read: the data stays in the CSV file; Oracle reads it when queried.
-- Every column is VARCHAR2, so a bad value never stops a row from reaching staging:
-- PKG_IMPORT decides what is valid. source_row = line number in the CSV file.
-- Lines end with LF (0X'0A'): on Windows, DELIMITED BY NEWLINE would expect CR+LF.
CREATE TABLE stg_vup_epw (
  source_row     NUMBER,
  hhid           VARCHAR2(40),
  pid            VARCHAR2(40),
  s9d3q1         VARCHAR2(40),
  s9d3q10        VARCHAR2(40)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY uhis_data_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY 0X'0A'
    CHARACTERSET AL32UTF8
    SKIP 1
    BADFILE uhis_data_dir:'stg_vup_epw.bad'
    LOGFILE uhis_data_dir:'stg_vup_epw.log'
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    MISSING FIELD VALUES ARE NULL
    (
      source_row     RECNUM,
      hhid           CHAR(40),
      pid            CHAR(40),
      s9d3q1         CHAR(40),
      s9d3q10        CHAR(40)
    )
  )
  LOCATION ('eicv7_vup_epw.csv')
)
REJECT LIMIT UNLIMITED;
