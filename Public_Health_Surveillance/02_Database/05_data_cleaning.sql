-- PHDS DATA CLEANING AND VALIDATION

SET SERVEROUTPUT ON;

-- 1. COVID-19 missing values

SELECT COUNT(*) AS total_records,
       COUNT(*) - COUNT(country_code) AS missing_country,
       COUNT(*) - COUNT(date_reported) AS missing_date,
       COUNT(*) - COUNT(new_cases) AS missing_cases
FROM stg_covid19;


-- 2. IDSR missing values

SELECT COUNT(*) AS total_records,
       COUNT(*) - COUNT(disease) AS missing_disease,
       COUNT(*) - COUNT(spatial_dim) AS missing_country,
       COUNT(*) - COUNT(epi_week_id) AS missing_week,
       COUNT(*) - COUNT(numeric_value) AS missing_cases
FROM stg_idsr;


-- 3. Health facility missing values

SELECT COUNT(*) AS total_records,
       COUNT(*) - COUNT(country) AS missing_country,
       COUNT(*) - COUNT(facility_n) AS missing_name,
       COUNT(*) - COUNT(facility_t) AS missing_type,
       COUNT(*) - COUNT(lat) AS missing_latitude,
       COUNT(*) - COUNT(longitude) AS missing_longitude
FROM stg_health_facilities;


-- 4. Cholera missing values

SELECT COUNT(*) AS total_records,
       COUNT(*) - COUNT(iso_3_code) AS missing_country,
       COUNT(*) - COUNT(first_epiwk) AS missing_start,
       COUNT(*) - COUNT(last_epiwk) AS missing_end,
       COUNT(*) - COUNT(case_total) AS missing_cases
FROM stg_cholera;


-- 5. Check IDSR demographic dimensions

SELECT sex_dim,
       age_dim,
       COUNT(*) AS total_records
FROM stg_idsr
GROUP BY sex_dim, age_dim
ORDER BY total_records DESC;


-- 6. Check IDSR reporting date format

SELECT DISTINCT epi_week_id,
       epi_year,
       epi_week,
       time_dim
FROM stg_idsr
FETCH FIRST 10 ROWS ONLY;


-- 7. Check automatic ID generation

SELECT table_name,
       column_name,
       generation_type
FROM user_tab_identity_cols
ORDER BY table_name;
-- 8. SUPPORT CUSTOM DISEASE REPORTING PERIODS

ALTER TABLE surveillance_records ADD (
    period_start_date DATE,
    period_end_date DATE
);

ALTER TABLE surveillance_records
DROP CONSTRAINT chk_surv_period;

ALTER TABLE surveillance_records
ADD CONSTRAINT chk_surv_period
CHECK (
    period_type IN (
        'DAILY',
        'WEEKLY',
        'MONTHLY',
        'YEARLY',
        'CUSTOM'
    )
);

ALTER TABLE surveillance_records
ADD CONSTRAINT chk_surv_period_dates
CHECK (
    period_end_date >= period_start_date
);

-- 9. DISEASE STANDARDIZATION AND TRANSFORMATION

MERGE INTO diseases d
USING (
    SELECT 'COVID-19' AS disease_name FROM dual

    UNION

    SELECT 'CHOLERA' FROM dual

    UNION

    SELECT DISTINCT
        CASE
            WHEN UPPER(TRIM(disease)) IN
                ('DENGUE', 'DENGUE FEVER')
            THEN 'DENGUE FEVER'
            ELSE UPPER(TRIM(disease))
        END
    FROM stg_idsr
    WHERE TRIM(disease) IS NOT NULL
) s
ON (UPPER(TRIM(d.disease_name)) = s.disease_name)

WHEN NOT MATCHED THEN
    INSERT (disease_name)
    VALUES (s.disease_name);

COMMIT;

-- Verify disease records

SELECT disease_id,
       disease_name
FROM diseases
ORDER BY disease_name;

SELECT COUNT(*) AS total_diseases
FROM diseases;

-- 10. DISEASE NAME CORRECTION

DELETE FROM diseases
WHERE disease_name IN (
    'DRANCUCUNLIASIS',
    'GUINEA WORM',
    'EBOLA',
    'FLU',
    'ILI'
);

UPDATE diseases
SET disease_name = 'SYPHILIS'
WHERE disease_name = 'SYPHILLIS';

COMMIT;

-- Verify standardized diseases

SELECT COUNT(*) AS total_diseases
FROM diseases;

-- 11. COUNTRY STANDARDIZATION AND TRANSFORMATION

MERGE INTO countries c
USING (
    SELECT UPPER(TRIM(country_code)) AS country_code,
           MAX(TRIM(country)) AS country_name,
           MAX(TRIM(who_region)) AS region_name
    FROM stg_covid19
    WHERE TRIM(country_code) IS NOT NULL
      AND TRIM(country) IS NOT NULL
    GROUP BY UPPER(TRIM(country_code))
) s
ON (c.country_code = s.country_code)

WHEN NOT MATCHED THEN
    INSERT (country_code, country_name, region_name)
    VALUES (s.country_code, s.country_name, s.region_name);

COMMIT;

SELECT COUNT(*) AS total_countries
FROM countries;