WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
SET DEFINE OFF
SET SERVEROUTPUT ON SIZE UNLIMITED

-- Run connected to LECTURER in XEPDB1; completed batches are not reloaded.
ALTER SESSION SET CURRENT_SCHEMA = LECTURER;

DECLARE
    l_required_tables PLS_INTEGER;
BEGIN
    SELECT COUNT(*)
    INTO l_required_tables
    FROM all_tables
    WHERE owner = 'LECTURER'
      AND table_name IN (
        'EXT_RAW_LAND_DATA',
        'STG_RAW_LAND_DATA',
        'LAND_CLAIM_DETAILS'
    );

    IF l_required_tables <> 3 THEN
        RAISE_APPLICATION_ERROR(-20010,
            'ETL objects are missing. Run 02_etl_setup.sql once as SYSDBA first.');
    END IF;
END;
/

CREATE OR REPLACE PROCEDURE load_raw_land_data (
    p_batch_id IN VARCHAR2
) AS
    c_limit CONSTANT PLS_INTEGER := 500;

    CURSOR c_external IS
        SELECT parcel_id, province, district, sector, land_right_type,
               current_status, holder_name, evidence_type, occupation_years,
               transaction_date, application_status, dispute_status,
               officer_assigned_district
        FROM ext_raw_land_data;

    TYPE t_external_rows IS TABLE OF c_external%ROWTYPE INDEX BY PLS_INTEGER;
    TYPE t_number_array IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
    TYPE t_varchar_array IS TABLE OF VARCHAR2(4000) INDEX BY PLS_INTEGER;
    TYPE t_seen_ids IS TABLE OF BOOLEAN INDEX BY VARCHAR2(100);

    CURSOR c_stage IS
        SELECT *
        FROM stg_raw_land_data
        WHERE batch_id = p_batch_id
        ORDER BY source_row_number;

    TYPE t_stage_rows IS TABLE OF c_stage%ROWTYPE INDEX BY PLS_INTEGER;

    CURSOR c_parcels IS
        SELECT s.staging_id,
               s.source_row_number,
               UPPER(TRIM(s.parcel_id)) AS parcel_number,
               sec.sector_id
        FROM stg_raw_land_data s
        JOIN provinces p
          ON UPPER(p.province_name) =
             UPPER(CASE
                 WHEN UPPER(TRIM(s.province)) IN ('KIGALI', 'KIGALI CITY')
                     THEN 'Kigali City'
                 ELSE INITCAP(REGEXP_REPLACE(
                     TRIM(s.province), '[[:space:]]+Province$', '', 1, 0, 'i'))
             END)
        JOIN districts d
          ON d.province_id = p.province_id
         AND UPPER(d.district_name) = UPPER(INITCAP(TRIM(s.district)))
        JOIN sectors sec
          ON sec.district_id = d.district_id
         AND UPPER(sec.sector_name) = UPPER(INITCAP(TRIM(s.sector)))
        WHERE s.batch_id = p_batch_id
          AND s.load_status = 'READY'
        ORDER BY s.source_row_number;

    TYPE t_parcel_row IS RECORD (
        staging_id NUMBER,
        source_row_number NUMBER,
        parcel_number VARCHAR2(50),
        sector_id NUMBER
    );
    TYPE t_parcel_rows IS TABLE OF t_parcel_row INDEX BY PLS_INTEGER;

    e_bulk_errors EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_bulk_errors, -24381);

    l_external_rows t_external_rows;
    l_source_row_numbers t_number_array;
    l_stage_rows t_stage_rows;
    l_parcel_rows t_parcel_rows;
    l_seen t_seen_ids;
    l_stage_ids t_number_array;
    l_stage_statuses t_varchar_array;
    l_stage_reasons t_varchar_array;
    l_reject_row_keys t_varchar_array;
    l_reject_reasons t_varchar_array;
    l_failure_stage_ids t_number_array;
    l_failure_row_keys t_varchar_array;
    l_failure_reasons t_varchar_array;
    l_source_row_number NUMBER := 0;
    l_batch_count NUMBER;
    l_loaded_count NUMBER;
    l_rejected_count NUMBER;
    l_detail_count NUMBER;
    l_external_count NUMBER;
    l_reason VARCHAR2(2000);
    l_parcel_id VARCHAR2(100);
    l_province VARCHAR2(100);
    l_district VARCHAR2(100);
    l_sector VARCHAR2(100);
    l_right_type VARCHAR2(100);
    l_registration_status VARCHAR2(30);
    l_evidence_type VARCHAR2(30);
    l_application_status VARCHAR2(20);
    l_dispute_status VARCHAR2(20);
    l_transaction_date DATE;
    l_occupation_years NUMBER;
    l_valid_date NUMBER;
    l_array_index PLS_INTEGER;
    l_error_message VARCHAR2(2000);

    FUNCTION is_missing(p_value IN VARCHAR2) RETURN BOOLEAN IS
    BEGIN
        RETURN p_value IS NULL OR UPPER(TRIM(p_value)) = 'NULL';
    END;

    FUNCTION canonical_province(p_value IN VARCHAR2) RETURN VARCHAR2 IS
        l_value VARCHAR2(100);
    BEGIN
        IF is_missing(p_value) THEN
            RETURN NULL;
        END IF;

        l_value := UPPER(TRIM(p_value));
        IF l_value IN ('KIGALI', 'KIGALI CITY') THEN
            RETURN 'Kigali City';
        END IF;

        RETURN INITCAP(REGEXP_REPLACE(
            TRIM(p_value), '[[:space:]]+Province$', '', 1, 0, 'i'));
    END;

    FUNCTION canonical_registration_status(p_value IN VARCHAR2)
        RETURN VARCHAR2 IS
        l_value VARCHAR2(100) := UPPER(TRIM(p_value));
    BEGIN
        IF l_value IN ('UNREGISTERED', 'UNREGISTERED?', 'UNREGISTERD') THEN
            RETURN 'UNREGISTERED';
        ELSIF l_value = 'PARTIALLY_REGISTERED' THEN
            RETURN 'PARTIALLY_REGISTERED';
        ELSIF l_value IN ('REGISTERED', 'REGISTRD') THEN
            RETURN 'REGISTERED';
        ELSIF l_value = 'PENDING_REG' THEN
            RETURN 'PENDING_REGISTRATION';
        END IF;

        RETURN NULL;
    END;

    FUNCTION canonical_evidence_type(p_value IN VARCHAR2)
        RETURN VARCHAR2 IS
        l_value VARCHAR2(100) := UPPER(TRIM(p_value));
    BEGIN
        IF l_value IN ('INHERITANCE', 'INHERIT') THEN
            RETURN 'INHERITANCE';
        ELSIF l_value IN ('FAMILY_GIFT', 'FAMILY GIFT', 'GIFT') THEN
            RETURN 'FAMILY_GIFT';
        ELSIF l_value IN ('LONG_TERM_OCCUPATION', 'OCCUPATION') THEN
            RETURN 'LONG_TERM_OCCUPATION';
        END IF;

        RETURN NULL;
    END;

    FUNCTION canonical_application_status(p_value IN VARCHAR2)
        RETURN VARCHAR2 IS
        l_value VARCHAR2(100) := UPPER(TRIM(p_value));
    BEGIN
        IF is_missing(p_value) THEN
            RETURN NULL;
        ELSIF l_value IN ('APPROVED', 'PENDING', 'OVERDUE', 'REJECTED') THEN
            RETURN l_value;
        END IF;

        RETURN 'INVALID';
    END;

    FUNCTION canonical_dispute_status(p_value IN VARCHAR2)
        RETURN VARCHAR2 IS
        l_value VARCHAR2(100) := UPPER(TRIM(p_value));
    BEGIN
        IF l_value IN ('NONE', 'OPEN', 'RESOLVED') THEN
            RETURN l_value;
        END IF;

        RETURN NULL;
    END;

    PROCEDURE append_reason(
        p_reason IN OUT VARCHAR2,
        p_message IN VARCHAR2
    ) IS
    BEGIN
        IF p_reason IS NULL THEN
            p_reason := p_message;
        ELSE
            p_reason := p_reason || '; ' || p_message;
        END IF;
    END;

BEGIN
    IF p_batch_id IS NULL OR LENGTH(TRIM(p_batch_id)) = 0 THEN
        RAISE_APPLICATION_ERROR(-20001, 'A non-empty batch ID is required.');
    END IF;

    SELECT COUNT(*)
    INTO l_batch_count
    FROM stg_raw_land_data
    WHERE batch_id = p_batch_id;

    IF l_batch_count > 0 THEN
        RAISE_APPLICATION_ERROR(-20002, 'This batch ID has already been staged.');
    END IF;

    SELECT COUNT(*)
    INTO l_external_count
    FROM ext_raw_land_data;

    OPEN c_external;
    LOOP
        FETCH c_external BULK COLLECT INTO l_external_rows LIMIT c_limit;
        EXIT WHEN l_external_rows.COUNT = 0;

        l_source_row_numbers.DELETE;
        FOR i IN 1 .. l_external_rows.COUNT LOOP
            l_source_row_number := l_source_row_number + 1;
            l_source_row_numbers(i) := l_source_row_number;
        END LOOP;

        BEGIN
            FORALL i IN 1 .. l_external_rows.COUNT SAVE EXCEPTIONS
                INSERT INTO stg_raw_land_data (
                    batch_id, source_row_number, parcel_id, province, district,
                    sector, land_right_type, current_status, holder_name,
                    evidence_type, occupation_years, transaction_date,
                    application_status, dispute_status,
                    officer_assigned_district
                ) VALUES (
                    p_batch_id, l_source_row_numbers(i),
                    l_external_rows(i).parcel_id, l_external_rows(i).province,
                    l_external_rows(i).district, l_external_rows(i).sector,
                    l_external_rows(i).land_right_type,
                    l_external_rows(i).current_status,
                    l_external_rows(i).holder_name,
                    l_external_rows(i).evidence_type,
                    l_external_rows(i).occupation_years,
                    l_external_rows(i).transaction_date,
                    l_external_rows(i).application_status,
                    l_external_rows(i).dispute_status,
                    l_external_rows(i).officer_assigned_district
                );
        EXCEPTION
            WHEN e_bulk_errors THEN
                FOR j IN 1 .. SQL%BULK_EXCEPTIONS.COUNT LOOP
                    l_array_index := SQL%BULK_EXCEPTIONS(j).ERROR_INDEX;
                    l_error_message := 'Staging insert failed: ' ||
                        SQLERRM(-SQL%BULK_EXCEPTIONS(j).ERROR_CODE);
                    INSERT INTO etl_reject_log (
                        batch_id, source_table_name, source_row_key,
                        rejection_reason
                    ) VALUES (
                        p_batch_id, 'EXT_RAW_LAND_DATA',
                        TO_CHAR(l_source_row_numbers(l_array_index)),
                        l_error_message
                    );
                END LOOP;
        END;
    END LOOP;
    CLOSE c_external;

    FOR r IN (
        SELECT parcel_number
        FROM land_parcels
        WHERE parcel_number IS NOT NULL
    ) LOOP
        l_seen(UPPER(TRIM(r.parcel_number))) := TRUE;
    END LOOP;

    OPEN c_stage;
    LOOP
        FETCH c_stage BULK COLLECT INTO l_stage_rows LIMIT c_limit;
        EXIT WHEN l_stage_rows.COUNT = 0;

        l_stage_ids.DELETE;
        l_stage_statuses.DELETE;
        l_stage_reasons.DELETE;
        l_reject_row_keys.DELETE;
        l_reject_reasons.DELETE;

        FOR i IN 1 .. l_stage_rows.COUNT LOOP
            l_reason := NULL;
            l_parcel_id := NULL;
            l_transaction_date := NULL;
            l_occupation_years := NULL;

            IF is_missing(l_stage_rows(i).parcel_id) THEN
                append_reason(l_reason, 'Missing parcel_id');
            ELSE
                l_parcel_id := UPPER(TRIM(l_stage_rows(i).parcel_id));
            END IF;

            IF is_missing(l_stage_rows(i).province) THEN
                append_reason(l_reason, 'Missing province');
            ELSE
                l_province := canonical_province(l_stage_rows(i).province);
            END IF;

            IF is_missing(l_stage_rows(i).district) THEN
                append_reason(l_reason, 'Missing district');
            ELSE
                l_district := INITCAP(TRIM(l_stage_rows(i).district));
            END IF;

            IF is_missing(l_stage_rows(i).sector) THEN
                append_reason(l_reason, 'Missing sector');
            ELSE
                l_sector := INITCAP(TRIM(l_stage_rows(i).sector));
            END IF;

            IF is_missing(l_stage_rows(i).land_right_type) OR
               UPPER(TRIM(l_stage_rows(i).land_right_type)) NOT IN
                   ('CUSTOMARY', 'FREEHOLD', 'LEASEHOLD') THEN
                append_reason(l_reason, 'Missing or invalid land_right_type');
            ELSE
                l_right_type := INITCAP(TRIM(l_stage_rows(i).land_right_type));
            END IF;

            l_registration_status :=
                canonical_registration_status(l_stage_rows(i).current_status);
            IF l_registration_status IS NULL THEN
                append_reason(l_reason, 'Missing or invalid current_status');
            END IF;

            l_evidence_type :=
                canonical_evidence_type(l_stage_rows(i).evidence_type);
            IF l_evidence_type IS NULL THEN
                append_reason(l_reason, 'Missing or invalid evidence_type');
            END IF;

            IF is_missing(l_stage_rows(i).occupation_years) OR
               NOT REGEXP_LIKE(TRIM(l_stage_rows(i).occupation_years),
                               '^-?[0-9]+$') THEN
                append_reason(l_reason, 'Missing or non-integer occupation_years');
            ELSE
                l_occupation_years :=
                    TO_NUMBER(TRIM(l_stage_rows(i).occupation_years));
                IF l_occupation_years < 0 OR l_occupation_years > 100 THEN
                    append_reason(l_reason,
                        'occupation_years outside the accepted range 0-100');
                END IF;
            END IF;

            IF is_missing(l_stage_rows(i).transaction_date) OR
               NOT REGEXP_LIKE(TRIM(l_stage_rows(i).transaction_date),
                               '^[0-9]{4}-[0-9]{2}-[0-9]{2}$') THEN
                append_reason(l_reason,
                    'Missing or invalid transaction_date; expected YYYY-MM-DD');
            ELSE
                SELECT VALIDATE_CONVERSION(
                           TRIM(l_stage_rows(i).transaction_date)
                           AS DATE, 'FXYYYY-MM-DD')
                INTO l_valid_date
                FROM dual;

                IF l_valid_date = 1 THEN
                    l_transaction_date :=
                        TO_DATE(TRIM(l_stage_rows(i).transaction_date),
                                'FXYYYY-MM-DD');
                    IF l_transaction_date > TRUNC(SYSDATE) THEN
                        append_reason(l_reason, 'transaction_date is in the future');
                    END IF;
                ELSE
                    append_reason(l_reason,
                        'Invalid calendar date in transaction_date');
                END IF;
            END IF;

            l_application_status :=
                canonical_application_status(l_stage_rows(i).application_status);
            IF l_application_status = 'INVALID' THEN
                append_reason(l_reason, 'Invalid application_status');
            END IF;

            l_dispute_status :=
                canonical_dispute_status(l_stage_rows(i).dispute_status);
            IF l_dispute_status IS NULL THEN
                append_reason(l_reason, 'Missing or invalid dispute_status');
            END IF;

            IF l_reason IS NULL THEN
                IF l_seen.EXISTS(l_parcel_id) THEN
                    append_reason(l_reason, 'Duplicate parcel_id; first valid row retained');
                ELSE
                    l_seen(l_parcel_id) := TRUE;
                END IF;
            END IF;

            l_stage_ids(l_stage_ids.COUNT + 1) :=
                l_stage_rows(i).staging_id;
            IF l_reason IS NULL THEN
                l_stage_statuses(l_stage_statuses.COUNT + 1) := 'READY';
                l_stage_reasons(l_stage_reasons.COUNT + 1) := NULL;
            ELSE
                l_stage_statuses(l_stage_statuses.COUNT + 1) := 'REJECTED';
                l_stage_reasons(l_stage_reasons.COUNT + 1) := l_reason;
                l_reject_row_keys(l_reject_row_keys.COUNT + 1) :=
                    TO_CHAR(l_stage_rows(i).source_row_number);
                l_reject_reasons(l_reject_reasons.COUNT + 1) := l_reason;
            END IF;
        END LOOP;

        IF l_stage_ids.COUNT > 0 THEN
            FORALL i IN 1 .. l_stage_ids.COUNT
                UPDATE stg_raw_land_data
                SET load_status = l_stage_statuses(i),
                    rejection_reason = l_stage_reasons(i)
                WHERE staging_id = l_stage_ids(i);
        END IF;

        IF l_reject_row_keys.COUNT > 0 THEN
            BEGIN
                FORALL i IN 1 .. l_reject_row_keys.COUNT SAVE EXCEPTIONS
                    INSERT INTO etl_reject_log (
                        batch_id, source_table_name, source_row_key,
                        rejection_reason
                    ) VALUES (
                        p_batch_id, 'STG_RAW_LAND_DATA',
                        l_reject_row_keys(i), l_reject_reasons(i)
                    );
            EXCEPTION
                WHEN e_bulk_errors THEN
                    RAISE_APPLICATION_ERROR(-20003,
                        'One or more validation rejections could not be logged.');
            END;
        END IF;
    END LOOP;
    CLOSE c_stage;

    MERGE INTO provinces p
    USING (
        SELECT DISTINCT canonical_province AS province_name
        FROM (
            SELECT CASE
                WHEN UPPER(TRIM(province)) IN ('KIGALI', 'KIGALI CITY')
                    THEN 'Kigali City'
                ELSE INITCAP(REGEXP_REPLACE(
                    TRIM(province), '[[:space:]]+Province$', '', 1, 0, 'i'))
            END AS canonical_province
            FROM stg_raw_land_data
            WHERE batch_id = p_batch_id
              AND load_status = 'READY'
        )
    ) src
    ON (UPPER(p.province_name) = UPPER(src.province_name))
    WHEN NOT MATCHED THEN
        INSERT (province_name, province_code)
        VALUES (
            src.province_name,
            'P' || SUBSTR(RAWTOHEX(
                STANDARD_HASH(UPPER(src.province_name), 'SHA256')), 1, 9)
        );

    MERGE INTO districts d
    USING (
        SELECT DISTINCT p.province_id,
               INITCAP(TRIM(s.district)) AS district_name
        FROM stg_raw_land_data s
        JOIN provinces p
          ON UPPER(p.province_name) =
             UPPER(CASE
                 WHEN UPPER(TRIM(s.province)) IN ('KIGALI', 'KIGALI CITY')
                     THEN 'Kigali City'
                 ELSE INITCAP(REGEXP_REPLACE(
                     TRIM(s.province), '[[:space:]]+Province$', '', 1, 0, 'i'))
             END)
        WHERE s.batch_id = p_batch_id
          AND s.load_status = 'READY'
    ) src
    ON (d.province_id = src.province_id
        AND UPPER(d.district_name) = UPPER(src.district_name))
    WHEN NOT MATCHED THEN
        INSERT (province_id, district_name, district_code)
        VALUES (
            src.province_id,
            src.district_name,
            'D' || SUBSTR(RAWTOHEX(STANDARD_HASH(
                TO_CHAR(src.province_id) || ':' || UPPER(src.district_name),
                'SHA256')), 1, 9)
        );

    MERGE INTO sectors sec
    USING (
        SELECT DISTINCT d.district_id,
               INITCAP(TRIM(s.sector)) AS sector_name
        FROM stg_raw_land_data s
        JOIN provinces p
          ON UPPER(p.province_name) =
             UPPER(CASE
                 WHEN UPPER(TRIM(s.province)) IN ('KIGALI', 'KIGALI CITY')
                     THEN 'Kigali City'
                 ELSE INITCAP(REGEXP_REPLACE(
                     TRIM(s.province), '[[:space:]]+Province$', '', 1, 0, 'i'))
             END)
        JOIN districts d
          ON d.province_id = p.province_id
         AND UPPER(d.district_name) = UPPER(INITCAP(TRIM(s.district)))
        WHERE s.batch_id = p_batch_id
          AND s.load_status = 'READY'
    ) src
    ON (sec.district_id = src.district_id
        AND UPPER(sec.sector_name) = UPPER(src.sector_name))
    WHEN NOT MATCHED THEN
        INSERT (district_id, sector_name, sector_code)
        VALUES (
            src.district_id,
            src.sector_name,
            'S' || SUBSTR(RAWTOHEX(STANDARD_HASH(
                TO_CHAR(src.district_id) || ':' || UPPER(src.sector_name),
                'SHA256')), 1, 9)
        );

    MERGE INTO land_right_types rt
    USING (
        SELECT DISTINCT INITCAP(TRIM(land_right_type)) AS right_type_name
        FROM stg_raw_land_data
        WHERE batch_id = p_batch_id
          AND load_status = 'READY'
    ) src
    ON (UPPER(rt.right_type_name) = UPPER(src.right_type_name))
    WHEN NOT MATCHED THEN
        INSERT (right_type_code, right_type_name)
        VALUES (
            'RT' || SUBSTR(RAWTOHEX(STANDARD_HASH(
                UPPER(src.right_type_name), 'SHA256')), 1, 28),
            src.right_type_name
        );

    MERGE INTO users u
    USING (
        SELECT DISTINCT INITCAP(TRIM(holder_name)) AS full_name,
               'ETL_' || SUBSTR(RAWTOHEX(STANDARD_HASH(
                   UPPER(INITCAP(TRIM(holder_name))), 'SHA256')), 1, 32)
                   AS username
        FROM stg_raw_land_data
        WHERE batch_id = p_batch_id
          AND load_status = 'READY'
          AND NOT (holder_name IS NULL OR UPPER(TRIM(holder_name)) = 'NULL')
    ) src
    ON (u.username = src.username)
    WHEN NOT MATCHED THEN
        INSERT (username, full_name)
        VALUES (src.username, src.full_name);

    OPEN c_parcels;
    LOOP
        FETCH c_parcels BULK COLLECT INTO l_parcel_rows LIMIT c_limit;
        EXIT WHEN l_parcel_rows.COUNT = 0;

        l_failure_stage_ids.DELETE;
        l_failure_row_keys.DELETE;
        l_failure_reasons.DELETE;

        BEGIN
            FORALL i IN 1 .. l_parcel_rows.COUNT SAVE EXCEPTIONS
                INSERT INTO land_parcels (
                    sector_id, parcel_number, area_sq_m, land_use, parcel_status
                ) VALUES (
                    l_parcel_rows(i).sector_id,
                    l_parcel_rows(i).parcel_number,
                    NULL,
                    NULL,
                    'ACTIVE'
                );
        EXCEPTION
            WHEN e_bulk_errors THEN
                FOR j IN 1 .. SQL%BULK_EXCEPTIONS.COUNT LOOP
                    l_array_index := SQL%BULK_EXCEPTIONS(j).ERROR_INDEX;
                    l_failure_stage_ids(l_failure_stage_ids.COUNT + 1) :=
                        l_parcel_rows(l_array_index).staging_id;
                    l_failure_row_keys(l_failure_row_keys.COUNT + 1) :=
                        TO_CHAR(l_parcel_rows(l_array_index).source_row_number);
                    l_failure_reasons(l_failure_reasons.COUNT + 1) :=
                        'Production parcel insert failed: ' ||
                        SQLERRM(-SQL%BULK_EXCEPTIONS(j).ERROR_CODE);
                END LOOP;
        END;

        IF l_failure_stage_ids.COUNT > 0 THEN
            FORALL i IN 1 .. l_failure_stage_ids.COUNT
                UPDATE stg_raw_land_data
                SET load_status = 'REJECTED',
                    rejection_reason = l_failure_reasons(i)
                WHERE staging_id = l_failure_stage_ids(i);

            FORALL i IN 1 .. l_failure_stage_ids.COUNT SAVE EXCEPTIONS
                INSERT INTO etl_reject_log (
                    batch_id, source_table_name, source_row_key, rejection_reason
                ) VALUES (
                    p_batch_id, 'LAND_PARCELS',
                    l_failure_row_keys(i), l_failure_reasons(i)
                );
        END IF;
    END LOOP;
    CLOSE c_parcels;

    INSERT INTO land_claim_details (
        parcel_id, batch_id, source_row_number, land_right_type_id,
        holder_user_id, evidence_type, occupation_years,
        source_transaction_date, registration_status, application_status,
        dispute_status, officer_assigned_district_id
    )
    SELECT p.parcel_id,
           s.batch_id,
           s.source_row_number,
           rt.right_type_id,
           u.user_id,
           CASE UPPER(TRIM(s.evidence_type))
               WHEN 'INHERIT' THEN 'INHERITANCE'
               WHEN 'FAMILY GIFT' THEN 'FAMILY_GIFT'
               WHEN 'GIFT' THEN 'FAMILY_GIFT'
               WHEN 'OCCUPATION' THEN 'LONG_TERM_OCCUPATION'
               ELSE UPPER(TRIM(s.evidence_type))
           END,
           TO_NUMBER(TRIM(s.occupation_years)),
           TO_DATE(TRIM(s.transaction_date), 'FXYYYY-MM-DD'),
           CASE UPPER(TRIM(s.current_status))
               WHEN 'UNREGISTERED?' THEN 'UNREGISTERED'
               WHEN 'UNREGISTERD' THEN 'UNREGISTERED'
               WHEN 'REGISTRD' THEN 'REGISTERED'
               WHEN 'PENDING_REG' THEN 'PENDING_REGISTRATION'
               ELSE UPPER(TRIM(s.current_status))
           END,
           CASE
               WHEN s.application_status IS NULL
                 OR UPPER(TRIM(s.application_status)) = 'NULL' THEN NULL
               ELSE UPPER(TRIM(s.application_status))
           END,
           UPPER(TRIM(s.dispute_status)),
           officer_district.district_id
    FROM stg_raw_land_data s
    JOIN land_parcels p
      ON p.parcel_number = UPPER(TRIM(s.parcel_id))
    JOIN land_right_types rt
      ON UPPER(rt.right_type_name) = UPPER(INITCAP(TRIM(s.land_right_type)))
    LEFT JOIN users u
      ON u.username = 'ETL_' || SUBSTR(RAWTOHEX(STANDARD_HASH(
          UPPER(INITCAP(TRIM(s.holder_name))), 'SHA256')), 1, 32)
    LEFT JOIN districts officer_district
      ON UPPER(officer_district.district_name) =
         UPPER(INITCAP(TRIM(s.officer_assigned_district)))
    WHERE s.batch_id = p_batch_id
      AND s.load_status = 'READY';

    INSERT INTO land_rights (
        parcel_id, holder_user_id, right_type_id, valid_from, right_status
    )
    SELECT d.parcel_id,
           d.holder_user_id,
           d.land_right_type_id,
           d.source_transaction_date,
           'ACTIVE'
    FROM land_claim_details d
    WHERE d.batch_id = p_batch_id
      AND d.holder_user_id IS NOT NULL;

    UPDATE stg_raw_land_data
    SET load_status = 'LOADED'
    WHERE batch_id = p_batch_id
      AND load_status = 'READY';

    SELECT COUNT(*)
    INTO l_batch_count
    FROM stg_raw_land_data
    WHERE batch_id = p_batch_id;

    IF l_batch_count <> l_external_count THEN
        RAISE_APPLICATION_ERROR(-20004,
            'Row reconciliation failed: external rows=' || l_external_count ||
            ', staged rows=' || l_batch_count || '.');
    END IF;

    SELECT COUNT(*)
    INTO l_batch_count
    FROM stg_raw_land_data
    WHERE batch_id = p_batch_id
      AND load_status NOT IN ('LOADED', 'REJECTED');

    IF l_batch_count > 0 THEN
        RAISE_APPLICATION_ERROR(-20005,
            'One or more staged rows have no final load status.');
    END IF;

    SELECT COUNT(*)
    INTO l_loaded_count
    FROM stg_raw_land_data
    WHERE batch_id = p_batch_id
      AND load_status = 'LOADED';

    SELECT COUNT(*)
    INTO l_rejected_count
    FROM stg_raw_land_data
    WHERE batch_id = p_batch_id
      AND load_status = 'REJECTED';

    IF l_loaded_count + l_rejected_count <> l_external_count THEN
        RAISE_APPLICATION_ERROR(-20006,
            'Loaded and rejected rows do not reconcile to the external row count.');
    END IF;

    SELECT COUNT(*)
    INTO l_detail_count
    FROM land_claim_details
    WHERE batch_id = p_batch_id;

    IF l_detail_count <> l_loaded_count THEN
        RAISE_APPLICATION_ERROR(-20007,
            'Loaded parcel and detail row counts do not match.');
    END IF;

    DBMS_OUTPUT.PUT_LINE('Batch: ' || p_batch_id);
    DBMS_OUTPUT.PUT_LINE('External rows: ' || l_external_count);
    DBMS_OUTPUT.PUT_LINE('Loaded unique parcels: ' || l_loaded_count);
    DBMS_OUTPUT.PUT_LINE('Rejected rows: ' || l_rejected_count);

    COMMIT;
EXCEPTION
    WHEN OTHERS THEN
        IF c_external%ISOPEN THEN
            CLOSE c_external;
        END IF;
        IF c_stage%ISOPEN THEN
            CLOSE c_stage;
        END IF;
        IF c_parcels%ISOPEN THEN
            CLOSE c_parcels;
        END IF;
        RAISE;
END load_raw_land_data;
/

DECLARE
    l_batch_rows PLS_INTEGER;
    l_unfinished_rows PLS_INTEGER;
BEGIN
    SELECT COUNT(*)
    INTO l_batch_rows
    FROM stg_raw_land_data
    WHERE batch_id = 'RAW_LAND_20261208';

    IF l_batch_rows = 0 THEN
        load_raw_land_data('RAW_LAND_20261208');
    ELSE
        SELECT COUNT(*)
        INTO l_unfinished_rows
        FROM stg_raw_land_data
        WHERE batch_id = 'RAW_LAND_20261208'
          AND load_status NOT IN ('LOADED', 'REJECTED');

        IF l_unfinished_rows > 0 THEN
            RAISE_APPLICATION_ERROR(-20011,
                'This batch is incomplete; inspect staging and rejection logs before retrying.');
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            'Batch RAW_LAND_20261208 is already complete; skipping reload.');
    END IF;
END;
/

SELECT COUNT(*) AS external_row_count FROM ext_raw_land_data;
SELECT load_status, COUNT(*) AS row_count
FROM stg_raw_land_data
WHERE batch_id = 'RAW_LAND_20261208'
GROUP BY load_status
ORDER BY load_status;
SELECT COUNT(*) AS loaded_parcel_count
FROM land_claim_details
WHERE batch_id = 'RAW_LAND_20261208';
SELECT COUNT(*) AS rejection_count
FROM etl_reject_log
WHERE batch_id = 'RAW_LAND_20261208';
