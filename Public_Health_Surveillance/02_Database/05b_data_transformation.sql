-- PHDS DATA TRANSFORMATION

SET SERVEROUTPUT ON;

-- 1. COVID-19 DATA TRANSFORMATION

INSERT INTO surveillance_records (
    country_id,
    disease_id,
    batch_id,
    report_date,
    period_type,
    case_type,
    cases,
    deaths,
    period_start_date,
    period_end_date
)
SELECT
    c.country_id,
    d.disease_id,
    s.batch_id,
    TO_DATE(TRIM(s.date_reported), 'YYYY-MM-DD'),
    'DAILY',
    'REPORTED',
    s.new_cases,
    s.new_deaths,
    TO_DATE(TRIM(s.date_reported), 'YYYY-MM-DD'),
    TO_DATE(TRIM(s.date_reported), 'YYYY-MM-DD')
FROM stg_covid19 s
JOIN countries c
    ON c.country_code = UPPER(TRIM(s.country_code))
JOIN diseases d
    ON d.disease_name = 'COVID-19'
WHERE s.date_reported IS NOT NULL
  AND (s.new_cases >= 0 OR s.new_cases IS NULL)
  AND (s.new_deaths >= 0 OR s.new_deaths IS NULL);

-- Verify transformed COVID-19 records

SELECT COUNT(*) AS covid_records
FROM surveillance_records
WHERE batch_id = 1;
COMMIT;

-- 2. IDSR DATA TRANSFORMATION

INSERT INTO surveillance_records (
    country_id,
    disease_id,
    batch_id,
    report_date,
    period_type,
    case_type,
    cases,
    deaths,
    period_start_date,
    period_end_date
)
WITH prepared_data AS (
    SELECT
        s.batch_id,

        UPPER(
            REPLACE(
                REPLACE(TRIM(s.spatial_dim), CHR(39), ''),
                UNISTR('\2019'), ''
            )
        ) AS country_name,

        CASE
            WHEN UPPER(TRIM(s.disease)) IN
                ('DENGUE', 'DENGUE FEVER')
                THEN 'DENGUE FEVER'

            WHEN UPPER(TRIM(s.disease)) IN
                ('DRANCUCUNLIASIS', 'GUINEA WORM')
                THEN 'DRACUNCULIASIS'

            WHEN UPPER(TRIM(s.disease)) = 'EBOLA'
                THEN 'EBOLA VIRUS DISEASE'

            WHEN UPPER(TRIM(s.disease)) = 'FLU'
                THEN 'INFLUENZA'

            WHEN UPPER(TRIM(s.disease)) = 'ILI'
                THEN 'INFLUENZA-LIKE ILLNESS'

            WHEN UPPER(TRIM(s.disease)) = 'SYPHILLIS'
                THEN 'SYPHILIS'

            ELSE UPPER(TRIM(s.disease))
        END AS disease_name,

        TRUNC(
            TO_DATE(
                TRIM(s.epi_year) || '-01-04',
                'YYYY-MM-DD'
            ),
            'IW'
        ) + (TO_NUMBER(s.epi_week) - 1) * 7
        AS week_start,

        TO_NUMBER(
            s.numeric_value DEFAULT NULL
            ON CONVERSION ERROR
        ) AS case_count

    FROM stg_idsr s
    WHERE s.spatial_dim IS NOT NULL
      AND s.disease IS NOT NULL
      AND REGEXP_LIKE(TRIM(s.epi_year), '^[0-9]{4}$')
      AND REGEXP_LIKE(TRIM(s.epi_week), '^[0-9]{1,2}$')
      AND s.indicator_code = 'IDSR_CASES_SUSP_A0'
)
SELECT
    c.country_id,
    d.disease_id,
    p.batch_id,
    p.week_start + 6,
    'WEEKLY',
    'SUSPECTED',
    CASE
        WHEN COUNT(DISTINCT p.case_count) <= 1
        THEN MAX(p.case_count)
        ELSE NULL
    END,
    NULL,
    p.week_start,
    p.week_start + 6

FROM prepared_data p

JOIN countries c
    ON UPPER(
        REPLACE(
            REPLACE(TRIM(c.country_name), CHR(39), ''),
            UNISTR('\2019'), ''
        )
    ) = p.country_name

JOIN diseases d
    ON UPPER(TRIM(d.disease_name)) = p.disease_name

WHERE (p.case_count >= 0 OR p.case_count IS NULL)

GROUP BY
    c.country_id,
    d.disease_id,
    p.batch_id,
    p.week_start;

-- Verify transformed IDSR records

SELECT COUNT(*) AS idsr_records
FROM surveillance_records
WHERE batch_id = 2;
COMMIT;

-- 3. CHOLERA DATA TRANSFORMATION

INSERT INTO surveillance_records (
    country_id,
    disease_id,
    batch_id,
    report_date,
    period_type,
    case_type,
    cases,
    deaths,
    period_start_date,
    period_end_date
)
SELECT
    c.country_id,
    d.disease_id,
    s.batch_id,
    TO_DATE(TRIM(s.last_epiwk), 'YYYY-MM-DD'),
    'CUSTOM',
    'REPORTED',
    TO_NUMBER(s.case_total),
    TO_NUMBER(s.death_total),
    TO_DATE(TRIM(s.first_epiwk), 'YYYY-MM-DD'),
    TO_DATE(TRIM(s.last_epiwk), 'YYYY-MM-DD')

FROM stg_cholera s

JOIN countries c
    ON UPPER(TRIM(c.country_name)) =
       UPPER(TRIM(s.adm0_name))

JOIN diseases d
    ON d.disease_name = 'CHOLERA'

WHERE s.first_epiwk IS NOT NULL
  AND s.last_epiwk IS NOT NULL
  AND (TO_NUMBER(s.case_total) >= 0
       OR s.case_total IS NULL)
  AND (TO_NUMBER(s.death_total) >= 0
       OR s.death_total IS NULL);

-- Verify transformed Cholera records

SELECT COUNT(*) AS cholera_records
FROM surveillance_records
WHERE batch_id = 3;
COMMIT;

-- 4. HEALTH FACILITIES TRANSFORMATION

-- 4.1 Populate districts

MERGE INTO districts d
USING (
    SELECT DISTINCT
        c.country_id,
        TRIM(s.admin1) AS district_name
    FROM stg_health_facilities s
    JOIN countries c
        ON UPPER(TRIM(c.country_name)) =
           UPPER(TRIM(s.country))
    WHERE TRIM(s.admin1) IS NOT NULL
) src
ON (
    d.country_id = src.country_id
    AND d.district_name = src.district_name
)
WHEN NOT MATCHED THEN
    INSERT (country_id, district_name)
    VALUES (src.country_id, src.district_name);


-- 4.2 Populate facility types

MERGE INTO facility_types f
USING (
    SELECT DISTINCT
        NVL(TRIM(facility_t), 'UNKNOWN') AS type_name
    FROM stg_health_facilities
) src
ON (f.type_name = src.type_name)

WHEN NOT MATCHED THEN
    INSERT (type_name)
    VALUES (src.type_name);


-- 4.3 Populate health facilities

INSERT INTO health_facilities (
    country_id,
    district_id,
    facility_type_id,
    facility_name,
    ownership,
    latitude,
    longitude,
    status
)
WITH prepared_data AS (
    SELECT
        s.*,
        TO_NUMBER(
            s.lat DEFAULT NULL ON CONVERSION ERROR
        ) AS lat_value,
        TO_NUMBER(
            s.longitude DEFAULT NULL ON CONVERSION ERROR
        ) AS lon_value
    FROM stg_health_facilities s
)
SELECT DISTINCT
    c.country_id,
    d.district_id,
    f.facility_type_id,
    TRIM(s.facility_n),
    TRIM(s.ownership),

    CASE
        WHEN s.lat_value BETWEEN -90 AND 90
         AND s.lon_value BETWEEN -180 AND 180
         AND NOT (s.lat_value = 0 AND s.lon_value = 0)
        THEN s.lat_value
        ELSE NULL
    END,

    CASE
        WHEN s.lat_value BETWEEN -90 AND 90
         AND s.lon_value BETWEEN -180 AND 180
         AND NOT (s.lat_value = 0 AND s.lon_value = 0)
        THEN s.lon_value
        ELSE NULL
    END,

    'ACTIVE'

FROM prepared_data s

JOIN countries c
    ON UPPER(TRIM(c.country_name)) =
       UPPER(TRIM(s.country))

LEFT JOIN districts d
    ON d.country_id = c.country_id
    AND d.district_name = TRIM(s.admin1)

JOIN facility_types f
    ON f.type_name =
       NVL(TRIM(s.facility_t), 'UNKNOWN')

WHERE TRIM(s.facility_n) IS NOT NULL;


-- 4.4 Verify transformation results

SELECT 'DISTRICTS' AS table_name,
       COUNT(*) AS total_records
FROM districts

UNION ALL

SELECT 'FACILITY_TYPES', COUNT(*)
FROM facility_types

UNION ALL

SELECT 'HEALTH_FACILITIES', COUNT(*)
FROM health_facilities;
COMMIT;