
-- ============================================================
-- Project: Global Commodity Price Prediction and Early Warning System
-- File: 48_register_historical_data_loads.sql
-- Author: MANZI KEVIN
-- Purpose: Register the 2023-2025 WFP historical data loads
-- ============================================================

SET SERVEROUTPUT ON;

DECLARE
    v_user_id       CONSTANT NUMBER := 21;
    v_source_id     DATA_SOURCES.DATA_SOURCE_ID%TYPE;
    v_existing      PLS_INTEGER;
    v_created       PLS_INTEGER := 0;
BEGIN
    -- 1. Verify the administrator and required permission.
    SECURITY_PKG.assert_active_user(v_user_id);
    SECURITY_PKG.require_permission(
        v_user_id,
        'LOAD_PRICE_DATA'
    );

    -- 2. Find the active WFP data source.
    SELECT data_source_id
    INTO v_source_id
    FROM data_sources
    WHERE source_name = 'WFP Global Food Prices'
      AND is_active = 'Y';

    -- 3. Register one load run for each historical CSV file.
    FOR rec IN (
        SELECT 'wfp_food_prices_2023.csv' AS source_file,
               2023 AS source_year
        FROM dual

        UNION ALL

        SELECT 'wfp_food_prices_2024.csv',
               2024
        FROM dual

        UNION ALL

        SELECT 'wfp_food_prices_2025.csv',
               2025
        FROM dual
    )
    LOOP
        -- Prevent accidental duplicate registration.
        SELECT COUNT(*)
        INTO v_existing
        FROM data_load_runs
        WHERE data_source_id = v_source_id
          AND source_file = rec.source_file
          AND source_year = rec.source_year;

        IF v_existing > 0 THEN
            RAISE_APPLICATION_ERROR(
                -20031,
                'A load run already exists for ' || rec.source_file
            );
        END IF;

        INSERT INTO data_load_runs (
            data_source_id,
            source_file,
            started_at,
            status,
            total_rows,
            accepted_rows,
            rejected_rows,
            started_by,
            source_year
        )
        VALUES (
            v_source_id,
            rec.source_file,
            SYSTIMESTAMP,
            'STARTED',
            0,
            0,
            0,
            v_user_id,
            rec.source_year
        );

        v_created := v_created + 1;

        DBMS_OUTPUT.PUT_LINE(
            'Registered: ' || rec.source_file
        );
    END LOOP;

    COMMIT;

    DBMS_OUTPUT.PUT_LINE(
        'SUCCESS: ' || v_created ||
        ' historical data-load runs registered.'
    );

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        ROLLBACK;
        RAISE_APPLICATION_ERROR(
            -20032,
            'The active WFP data source was not found.'
        );

    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END;
/

-- 4. Verify all three registered load runs.
SELECT
    load_run_id,
    source_file,
    source_year,
    status,
    started_by,
    total_rows,
    accepted_rows,
    rejected_rows
FROM data_load_runs
WHERE data_source_id = 1
ORDER BY source_year;
