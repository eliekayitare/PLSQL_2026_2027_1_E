/* ============================================================
   RULE 2: VALID DATA SOURCE AND OBSERVATION PERIOD
   ============================================================ */

CREATE OR REPLACE PROCEDURE PR_VALIDATE_SOURCE_PERIOD (
    P_SOURCE_NAME IN VARCHAR2,
    P_YEAR_ID     IN NUMBER
)
AS
    L_YEAR_COUNT NUMBER;
BEGIN
    -- Check that a source was provided
    IF P_SOURCE_NAME IS NULL OR TRIM(P_SOURCE_NAME) IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20011,
            'Data source is required.'
        );
    END IF;

    -- Only accept the approved project data source
    IF UPPER(TRIM(P_SOURCE_NAME)) <> 'NISR' THEN
        RAISE_APPLICATION_ERROR(
            -20012,
            'Invalid data source. Only NISR is approved.'
        );
    END IF;

    -- Check that an observation year was provided
    IF P_YEAR_ID IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20013,
            'Observation year is required.'
        );
    END IF;

    -- Confirm that the year exists
    SELECT COUNT(*)
    INTO L_YEAR_COUNT
    FROM YEAR_DIMENSION
    WHERE YEAR_ID = P_YEAR_ID;

    IF L_YEAR_COUNT = 0 THEN
        RAISE_APPLICATION_ERROR(
            -20014,
            'Invalid observation year. Year does not exist in YEAR_DIMENSION.'
        );
    END IF;
END;
/

-- Confirm procedure compilation
SELECT OBJECT_NAME, OBJECT_TYPE, STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'PR_VALIDATE_SOURCE_PERIOD';


/* ============================================================
   RULE 2 TESTS
   ============================================================ */

SET SERVEROUTPUT ON;

-- TEST 1: Valid source and year
BEGIN
    PR_VALIDATE_SOURCE_PERIOD('NISR', 2024);
    DBMS_OUTPUT.PUT_LINE('TEST 1 PASSED: Valid source and year accepted.');
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('TEST 1 FAILED: ' || SQLERRM);
END;
/

-- TEST 2: Missing source
BEGIN
    PR_VALIDATE_SOURCE_PERIOD(NULL, 2024);
    DBMS_OUTPUT.PUT_LINE('TEST 2 FAILED: Missing source was accepted.');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20011 THEN
            DBMS_OUTPUT.PUT_LINE('TEST 2 PASSED: Missing source rejected.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('TEST 2 FAILED: ' || SQLERRM);
        END IF;
END;
/

-- TEST 3: Unapproved source
BEGIN
    PR_VALIDATE_SOURCE_PERIOD('UNKNOWN SOURCE', 2024);
    DBMS_OUTPUT.PUT_LINE('TEST 3 FAILED: Unapproved source was accepted.');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20012 THEN
            DBMS_OUTPUT.PUT_LINE('TEST 3 PASSED: Unapproved source rejected.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('TEST 3 FAILED: ' || SQLERRM);
        END IF;
END;
/

-- TEST 4: Missing year
BEGIN
    PR_VALIDATE_SOURCE_PERIOD('NISR', NULL);
    DBMS_OUTPUT.PUT_LINE('TEST 4 FAILED: Missing year was accepted.');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20013 THEN
            DBMS_OUTPUT.PUT_LINE('TEST 4 PASSED: Missing year rejected.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('TEST 4 FAILED: ' || SQLERRM);
        END IF;
END;
/

-- TEST 5: Invalid year
BEGIN
    PR_VALIDATE_SOURCE_PERIOD('NISR', 1900);
    DBMS_OUTPUT.PUT_LINE('TEST 5 FAILED: Invalid year was accepted.');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20014 THEN
            DBMS_OUTPUT.PUT_LINE('TEST 5 PASSED: Invalid year rejected.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('TEST 5 FAILED: ' || SQLERRM);
        END IF;
END;
/

/*
RULE 2 FINAL RESULT:
Procedure compiled successfully.
All five validation tests passed.

LIMITATION:
The procedure validates the source and year when called.
It is not yet integrated into every data-import operation.
*/