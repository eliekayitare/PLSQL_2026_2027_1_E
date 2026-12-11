-- ===============================================================================
-- SafeHer | 02_staging_external.sql
-- PURPOSE:   STG_WB_RAW is an EXTERNAL table. It does not store the data.
-- It lets Oracle read the CSV file directly, exactly  as it is.
-- Every column is plain text, so nothing is changed or lost before we clean it.
-- AUTHOR: Munyemana Umuhoza Delice Christella | ID: 28208
-- ===============================================================================
CREATE TABLE stg_wb_raw (
  country_name VARCHAR2(200),
  country_code VARCHAR2(20),
  series_name  VARCHAR2(500),
  series_code  VARCHAR2(100),
  y2001 VARCHAR2(50),
  y2002 VARCHAR2(50),
  y2003 VARCHAR2(50),
  y2004 VARCHAR2(50),
  y2005 VARCHAR2(50),
  y2006 VARCHAR2(50),
  y2007 VARCHAR2(50),
  y2008 VARCHAR2(50),
  y2009 VARCHAR2(50),
  y2010 VARCHAR2(50),
  y2011 VARCHAR2(50),
  y2012 VARCHAR2(50),
  y2013 VARCHAR2(50),
  y2014 VARCHAR2(50),
  y2015 VARCHAR2(50),
  y2016 VARCHAR2(50),
  y2017 VARCHAR2(50),
  y2018 VARCHAR2(50),
  y2019 VARCHAR2(50),
  y2020 VARCHAR2(50),
  y2021 VARCHAR2(50),
  y2022 VARCHAR2(50),
  y2023 VARCHAR2(50),
  y2024 VARCHAR2(50),
  y2025 VARCHAR2(50)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY safeher_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY NEWLINE
    CHARACTERSET UTF8
    SKIP 1
    NOBADFILE NODISCARDFILE NOLOGFILE
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' LRTRIM
    MISSING FIELD VALUES ARE NULL
  )
  LOCATION ('gender_stats_raw.csv')
)
REJECT LIMIT UNLIMITED;


SELECT COUNT(*) AS lines_read FROM stg_wb_raw;


SELECT country_name, series_code, y2015
FROM   stg_wb_raw
WHERE  ROWNUM <= 5;


SELECT country_name, country_code, series_code
FROM   stg_wb_raw
WHERE  country_code IS NULL;