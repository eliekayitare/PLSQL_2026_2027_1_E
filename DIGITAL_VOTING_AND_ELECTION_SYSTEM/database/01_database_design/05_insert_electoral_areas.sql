
-- ============================================================
-- PROJECT: DIGITAL VOTING AND ELECTION SYSTEM
-- FILE: 05_insert_electoral_areas.sql
-- PURPOSE: Create national and district electoral areas
-- AUTHOR: Umuhoza Chanisse
-- STUDENT ID: 27769
-- ============================================================

SET SERVEROUTPUT ON;

DECLARE
    v_count NUMBER;
BEGIN
    -- 1. Create the national electoral area
    SELECT COUNT(*)
    INTO v_count
    FROM ELECTORAL_AREAS
    WHERE AREA_TYPE = 'NATIONAL'
      AND AREA_NAME = 'Rwanda';

    IF v_count = 0 THEN
        INSERT INTO ELECTORAL_AREAS (
            AREA_NAME,
            AREA_TYPE,
            DISTRICT_ID
        )
        VALUES (
            'Rwanda',
            'NATIONAL',
            NULL
        );
    END IF;

    -- 2. Create one district electoral area per district
    INSERT INTO ELECTORAL_AREAS (
        AREA_NAME,
        AREA_TYPE,
        DISTRICT_ID
    )
    SELECT
        d.DISTRICT_NAME,
        'DISTRICT',
        d.DISTRICT_ID
    FROM DISTRICTS d
    WHERE NOT EXISTS (
        SELECT 1
        FROM ELECTORAL_AREAS ea
        WHERE ea.AREA_TYPE = 'DISTRICT'
          AND ea.DISTRICT_ID = d.DISTRICT_ID
    );

    COMMIT;

    DBMS_OUTPUT.PUT_LINE(
        'Electoral areas created successfully.'
    );
    DBMS_OUTPUT.PUT_LINE(
        'Expected: 1 national area and 30 district areas.'
    );

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        DBMS_OUTPUT.PUT_LINE('ERROR: ' || SQLERRM);
        RAISE;
END;
/

-- Verify electoral areas
SELECT
    AREA_ID,
    AREA_NAME,
    AREA_TYPE,
    DISTRICT_ID
FROM ELECTORAL_AREAS
ORDER BY
    CASE AREA_TYPE
        WHEN 'NATIONAL' THEN 1
        ELSE 2
    END,
    AREA_NAME;

-- Verify totals
SELECT
    COUNT(*) AS TOTAL_AREAS,
    SUM(CASE WHEN AREA_TYPE = 'NATIONAL' THEN 1 ELSE 0 END)
        AS NATIONAL_AREAS,
    SUM(CASE WHEN AREA_TYPE = 'DISTRICT' THEN 1 ELSE 0 END)
        AS DISTRICT_AREAS
FROM ELECTORAL_AREAS;
