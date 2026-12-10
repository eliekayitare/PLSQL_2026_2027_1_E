-- SQL*Loader control file: loads the unpivoted NISR CSV into the staging table.
-- Run from the project folder:
--   sqlldr danny@//localhost:1521/xepdb1   (asks for the password) control=etl/stg_nisr_raw.ctl log=etl/stg_nisr_raw.log
-- Every column is loaded as text; no cleaning happens here.
OPTIONS (DIRECT=FALSE, ERRORS=0)
LOAD DATA
CHARACTERSET UTF8
INFILE 'etl/nisr_long.csv'
APPEND
INTO TABLE stg_nisr_raw
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
TRAILING NULLCOLS
(
    source_file  CHAR(100),
    sheet_name   CHAR(60),
    table_title  CHAR(300),
    excel_row    INTEGER EXTERNAL,
    row_label    CHAR(200),
    col_group    CHAR(200),
    col_label    CHAR(200),
    raw_value    CHAR(100),
    load_status  CONSTANT 'NEW'
)
