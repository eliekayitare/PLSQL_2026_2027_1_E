-- STG_POVERTY: external table over C:\uhis\data\eicv7_poverty.csv (EICV7 poverty file, the household master).
-- Schema-on-read: the data stays in the CSV file; Oracle reads it when queried.
-- Every column is VARCHAR2, so a bad value never stops a row from reaching staging:
-- PKG_IMPORT decides what is valid. source_row = line number in the CSV file.
-- Lines end with LF (0X'0A'): on Windows, DELIMITED BY NEWLINE would expect CR+LF.
CREATE TABLE stg_poverty (
  source_row     NUMBER,
  hhid           VARCHAR2(40),
  clust          VARCHAR2(40),
  province       VARCHAR2(40),
  district       VARCHAR2(40),
  ur             VARCHAR2(40),
  member         VARCHAR2(40),
  ae             VARCHAR2(40),
  weight         VARCHAR2(40),
  pop_wt         VARCHAR2(40),
  cons1          VARCHAR2(40),
  cons1ae        VARCHAR2(40),
  quintile       VARCHAR2(40),
  poverty        VARCHAR2(40),
  exp1           VARCHAR2(40),
  exp4           VARCHAR2(40),
  exp5           VARCHAR2(40),
  sol_jan        VARCHAR2(40)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY uhis_data_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY 0X'0A'
    CHARACTERSET AL32UTF8
    SKIP 1
    BADFILE uhis_data_dir:'stg_poverty.bad'
    LOGFILE uhis_data_dir:'stg_poverty.log'
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    MISSING FIELD VALUES ARE NULL
    (
      source_row     RECNUM,
      hhid           CHAR(40),
      clust          CHAR(40),
      province       CHAR(40),
      district       CHAR(40),
      ur             CHAR(40),
      member         CHAR(40),
      ae             CHAR(40),
      weight         CHAR(40),
      pop_wt         CHAR(40),
      cons1          CHAR(40),
      cons1ae        CHAR(40),
      quintile       CHAR(40),
      poverty        CHAR(40),
      exp1           CHAR(40),
      exp4           CHAR(40),
      exp5           CHAR(40),
      sol_jan        CHAR(40)
    )
  )
  LOCATION ('eicv7_poverty.csv')
)
REJECT LIMIT UNLIMITED;
