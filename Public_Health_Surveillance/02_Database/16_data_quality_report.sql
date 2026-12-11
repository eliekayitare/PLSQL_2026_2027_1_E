SET SERVEROUTPUT ON;

-- PHDS DATA QUALITY AND REJECTION REPORT

-- 1. IDSR rejected records

INSERT INTO rejected_records (
    batch_id,
    source_row_number,
    raw_data,
    rejection_reason,
    rejected_at
)
WITH prepared AS (
    SELECT
        s.*,

        UPPER(
            REPLACE(
                REPLACE(TRIM(s.spatial_dim), CHR(39), ''),
                UNISTR('\2019'), ''
            )
        ) AS normalized_country,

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
        END AS normalized_disease

    FROM stg_idsr s
    WHERE s.batch_id = 2
),
classified AS (
    SELECT
        p.*,

        CASE
            WHEN p.spatial_dim IS NULL
                THEN 'Missing country or regional aggregate'

            WHEN p.disease IS NULL
                THEN 'Missing disease name'

            WHEN p.epi_year IS NULL
              OR NOT REGEXP_LIKE(
                  TRIM(p.epi_year), '^[0-9]{4}$'
              )
                THEN 'Invalid epidemiological year'

            WHEN p.epi_week IS NULL
              OR NOT REGEXP_LIKE(
                  TRIM(p.epi_week), '^[0-9]{1,2}$'
              )
                THEN 'Invalid epidemiological week format'

            WHEN p.indicator_code IS NULL
              OR p.indicator_code <> 'IDSR_CASES_SUSP_A0'
                THEN 'Indicator outside transformation scope'

            WHEN TO_NUMBER(
                p.numeric_value DEFAULT NULL
                ON CONVERSION ERROR
            ) < 0
                THEN 'Negative suspected case count'

            WHEN NOT EXISTS (
                SELECT 1
                FROM countries c
                WHERE UPPER(
                    REPLACE(
                        REPLACE(
                            TRIM(c.country_name),
                            CHR(39), ''
                        ),
                        UNISTR('\2019'), ''
                    )
                ) = p.normalized_country
            )
                THEN 'Country not matched'

            WHEN NOT EXISTS (
                SELECT 1
                FROM diseases d
                WHERE UPPER(TRIM(d.disease_name))
                      = p.normalized_disease
            )
                THEN 'Disease not matched'

            ELSE NULL

        END AS reason

    FROM prepared p
)
SELECT
    s.batch_id,
    s.source_row_number,

    JSON_OBJECT(
        'staging_id' VALUE s.staging_id,
        'country' VALUE s.spatial_dim,
        'disease' VALUE s.disease,
        'epi_year' VALUE s.epi_year,
        'epi_week' VALUE s.epi_week,
        'numeric_value' VALUE s.numeric_value,
        'indicator_code' VALUE s.indicator_code
        RETURNING CLOB
    ),

    s.reason,
    SYSTIMESTAMP

FROM classified s

WHERE s.reason IS NOT NULL

AND NOT EXISTS (
    SELECT 1
    FROM rejected_records r
    WHERE r.batch_id = s.batch_id
      AND r.source_row_number = s.source_row_number
);


-- 2. Health facility rejected records

INSERT INTO rejected_records (
    batch_id,
    source_row_number,
    raw_data,
    rejection_reason,
    rejected_at
)
WITH classified AS (
    SELECT
        s.*,

        CASE
            WHEN TRIM(s.facility_n) IS NULL
                THEN 'Missing facility name'

            WHEN NOT EXISTS (
                SELECT 1
                FROM countries c
                WHERE UPPER(TRIM(c.country_name))
                      = UPPER(TRIM(s.country))
            )
                THEN 'Country not matched'

            WHEN NOT EXISTS (
                SELECT 1
                FROM facility_types f
                WHERE f.type_name =
                      NVL(TRIM(s.facility_t), 'UNKNOWN')
            )
                THEN 'Facility type not matched'

            ELSE NULL

        END AS reason

    FROM stg_health_facilities s
    WHERE s.batch_id = 4
)
SELECT
    s.batch_id,
    s.source_row_number,

    JSON_OBJECT(
        'staging_id' VALUE s.staging_id,
        'country' VALUE s.country,
        'district' VALUE s.admin1,
        'facility_name' VALUE s.facility_n,
        'facility_type' VALUE s.facility_t,
        'ownership' VALUE s.ownership,
        'latitude' VALUE s.lat,
        'longitude' VALUE s.longitude,
        'location_source' VALUE s.ll_source
        RETURNING CLOB
    ),

    s.reason,
    SYSTIMESTAMP

FROM classified s

WHERE s.reason IS NOT NULL

AND NOT EXISTS (
    SELECT 1
    FROM rejected_records r
    WHERE r.batch_id = s.batch_id
      AND r.source_row_number = s.source_row_number
);


-- 3. Rejection summary view

CREATE OR REPLACE VIEW vw_rejection_summary AS
SELECT
    b.batch_id,
    b.file_name,
    r.rejection_reason,
    COUNT(*) AS total_rejected

FROM rejected_records r

JOIN import_batches b
    ON r.batch_id = b.batch_id

GROUP BY
    b.batch_id,
    b.file_name,
    r.rejection_reason;


-- 4. Data quality report

CREATE OR REPLACE VIEW vw_data_quality_report AS
WITH transformed AS (
    SELECT
        batch_id,
        COUNT(*) AS total_transformed
    FROM surveillance_records
    GROUP BY batch_id

    UNION ALL

    SELECT
        4,
        COUNT(*)
    FROM health_facilities
),
rejections AS (
    SELECT
        batch_id,
        COUNT(*) AS total_rejected
    FROM rejected_records
    GROUP BY batch_id
)
SELECT
    b.batch_id,
    b.file_name,
    b.total_records AS imported_records,

    NVL(t.total_transformed, 0)
        AS transformed_records,

    NVL(r.total_rejected, 0)
        AS logged_rejections,

    b.total_records
        - NVL(t.total_transformed, 0)
        - NVL(r.total_rejected, 0)
        AS remaining_difference,

    ROUND(
        NVL(t.total_transformed, 0)
        / NULLIF(b.total_records, 0) * 100,
        2
    ) AS transformation_percentage

FROM import_batches b

LEFT JOIN transformed t
    ON b.batch_id = t.batch_id

LEFT JOIN rejections r
    ON b.batch_id = r.batch_id;


-- 5. Final verification

SELECT
    batch_id,
    rejection_reason,
    total_rejected
FROM vw_rejection_summary
ORDER BY batch_id, rejection_reason;


SELECT
    batch_id,
    imported_records,
    transformed_records,
    logged_rejections,
    remaining_difference,
    transformation_percentage
FROM vw_data_quality_report
ORDER BY batch_id;


SELECT COUNT(*) AS total_rejected_records
FROM rejected_records;


SELECT COUNT(*) AS total_surveillance_records
FROM surveillance_records;


SELECT COUNT(*) AS total_health_facilities
FROM health_facilities;


COMMIT;