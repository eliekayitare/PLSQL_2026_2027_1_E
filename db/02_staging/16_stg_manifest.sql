-- STG_MANIFEST: external table over C:\uhis\data\eicv7_manifest.csv (catalogue: source file, rows, columns, checksum).
-- Schema-on-read: the data stays in the CSV file; Oracle reads it when queried.
-- Every column is VARCHAR2, so a bad value never stops a row from reaching staging:
-- PKG_IMPORT decides what is valid. source_row = line number in the CSV file.
-- Lines end with LF (0X'0A'): on Windows, DELIMITED BY NEWLINE would expect CR+LF.
CREATE TABLE stg_manifest (
  source_row     NUMBER,
  file_key       VARCHAR2(40),
  csv_file       VARCHAR2(40),
  source_member  VARCHAR2(120),
  row_count      VARCHAR2(40),
  column_count   VARCHAR2(40),
  source_sha256  VARCHAR2(64)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY uhis_data_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY 0X'0A'
    CHARACTERSET AL32UTF8
    SKIP 1
    BADFILE uhis_data_dir:'stg_manifest.bad'
    LOGFILE uhis_data_dir:'stg_manifest.log'
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    MISSING FIELD VALUES ARE NULL
    (
      source_row     RECNUM,
      file_key       CHAR(40),
      csv_file       CHAR(40),
      source_member  CHAR(120),
      row_count      CHAR(40),
      column_count   CHAR(40),
      source_sha256  CHAR(64)
    )
  )
  LOCATION ('eicv7_manifest.csv')
)
REJECT LIMIT UNLIMITED;
