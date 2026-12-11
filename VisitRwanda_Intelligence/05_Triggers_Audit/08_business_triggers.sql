
-- ============================================================
-- VISITRWANDA INTELLIGENCE
-- PHASE 05: TRIGGERS AND AUDIT HISTORY
-- FILE: 08_business_triggers.sql
--
-- BUSINESS TRIGGER 1:
-- Automatically calculate total park visitors.
-- ============================================================


-- ============================================================
-- 1. CREATE TRIGGER
-- ============================================================

CREATE OR REPLACE TRIGGER TRG_PARK_VISITS_CALCULATE_TOTAL
BEFORE INSERT OR UPDATE OF
    VOLCANOES_VISITORS,
    AKAGERA_VISITORS,
    NYUNGWE_VISITORS
ON PARK_VISITS
FOR EACH ROW
BEGIN
    :NEW.TOTAL_VISITORS :=
          :NEW.VOLCANOES_VISITORS
        + :NEW.AKAGERA_VISITORS
        + :NEW.NYUNGWE_VISITORS;
END;
/


-- ============================================================
-- 2. VERIFY TRIGGER
-- ============================================================

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'TRG_PARK_VISITS_CALCULATE_TOTAL';

SELECT
    NAME,
    LINE,
    POSITION,
    TEXT
FROM USER_ERRORS
WHERE NAME = 'TRG_PARK_VISITS_CALCULATE_TOTAL'
ORDER BY SEQUENCE;


-- ============================================================
-- 3. TEST TRIGGER
-- Insert a temporary record and verify the calculated total.
-- ============================================================

SET SERVEROUTPUT ON;

-- Request the password without displaying it.
ACCEPT v_password CHAR PROMPT 'Enter Data Officer password: ' HIDE

-- Authenticate the Data Officer.
BEGIN
    APP_AUTH_PKG.PR_LOGIN(
        P_USERNAME => 'Isaro',
        P_PASSWORD => '&v_password'
    );
END;
/


-- Insert a temporary test record.
-- PARK_VISIT_ID is generated automatically by Oracle.

DECLARE
    L_TEST_ID NUMBER;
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

    DBMS_OUTPUT.PUT_LINE(
        'Test record inserted. ID: ' || L_TEST_ID
    );
END;
/


-- Verify the automatically calculated total.

SELECT
    PARK_VISIT_ID,
    VISIT_YEAR,
    VOLCANOES_VISITORS,
    AKAGERA_VISITORS,
    NYUNGWE_VISITORS,
    TOTAL_VISITORS
FROM PARK_VISITS
WHERE VISIT_YEAR = 2099;


-- ============================================================
-- 4. CLEAN UP TEST
-- ============================================================

-- Remove temporary test data and its audit record.
ROLLBACK;

-- End the application session.
BEGIN
    APP_AUTH_PKG.PR_LOGOUT;

    DBMS_OUTPUT.PUT_LINE(
        'Test session logged out.'
    );
END;
/

-- ============================================================
-- BUSINESS TRIGGER 2:
-- AUTOMATIC VISITOR STATISTICS CALCULATIONS
-- ============================================================

CREATE OR REPLACE TRIGGER TRG_VISITOR_STATS_CALCULATE
BEFORE INSERT OR UPDATE OF
    RWANDAN_RESIDENTS_NUMBER,
    FOREIGN_RESIDENTS_NUMBER,
    FOREIGN_VISITS_NUMBER
ON VISITOR_STATISTICS
FOR EACH ROW
BEGIN
    -- Calculate total only when all three counts are present.
    IF :NEW.RWANDAN_RESIDENTS_NUMBER IS NOT NULL
       AND :NEW.FOREIGN_RESIDENTS_NUMBER IS NOT NULL
       AND :NEW.FOREIGN_VISITS_NUMBER IS NOT NULL
    THEN
        :NEW.TOTAL_VISITORS :=
              :NEW.RWANDAN_RESIDENTS_NUMBER
            + :NEW.FOREIGN_RESIDENTS_NUMBER
            + :NEW.FOREIGN_VISITS_NUMBER;
    ELSE
        :NEW.TOTAL_VISITORS := NULL;
    END IF;

    -- Calculate Rwandan residents percentage.
    IF :NEW.RWANDAN_RESIDENTS_NUMBER IS NOT NULL
       AND :NEW.TOTAL_VISITORS IS NOT NULL
       AND :NEW.TOTAL_VISITORS > 0
    THEN
        :NEW.RWANDAN_RESIDENTS_PERCENT :=
            ROUND(
                :NEW.RWANDAN_RESIDENTS_NUMBER
                / :NEW.TOTAL_VISITORS * 100
            );
    ELSE
        :NEW.RWANDAN_RESIDENTS_PERCENT := NULL;
    END IF;

    -- Calculate foreign residents percentage.
    IF :NEW.FOREIGN_RESIDENTS_NUMBER IS NOT NULL
       AND :NEW.TOTAL_VISITORS IS NOT NULL
       AND :NEW.TOTAL_VISITORS > 0
    THEN
        :NEW.FOREIGN_RESIDENTS_PERCENT :=
            ROUND(
                :NEW.FOREIGN_RESIDENTS_NUMBER
                / :NEW.TOTAL_VISITORS * 100
            );
    ELSE
        :NEW.FOREIGN_RESIDENTS_PERCENT := NULL;
    END IF;

    -- Calculate foreign visits percentage.
    IF :NEW.FOREIGN_VISITS_NUMBER IS NOT NULL
       AND :NEW.TOTAL_VISITORS IS NOT NULL
       AND :NEW.TOTAL_VISITORS > 0
    THEN
        :NEW.FOREIGN_VISITS_PERCENT :=
            ROUND(
                :NEW.FOREIGN_VISITS_NUMBER
                / :NEW.TOTAL_VISITORS * 100
            );
    ELSE
        :NEW.FOREIGN_VISITS_PERCENT := NULL;
    END IF;
END;
/

-- Verify trigger compilation and status.
SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'TRG_VISITOR_STATS_CALCULATE';

-- Check compilation errors.
SELECT
    NAME,
    LINE,
    POSITION,
    TEXT
FROM USER_ERRORS
WHERE NAME = 'TRG_VISITOR_STATS_CALCULATE'
ORDER BY SEQUENCE;


-- ============================================================
-- TEST 2: AUTOMATIC VISITOR STATISTICS CALCULATIONS
-- Uses an existing record and rolls back all test changes.
-- ============================================================

SET SERVEROUTPUT ON;

ACCEPT v_password CHAR PROMPT 'Enter Data Officer password: ' HIDE

-- 1. Authenticate the Data Officer.
BEGIN
    APP_AUTH_PKG.PR_LOGIN(
        P_USERNAME => 'Isaro',
        P_PASSWORD => '&v_password'
    );
END;
/

-- 2. Test complete visitor data.
-- Expected total: 1,000
-- Expected percentages: 20%, 30%, 50%

UPDATE VISITOR_STATISTICS
SET
    RWANDAN_RESIDENTS_NUMBER = 200,
    FOREIGN_RESIDENTS_NUMBER = 300,
    FOREIGN_VISITS_NUMBER = 500
WHERE YEAR_ID = 2008;

SELECT
    YEAR_ID,
    RWANDAN_RESIDENTS_NUMBER,
    RWANDAN_RESIDENTS_PERCENT,
    FOREIGN_RESIDENTS_NUMBER,
    FOREIGN_RESIDENTS_PERCENT,
    FOREIGN_VISITS_NUMBER,
    FOREIGN_VISITS_PERCENT,
    TOTAL_VISITORS
FROM VISITOR_STATISTICS
WHERE YEAR_ID = 2008;


-- 3. Test missing visitor data.
-- Expected total: NULL
-- Expected percentages: NULL

UPDATE VISITOR_STATISTICS
SET
    RWANDAN_RESIDENTS_NUMBER = 200,
    FOREIGN_RESIDENTS_NUMBER = NULL,
    FOREIGN_VISITS_NUMBER = 500
WHERE YEAR_ID = 2008;

SELECT
    YEAR_ID,
    RWANDAN_RESIDENTS_NUMBER,
    RWANDAN_RESIDENTS_PERCENT,
    FOREIGN_RESIDENTS_NUMBER,
    FOREIGN_RESIDENTS_PERCENT,
    FOREIGN_VISITS_NUMBER,
    FOREIGN_VISITS_PERCENT,
    TOTAL_VISITORS
FROM VISITOR_STATISTICS
WHERE YEAR_ID = 2008;


-- 4. Restore the original historical record.
-- Also removes the temporary audit entries.

ROLLBACK;


-- 5. Log out.
BEGIN
    APP_AUTH_PKG.PR_LOGOUT;

    DBMS_OUTPUT.PUT_LINE(
        'Test session logged out.'
    );
END;
/

-- ============================================================
-- BUSINESS TRIGGER 3:
-- PREVENT NEGATIVE GORILLA STATISTICS VALUES
-- ============================================================

CREATE OR REPLACE TRIGGER TRG_GORILLA_STATS_VALIDATE
BEFORE INSERT OR UPDATE OF VALUE
ON GORILLA_STATISTICS
FOR EACH ROW
BEGIN
    IF :NEW.VALUE < 0 THEN
        RAISE_APPLICATION_ERROR(
            -20071,
            'Invalid gorilla statistic: VALUE cannot be negative.'
        );
    END IF;
END;
/

-- Verify trigger compilation and status.

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'TRG_GORILLA_STATS_VALIDATE';

-- Check compilation errors.

SELECT
    NAME,
    LINE,
    POSITION,
    TEXT
FROM USER_ERRORS
WHERE NAME = 'TRG_GORILLA_STATS_VALIDATE'
ORDER BY SEQUENCE;

-- ============================================================
-- TEST 3: GORILLA STATISTICS VALUE VALIDATION
-- Tests negative, zero, positive and NULL values.
-- ============================================================

SET SERVEROUTPUT ON;

ACCEPT v_password CHAR PROMPT 'Enter Data Officer password: ' HIDE

-- 1. Log in as Data Officer.
BEGIN
    APP_AUTH_PKG.PR_LOGIN(
        P_USERNAME => 'Isaro',
        P_PASSWORD => '&v_password'
    );
END;
/

-- 2. Test all four value conditions.
DECLARE
    L_TEST_ID NUMBER;
    L_VALUE NUMBER;
BEGIN
    -- Select an existing record for temporary testing.
    SELECT MIN(GORILLA_STATISTICS_ID)
    INTO L_TEST_ID
    FROM GORILLA_STATISTICS;

    DBMS_OUTPUT.PUT_LINE(
        'Testing record ID: ' || L_TEST_ID
    );

    -- TEST A: Negative value must be rejected.
    BEGIN
        UPDATE GORILLA_STATISTICS
        SET VALUE = -1
        WHERE GORILLA_STATISTICS_ID = L_TEST_ID;

        DBMS_OUTPUT.PUT_LINE(
            'TEST FAILED: Negative value was accepted.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = -20071 THEN
                DBMS_OUTPUT.PUT_LINE(
                    'TEST PASSED: Negative value rejected.'
                );
            ELSE
                RAISE;
            END IF;
    END;

    -- TEST B: Zero must be accepted.
    UPDATE GORILLA_STATISTICS
    SET VALUE = 0
    WHERE GORILLA_STATISTICS_ID = L_TEST_ID;

    SELECT VALUE
    INTO L_VALUE
    FROM GORILLA_STATISTICS
    WHERE GORILLA_STATISTICS_ID = L_TEST_ID;

    IF L_VALUE = 0 THEN
        DBMS_OUTPUT.PUT_LINE(
            'TEST PASSED: Zero value accepted.'
        );
    END IF;

    -- TEST C: Positive value must be accepted.
    UPDATE GORILLA_STATISTICS
    SET VALUE = 100
    WHERE GORILLA_STATISTICS_ID = L_TEST_ID;

    SELECT VALUE
    INTO L_VALUE
    FROM GORILLA_STATISTICS
    WHERE GORILLA_STATISTICS_ID = L_TEST_ID;

    IF L_VALUE = 100 THEN
        DBMS_OUTPUT.PUT_LINE(
            'TEST PASSED: Positive value accepted.'
        );
    END IF;

    -- TEST D: NULL must be accepted.
    UPDATE GORILLA_STATISTICS
    SET VALUE = NULL
    WHERE GORILLA_STATISTICS_ID = L_TEST_ID;

    SELECT VALUE
    INTO L_VALUE
    FROM GORILLA_STATISTICS
    WHERE GORILLA_STATISTICS_ID = L_TEST_ID;

    IF L_VALUE IS NULL THEN
        DBMS_OUTPUT.PUT_LINE(
            'TEST PASSED: NULL value accepted.'
        );
    END IF;
END;
/

-- 3. Undo all temporary updates and audit entries.
ROLLBACK;

-- 4. Log out.
BEGIN
    APP_AUTH_PKG.PR_LOGOUT;
    DBMS_OUTPUT.PUT_LINE('Test session logged out.');
END;
/

-- ============================================================
-- BUSINESS TRIGGER 4:
-- PREVENT NEGATIVE ACCOMMODATION CAPACITY VALUES
-- ============================================================

CREATE OR REPLACE TRIGGER TRG_CAPACITY_VALIDATE
BEFORE INSERT OR UPDATE OF VALUE
ON ACCOMMODATION_CAPACITY
FOR EACH ROW
BEGIN
    IF :NEW.VALUE < 0 THEN
        RAISE_APPLICATION_ERROR(
            -20072,
            'Invalid accommodation capacity: VALUE cannot be negative.'
        );
    END IF;
END;
/

-- Verify trigger compilation and status.

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'TRG_CAPACITY_VALIDATE';

-- Check compilation errors.

SELECT
    NAME,
    LINE,
    POSITION,
    TEXT
FROM USER_ERRORS
WHERE NAME = 'TRG_CAPACITY_VALIDATE'
ORDER BY SEQUENCE;

-- ============================================================
-- TEST 4: ACCOMMODATION CAPACITY VALUE VALIDATION
-- Tests negative, zero, positive and NULL values.
-- ============================================================

SET SERVEROUTPUT ON;

ACCEPT v_password CHAR PROMPT 'Enter Data Officer password: ' HIDE

-- 1. Log in as Data Officer.
BEGIN
    APP_AUTH_PKG.PR_LOGIN(
        P_USERNAME => 'Isaro',
        P_PASSWORD => '&v_password'
    );
END;
/

-- 2. Test all four value conditions.
DECLARE
    L_TEST_ID NUMBER;
    L_VALUE NUMBER;
BEGIN
    -- Select an existing accommodation record.
    SELECT MIN(CAPACITY_ID)
    INTO L_TEST_ID
    FROM ACCOMMODATION_CAPACITY;

    DBMS_OUTPUT.PUT_LINE(
        'Testing record ID: ' || L_TEST_ID
    );

    -- TEST A: Negative value must be rejected.
    BEGIN
        UPDATE ACCOMMODATION_CAPACITY
        SET VALUE = -1
        WHERE CAPACITY_ID = L_TEST_ID;

        DBMS_OUTPUT.PUT_LINE(
            'TEST FAILED: Negative value was accepted.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = -20072 THEN
                DBMS_OUTPUT.PUT_LINE(
                    'TEST PASSED: Negative value rejected.'
                );
            ELSE
                RAISE;
            END IF;
    END;

    -- TEST B: Zero must be accepted.
    UPDATE ACCOMMODATION_CAPACITY
    SET VALUE = 0
    WHERE CAPACITY_ID = L_TEST_ID;

    SELECT VALUE
    INTO L_VALUE
    FROM ACCOMMODATION_CAPACITY
    WHERE CAPACITY_ID = L_TEST_ID;

    IF L_VALUE = 0 THEN
        DBMS_OUTPUT.PUT_LINE(
            'TEST PASSED: Zero value accepted.'
        );
    END IF;

    -- TEST C: Positive value must be accepted.
    UPDATE ACCOMMODATION_CAPACITY
    SET VALUE = 100
    WHERE CAPACITY_ID = L_TEST_ID;

    SELECT VALUE
    INTO L_VALUE
    FROM ACCOMMODATION_CAPACITY
    WHERE CAPACITY_ID = L_TEST_ID;

    IF L_VALUE = 100 THEN
        DBMS_OUTPUT.PUT_LINE(
            'TEST PASSED: Positive value accepted.'
        );
    END IF;

    -- TEST D: NULL must be accepted.
    UPDATE ACCOMMODATION_CAPACITY
    SET VALUE = NULL
    WHERE CAPACITY_ID = L_TEST_ID;

    SELECT VALUE
    INTO L_VALUE
    FROM ACCOMMODATION_CAPACITY
    WHERE CAPACITY_ID = L_TEST_ID;

    IF L_VALUE IS NULL THEN
        DBMS_OUTPUT.PUT_LINE(
            'TEST PASSED: NULL value accepted.'
        );
    END IF;
END;
/

-- 3. Undo temporary updates and audit entries.
ROLLBACK;

-- 4. Log out.
BEGIN
    APP_AUTH_PKG.PR_LOGOUT;
    DBMS_OUTPUT.PUT_LINE('Test session logged out.');
END;
/
