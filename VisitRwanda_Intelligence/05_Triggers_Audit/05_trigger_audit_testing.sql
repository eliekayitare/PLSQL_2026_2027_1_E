
-- ============================================================
-- VISITRWANDA INTELLIGENCE
-- PHASE 05: TRIGGERS AND AUDIT HISTORY
-- FILE: 05_trigger_audit_testing.sql
--
-- PURPOSE:
-- Test authorization, audit history and four business triggers.
--
-- IMPORTANT:
-- All authenticated test changes are rolled back.
-- Historical data is preserved.
-- ============================================================

SET SERVEROUTPUT ON;
SET LINESIZE 180;
SET PAGESIZE 100;


-- ============================================================
-- TEST 1: UNAUTHENTICATED ACCESS MUST BE REJECTED
-- ============================================================

DECLARE
    L_RECORD_ID NUMBER;
BEGIN
    SELECT MIN(PARK_VISIT_ID)
    INTO L_RECORD_ID
    FROM PARK_VISITS;

    UPDATE PARK_VISITS
    SET TOTAL_VISITORS = TOTAL_VISITORS
    WHERE PARK_VISIT_ID = L_RECORD_ID;

    RAISE_APPLICATION_ERROR(
        -20099,
        'TEST FAILED: Unauthenticated update was allowed.'
    );

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20042 THEN
            DBMS_OUTPUT.PUT_LINE(
                'TEST 1 PASSED: Unauthenticated update rejected.'
            );
        ELSE
            RAISE;
        END IF;
END;
/


-- ============================================================
-- TEST 2: AUTHORIZATION TRIGGER STATUS
-- ============================================================

SELECT
    TRIGGER_NAME,
    TABLE_NAME,
    STATUS
FROM USER_TRIGGERS
WHERE TRIGGER_NAME IN (
    'TRG_PARK_VISITS_AUTH',
    'TRG_VISITOR_STATS_AUTH',
    'TRG_CAPACITY_AUTH',
    'TRG_GORILLA_STATS_AUTH',
    'TRG_INVESTMENT_AUTH'
)
ORDER BY TABLE_NAME;


-- ============================================================
-- AUTHENTICATE DATA OFFICER FOR REMAINING TESTS
-- ============================================================

ACCEPT v_password CHAR PROMPT 'Enter Data Officer password: ' HIDE

BEGIN
    APP_AUTH_PKG.PR_LOGIN(
        P_USERNAME => 'Isaro',
        P_PASSWORD => '&v_password'
    );
END;
/


-- ============================================================
-- TEST 3: AUDIT HISTORY RECORDING
-- Uses an existing PARK_VISITS record.
-- The update uses the existing value.
-- ============================================================

DECLARE
    L_RECORD_ID NUMBER;
    L_AUDIT_COUNT NUMBER;
BEGIN
    SELECT MIN(PARK_VISIT_ID)
    INTO L_RECORD_ID
    FROM PARK_VISITS;

    UPDATE PARK_VISITS
    SET TOTAL_VISITORS = TOTAL_VISITORS
    WHERE PARK_VISIT_ID = L_RECORD_ID;

    SELECT COUNT(*)
    INTO L_AUDIT_COUNT
    FROM VR_AUDIT_HISTORY
    WHERE TABLE_NAME = 'PARK_VISITS'
      AND RECORD_ID = TO_CHAR(L_RECORD_ID)
      AND ACTION_TYPE = 'UPDATE'
      AND USERNAME = 'Isaro';

    IF L_AUDIT_COUNT > 0 THEN
        DBMS_OUTPUT.PUT_LINE(
            'TEST 3 PASSED: Audit history recorded the update.'
        );
    ELSE
        RAISE_APPLICATION_ERROR(
            -20101,
            'TEST FAILED: Audit record was not created.'
        );
    END IF;
END;
/


-- Display the most recent audit entries created in this session.

SELECT
    TABLE_NAME,
    RECORD_ID,
    ACTION_TYPE,
    USERNAME,
    ACTION_DATE,
    DBMS_LOB.SUBSTR(OLD_VALUES, 300, 1) AS OLD_VALUES,
    DBMS_LOB.SUBSTR(NEW_VALUES, 300, 1) AS NEW_VALUES
FROM VR_AUDIT_HISTORY
WHERE USERNAME = 'Isaro'
ORDER BY AUDIT_ID DESC
FETCH FIRST 10 ROWS ONLY;


-- ============================================================
-- TEST 4: AUTOMATIC PARK VISITOR TOTAL CALCULATION
-- Expected total: 100 + 200 + 300 = 600.
-- ============================================================

DECLARE
    L_TEST_ID NUMBER;
    L_TOTAL NUMBER;
BEGIN
    INSERT INTO PARK_VISITS (
        VISIT_YEAR,
        VOLCANOES_VISITORS,
        AKAGERA_VISITORS,
        NYUNGWE_VISITORS
    )
    VALUES (
        2099,
        100,
        200,
        300
    )
    RETURNING PARK_VISIT_ID INTO L_TEST_ID;

    SELECT TOTAL_VISITORS
    INTO L_TOTAL
    FROM PARK_VISITS
    WHERE PARK_VISIT_ID = L_TEST_ID;

    IF L_TOTAL = 600 THEN
        DBMS_OUTPUT.PUT_LINE(
            'TEST 4 PASSED: Park visitor total calculated as 600.'
        );
    ELSE
        RAISE_APPLICATION_ERROR(
            -20102,
            'TEST FAILED: Incorrect park visitor total.'
        );
    END IF;
END;
/


-- ============================================================
-- TEST 5: AUTOMATIC VISITOR STATISTICS CALCULATIONS
-- Uses existing YEAR_ID 2008.
-- ============================================================

DECLARE
    L_TOTAL NUMBER;
    L_RWANDAN_PERCENT NUMBER;
    L_RESIDENTS_PERCENT NUMBER;
    L_VISITS_PERCENT NUMBER;
BEGIN
    -- Test complete data.
    UPDATE VISITOR_STATISTICS
    SET
        RWANDAN_RESIDENTS_NUMBER = 200,
        FOREIGN_RESIDENTS_NUMBER = 300,
        FOREIGN_VISITS_NUMBER = 500
    WHERE YEAR_ID = 2008;

    SELECT
        TOTAL_VISITORS,
        RWANDAN_RESIDENTS_PERCENT,
        FOREIGN_RESIDENTS_PERCENT,
        FOREIGN_VISITS_PERCENT
    INTO
        L_TOTAL,
        L_RWANDAN_PERCENT,
        L_RESIDENTS_PERCENT,
        L_VISITS_PERCENT
    FROM VISITOR_STATISTICS
    WHERE YEAR_ID = 2008;

    IF L_TOTAL = 1000
       AND L_RWANDAN_PERCENT = 20
       AND L_RESIDENTS_PERCENT = 30
       AND L_VISITS_PERCENT = 50
    THEN
        DBMS_OUTPUT.PUT_LINE(
            'TEST 5A PASSED: Visitor totals and percentages calculated correctly.'
        );
    ELSE
        RAISE_APPLICATION_ERROR(
            -20103,
            'TEST FAILED: Incorrect visitor statistics calculations.'
        );
    END IF;

    -- Test missing data.
    UPDATE VISITOR_STATISTICS
    SET
        RWANDAN_RESIDENTS_NUMBER = 200,
        FOREIGN_RESIDENTS_NUMBER = NULL,
        FOREIGN_VISITS_NUMBER = 500
    WHERE YEAR_ID = 2008;

    SELECT
        TOTAL_VISITORS,
        RWANDAN_RESIDENTS_PERCENT,
        FOREIGN_RESIDENTS_PERCENT,
        FOREIGN_VISITS_PERCENT
    INTO
        L_TOTAL,
        L_RWANDAN_PERCENT,
        L_RESIDENTS_PERCENT,
        L_VISITS_PERCENT
    FROM VISITOR_STATISTICS
    WHERE YEAR_ID = 2008;

    IF L_TOTAL IS NULL
       AND L_RWANDAN_PERCENT IS NULL
       AND L_RESIDENTS_PERCENT IS NULL
       AND L_VISITS_PERCENT IS NULL
    THEN
        DBMS_OUTPUT.PUT_LINE(
            'TEST 5B PASSED: Missing visitor data remains NULL.'
        );
    ELSE
        RAISE_APPLICATION_ERROR(
            -20104,
            'TEST FAILED: Missing visitor data was not preserved.'
        );
    END IF;
END;
/


-- ============================================================
-- TEST 6: GORILLA STATISTICS VALIDATION
-- Negative rejected; zero, positive and NULL accepted.
-- ============================================================

DECLARE
    L_TEST_ID NUMBER;
    L_VALUE NUMBER;
BEGIN
    SELECT MIN(GORILLA_STATISTICS_ID)
    INTO L_TEST_ID
    FROM GORILLA_STATISTICS;

    -- Negative value must be rejected.
    BEGIN
        UPDATE GORILLA_STATISTICS
        SET VALUE = -1
        WHERE GORILLA_STATISTICS_ID = L_TEST_ID;

        RAISE_APPLICATION_ERROR(
            -20105,
            'TEST FAILED: Negative gorilla value was accepted.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = -20071 THEN
                DBMS_OUTPUT.PUT_LINE(
                    'TEST 6A PASSED: Negative gorilla value rejected.'
                );
            ELSE
                RAISE;
            END IF;
    END;

    -- Zero must be accepted.
    UPDATE GORILLA_STATISTICS
    SET VALUE = 0
    WHERE GORILLA_STATISTICS_ID = L_TEST_ID;

    SELECT VALUE
    INTO L_VALUE
    FROM GORILLA_STATISTICS
    WHERE GORILLA_STATISTICS_ID = L_TEST_ID;

    IF L_VALUE = 0 THEN
        DBMS_OUTPUT.PUT_LINE(
            'TEST 6B PASSED: Zero gorilla value accepted.'
        );
    ELSE
        RAISE_APPLICATION_ERROR(
            -20106,
            'TEST FAILED: Zero gorilla value was not accepted.'
        );
    END IF;

    -- Positive value must be accepted.
    UPDATE GORILLA_STATISTICS
    SET VALUE = 100
    WHERE GORILLA_STATISTICS_ID = L_TEST_ID;

    SELECT VALUE
    INTO L_VALUE
    FROM GORILLA_STATISTICS
    WHERE GORILLA_STATISTICS_ID = L_TEST_ID;

    IF L_VALUE = 100 THEN
        DBMS_OUTPUT.PUT_LINE(
            'TEST 6C PASSED: Positive gorilla value accepted.'
        );
    ELSE
        RAISE_APPLICATION_ERROR(
            -20107,
            'TEST FAILED: Positive gorilla value was not accepted.'
        );
    END IF;

    -- NULL must be accepted.
    UPDATE GORILLA_STATISTICS
    SET VALUE = NULL
    WHERE GORILLA_STATISTICS_ID = L_TEST_ID;

    SELECT VALUE
    INTO L_VALUE
    FROM GORILLA_STATISTICS
    WHERE GORILLA_STATISTICS_ID = L_TEST_ID;

    IF L_VALUE IS NULL THEN
        DBMS_OUTPUT.PUT_LINE(
            'TEST 6D PASSED: NULL gorilla value accepted.'
        );
    ELSE
        RAISE_APPLICATION_ERROR(
            -20108,
            'TEST FAILED: NULL gorilla value was not accepted.'
        );
    END IF;
END;
/


-- ============================================================
-- TEST 7: ACCOMMODATION CAPACITY VALIDATION
-- Negative rejected; zero, positive and NULL accepted.
-- ============================================================

DECLARE
    L_TEST_ID NUMBER;
    L_VALUE NUMBER;
BEGIN
    SELECT MIN(CAPACITY_ID)
    INTO L_TEST_ID
    FROM ACCOMMODATION_CAPACITY;

    -- Negative value must be rejected.
    BEGIN
        UPDATE ACCOMMODATION_CAPACITY
        SET VALUE = -1
        WHERE CAPACITY_ID = L_TEST_ID;

        RAISE_APPLICATION_ERROR(
            -20109,
            'TEST FAILED: Negative capacity value was accepted.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = -20072 THEN
                DBMS_OUTPUT.PUT_LINE(
                    'TEST 7A PASSED: Negative capacity value rejected.'
                );
            ELSE
                RAISE;
            END IF;
    END;

    -- Zero must be accepted.
    UPDATE ACCOMMODATION_CAPACITY
    SET VALUE = 0
    WHERE CAPACITY_ID = L_TEST_ID;

    SELECT VALUE
    INTO L_VALUE
    FROM ACCOMMODATION_CAPACITY
    WHERE CAPACITY_ID = L_TEST_ID;

    IF L_VALUE = 0 THEN
        DBMS_OUTPUT.PUT_LINE(
            'TEST 7B PASSED: Zero capacity value accepted.'
        );
    ELSE
        RAISE_APPLICATION_ERROR(
            -20110,
            'TEST FAILED: Zero capacity value was not accepted.'
        );
    END IF;

    -- Positive value must be accepted.
    UPDATE ACCOMMODATION_CAPACITY
    SET VALUE = 100
    WHERE CAPACITY_ID = L_TEST_ID;

    SELECT VALUE
    INTO L_VALUE
    FROM ACCOMMODATION_CAPACITY
    WHERE CAPACITY_ID = L_TEST_ID;

    IF L_VALUE = 100 THEN
        DBMS_OUTPUT.PUT_LINE(
            'TEST 7C PASSED: Positive capacity value accepted.'
        );
    ELSE
        RAISE_APPLICATION_ERROR(
            -20111,
            'TEST FAILED: Positive capacity value was not accepted.'
        );
    END IF;

    -- NULL must be accepted.
    UPDATE ACCOMMODATION_CAPACITY
    SET VALUE = NULL
    WHERE CAPACITY_ID = L_TEST_ID;

    SELECT VALUE
    INTO L_VALUE
    FROM ACCOMMODATION_CAPACITY
    WHERE CAPACITY_ID = L_TEST_ID;

    IF L_VALUE IS NULL THEN
        DBMS_OUTPUT.PUT_LINE(
            'TEST 7D PASSED: NULL capacity value accepted.'
        );
    ELSE
        RAISE_APPLICATION_ERROR(
            -20112,
            'TEST FAILED: NULL capacity value was not accepted.'
        );
    END IF;
END;
/


-- ============================================================
-- TEST 8: FINAL TRIGGER STATUS
-- ============================================================

SELECT
    TRIGGER_NAME,
    TABLE_NAME,
    STATUS
FROM USER_TRIGGERS
ORDER BY TABLE_NAME, TRIGGER_NAME;


-- Check for trigger compilation errors.

SELECT
    NAME,
    LINE,
    POSITION,
    TEXT
FROM USER_ERRORS
WHERE TYPE = 'TRIGGER'
ORDER BY NAME, SEQUENCE;


-- ============================================================
-- CLEANUP: ROLL BACK ALL TEMPORARY TEST CHANGES
-- ============================================================

ROLLBACK;


-- Log out of the application session.

BEGIN
    APP_AUTH_PKG.PR_LOGOUT;

    DBMS_OUTPUT.PUT_LINE(
        'All temporary test changes rolled back.'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Test session logged out.'
    );
END;
/
