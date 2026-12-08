-- STG_PERSON: external table over C:\uhis\data\eicv7_person.csv (EICV7 person file).
-- Schema-on-read: the data stays in the CSV file; Oracle reads it when queried.
-- Every column is VARCHAR2, so a bad value never stops a row from reaching staging:
-- PKG_IMPORT decides what is valid. source_row = line number in the CSV file.
-- Lines end with LF (0X'0A'): on Windows, DELIMITED BY NEWLINE would expect CR+LF.
CREATE TABLE stg_person (
  source_row     NUMBER,
  hhid           VARCHAR2(40),
  pid            VARCHAR2(40),
  s1q1           VARCHAR2(40),
  s1q2           VARCHAR2(40),
  s1q3y          VARCHAR2(40),
  s1q14          VARCHAR2(40),
  s3q2           VARCHAR2(40),
  s3q3           VARCHAR2(40),
  s3q7           VARCHAR2(40),
  s3q8           VARCHAR2(40),
  s3q9           VARCHAR2(40),
  s3q10          VARCHAR2(40),
  s3q11          VARCHAR2(40),
  s3q12          VARCHAR2(40),
  s4aq7          VARCHAR2(40)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY uhis_data_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY 0X'0A'
    CHARACTERSET AL32UTF8
    SKIP 1
    BADFILE uhis_data_dir:'stg_person.bad'
    LOGFILE uhis_data_dir:'stg_person.log'
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    MISSING FIELD VALUES ARE NULL
    (
      source_row     RECNUM,
      hhid           CHAR(40),
      pid            CHAR(40),
      s1q1           CHAR(40),
      s1q2           CHAR(40),
      s1q3y          CHAR(40),
      s1q14          CHAR(40),
      s3q2           CHAR(40),
      s3q3           CHAR(40),
      s3q7           CHAR(40),
      s3q8           CHAR(40),
      s3q9           CHAR(40),
      s3q10          CHAR(40),
      s3q11          CHAR(40),
      s3q12          CHAR(40),
      s4aq7          CHAR(40)
    )
  )
  LOCATION ('eicv7_person.csv')
)
REJECT LIMIT UNLIMITED;
