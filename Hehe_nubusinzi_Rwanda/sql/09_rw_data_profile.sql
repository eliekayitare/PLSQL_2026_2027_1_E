-- Step 6E: inspect raw data without changing any records.
-- Run as HEHE_RW_PROJECT using F5.
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
ALTER SESSION SET NLS_NUMERIC_CHARACTERS = '.,';
BEGIN
    IF USER <> 'HEHE_RW' THEN
        RAISE_APPLICATION_ERROR(-20001, 'Connect as HEHE_RW.');
    END IF;
END;
/
PROMPT === 1. Survey completeness ===
SELECT COUNT(*) total_rows,
       COUNT(*) - COUNT(source_key) missing_keys,
       COUNT(*) - COUNT(age) missing_age,
       COUNT(*) - COUNT(drinking_frequency) missing_frequency,
       COUNT(*) - COUNT(drinking_quantity) missing_quantity,
       COUNT(*) - COUNT(survey_weight) missing_weight
FROM stg_rw_survey;

PROMPT === 2. Duplicate respondent keys ===
SELECT COUNT(*) AS duplicate_groups FROM (
    SELECT gender, source_key FROM stg_rw_survey
    GROUP BY gender, source_key HAVING COUNT(*) > 1
);

PROMPT === 3. Invalid demographic values ===
-- Convert safely: invalid text becomes NULL, rather than stopping the query.
SELECT COUNT(CASE WHEN gender IS NULL OR gender NOT IN ('F','M') THEN 1 END) bad_gender,
       COUNT(CASE WHEN NOT REGEXP_LIKE(source_key, '^[0-9a-f]{64}$') OR source_key IS NULL THEN 1 END) bad_key,
       COUNT(CASE WHEN age IS NULL OR NOT REGEXP_LIKE(age,'^[0-9]+$') OR TO_NUMBER(age DEFAULT NULL ON CONVERSION ERROR) NOT BETWEEN 15 AND 59 THEN 1 END) bad_age,
       COUNT(CASE WHEN NVL(TO_NUMBER(survey_weight DEFAULT NULL ON CONVERSION ERROR),0) <= 0 THEN 1 END) bad_weight,
       COUNT(CASE WHEN residence_code IS NULL OR residence_code NOT IN ('1','2') THEN 1 END) bad_residence,
       COUNT(CASE WHEN education_code IS NULL OR education_code NOT IN ('0','1','2','3') THEN 1 END) other_education
FROM stg_rw_survey;

PROMPT === 4. District and province mapping ===
SELECT COUNT(*) AS invalid_geography
FROM stg_rw_survey s LEFT JOIN districts d
ON d.district_id = TO_NUMBER(s.district_id DEFAULT NULL ON CONVERSION ERROR)
AND d.province_id = TO_NUMBER(s.province_id DEFAULT NULL ON CONVERSION ERROR)
WHERE d.district_id IS NULL;
SELECT gender, COUNT(DISTINCT district_id) AS districts,
       MIN(TO_NUMBER(age DEFAULT NULL ON CONVERSION ERROR)) min_age,
       MAX(TO_NUMBER(age DEFAULT NULL ON CONVERSION ERROR)) max_age
FROM stg_rw_survey GROUP BY gender ORDER BY gender;

PROMPT === 5. Frequency codes and quantity completeness ===
-- Keep special codes visible. Do not assume they are ordinary day counts.
SELECT gender, drinking_frequency, COUNT(*) total_rows,
       COUNT(drinking_quantity) quantity_present,
       COUNT(*) - COUNT(drinking_quantity) quantity_missing
FROM stg_rw_survey
GROUP BY gender, drinking_frequency
ORDER BY gender, TO_NUMBER(drinking_frequency DEFAULT NULL ON CONVERSION ERROR);

PROMPT === 6. Quantity codes and unusual values ===
SELECT gender, drinking_quantity, COUNT(*) total_rows
FROM stg_rw_survey WHERE drinking_quantity IS NOT NULL
GROUP BY gender, drinking_quantity
ORDER BY gender, TO_NUMBER(drinking_quantity DEFAULT NULL ON CONVERSION ERROR);

PROMPT === 7. Sampling variables ===
SELECT gender, COUNT(*) - COUNT(cluster_id) missing_cluster,
       COUNT(*) - COUNT(stratum_id) missing_stratum,
       COUNT(DISTINCT cluster_id) clusters,
       COUNT(DISTINCT stratum_id) strata
FROM stg_rw_survey GROUP BY gender ORDER BY gender;

PROMPT === 8. Historical data checks ===
SELECT COUNT(*) total_rows,
       COUNT(DISTINCT observation_year) distinct_years,
       MIN(TO_NUMBER(observation_year DEFAULT NULL ON CONVERSION ERROR)) first_year,
       MAX(TO_NUMBER(observation_year DEFAULT NULL ON CONVERSION ERROR)) last_year,
       COUNT(CASE WHEN country IS NULL OR country <> 'RWA' THEN 1 END) bad_country,
       COUNT(CASE WHEN observation_year IS NULL OR NOT REGEXP_LIKE(observation_year,'^[0-9]{4}$') OR TO_NUMBER(observation_year DEFAULT NULL ON CONVERSION ERROR) NOT BETWEEN 2000 AND 2024 THEN 1 END) bad_year,
       COUNT(CASE WHEN NVL(TO_NUMBER(consumption_value DEFAULT NULL ON CONVERSION ERROR),-1) < 0 THEN 1 END) bad_value
FROM stg_rw_history;

PROMPT === 9. Final tables before loading ===
SELECT 'RESPONDENTS' table_name, COUNT(*) total_rows FROM respondents
UNION ALL SELECT 'ALCOHOL_RESPONSES', COUNT(*) FROM alcohol_responses
UNION ALL SELECT 'ALCOHOL_HISTORY', COUNT(*) FROM alcohol_history;
PROMPT Profiling complete. No data modified.
