-- Step 6D (part 2). Run as HEHE_RW_PROJECT using F5, after 08a.
WHENEVER SQLERROR EXIT SQL.SQLCODE
BEGIN
    IF USER <> 'HEHE_RW' THEN
        RAISE_APPLICATION_ERROR(-20001, 'Connect as HEHE_RW.');
    END IF;
END;
/
-- Read raw CSV values as text so PL/SQL can validate them later.
CREATE TABLE ext_rw_survey (
    gender VARCHAR2(100), source_key VARCHAR2(128), age VARCHAR2(100),
    survey_weight VARCHAR2(100), province_id VARCHAR2(100), district_id VARCHAR2(100),
    residence_code VARCHAR2(100), education_code VARCHAR2(100),
    drinking_frequency VARCHAR2(100), drinking_quantity VARCHAR2(100),
    cluster_id VARCHAR2(100), stratum_id VARCHAR2(100)
)
ORGANIZATION EXTERNAL (
    TYPE ORACLE_LOADER
    DEFAULT DIRECTORY hehe_rw_data_dir
    ACCESS PARAMETERS (
        RECORDS DELIMITED BY NEWLINE
        CHARACTERSET AL32UTF8
        SKIP 1
        NOBADFILE NODISCARDFILE NOLOGFILE
        FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
        MISSING FIELD VALUES ARE NULL
        (gender CHAR(100), source_key CHAR(128), age CHAR(100),
         survey_weight CHAR(100), province_id CHAR(100), district_id CHAR(100),
         residence_code CHAR(100), education_code CHAR(100),
         drinking_frequency CHAR(100), drinking_quantity CHAR(100),
         cluster_id CHAR(100), stratum_id CHAR(100))
    )
    LOCATION ('rwanda_survey_raw.csv')
) REJECT LIMIT 0;

CREATE TABLE ext_rw_history (
    country VARCHAR2(100), observation_year VARCHAR2(100), consumption_value VARCHAR2(100)
)
ORGANIZATION EXTERNAL (
    TYPE ORACLE_LOADER
    DEFAULT DIRECTORY hehe_rw_data_dir
    ACCESS PARAMETERS (
        RECORDS DELIMITED BY NEWLINE
        CHARACTERSET AL32UTF8
        SKIP 1
        NOBADFILE NODISCARDFILE NOLOGFILE
        FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
        MISSING FIELD VALUES ARE NULL
        (country CHAR(100), observation_year CHAR(100), consumption_value CHAR(100))
    )
    LOCATION ('rwanda_alcohol_history.csv')
) REJECT LIMIT 0;

SELECT COUNT(*) AS survey_rows FROM ext_rw_survey;
SELECT COUNT(*) AS history_rows FROM ext_rw_history;
SELECT gender, COUNT(*) AS total_rows FROM ext_rw_survey GROUP BY gender ORDER BY gender;
