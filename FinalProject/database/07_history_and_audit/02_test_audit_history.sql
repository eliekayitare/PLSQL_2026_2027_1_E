
-- =========================================================
-- PROJECT: RWANDA ELDERLY CARE AND BENEFITS MANAGEMENT SYSTEM
-- REQUIREMENT 6: HISTORY AND AUDIT
-- FILE: 02_test_audit_history.sql
--
-- TEST 1: AUDIT BENEFIT APPLICATION DECISION
--
-- Trigger: TRG_AUDIT_BENEFIT_APPLICATIONS
-- Table: BENEFIT_APPLICATIONS
-- Expected:
-- USERNAME = TESTSW29079
-- ACTION_TYPE = DECISION
-- OLD STATUS = PENDING
-- NEW STATUS = REJECTED
--
-- Author: Umwali Keza Kenia
-- Student ID: 29079
-- =========================================================

SET SERVEROUTPUT ON;

DECLARE
    V_AUDIT_COUNT NUMBER;
    V_USERNAME VARCHAR2(100);
    V_ACTION_TYPE VARCHAR2(20);
    V_OLD_VALUE VARCHAR2(1000);
    V_NEW_VALUE VARCHAR2(1000);
BEGIN
    SAVEPOINT TEST_APPLICATION_AUDIT;

    -- Reject application through the business package
    RECBMS_BUSINESS_PKG.DECIDE_BENEFIT_APPLICATION(
        P_APPLICATION_ID => 204,
        P_DECISION => 'REJECTED',
        P_DECISION_REASON => 'Audit trigger test.'
    );

    -- Verify the audit record
    SELECT COUNT(*)
    INTO V_AUDIT_COUNT
    FROM SYSTEM_AUDIT_HISTORY
    WHERE TABLE_NAME = 'BENEFIT_APPLICATIONS'
      AND RECORD_ID = '204'
      AND USER_ID = 2
      AND ACTION_TYPE = 'DECISION';

    IF V_AUDIT_COUNT = 1 THEN

        SELECT USERNAME,
               ACTION_TYPE,
               OLD_VALUE,
               NEW_VALUE
        INTO V_USERNAME,
             V_ACTION_TYPE,
             V_OLD_VALUE,
             V_NEW_VALUE
        FROM SYSTEM_AUDIT_HISTORY
        WHERE TABLE_NAME = 'BENEFIT_APPLICATIONS'
          AND RECORD_ID = '204'
          AND USER_ID = 2
          AND ACTION_TYPE = 'DECISION';

        DBMS_OUTPUT.PUT_LINE('AUDIT TEST: PASSED');
        DBMS_OUTPUT.PUT_LINE('USERNAME: ' || V_USERNAME);
        DBMS_OUTPUT.PUT_LINE('ACTION: ' || V_ACTION_TYPE);
        DBMS_OUTPUT.PUT_LINE('OLD VALUE: ' || V_OLD_VALUE);
        DBMS_OUTPUT.PUT_LINE('NEW VALUE: ' || V_NEW_VALUE);

    ELSE
        RAISE_APPLICATION_ERROR(
            -20006,
            'Expected audit record was not found.'
        );
    END IF;

    -- Restore application and remove temporary audit record
    ROLLBACK TO TEST_APPLICATION_AUDIT;

    DBMS_OUTPUT.PUT_LINE('TEST DATA ROLLED BACK.');

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO TEST_APPLICATION_AUDIT;
        RAISE;
END;
/

-- =========================================================
-- TEST 2: AUDIT BENEFIT PAYMENT UPDATE
--
-- Trigger: TRG_AUDIT_BENEFIT_PAYMENTS
-- Table: BENEFIT_PAYMENTS
-- Event: UPDATE
--
-- Expected:
-- USERNAME = TESTSW29079
-- ACTION_TYPE = UPDATE
-- OLD STATUS = PENDING
-- NEW STATUS = FAILED
--
-- Author: Umwali Keza Kenia
-- Student ID: 29079
-- =========================================================

SET SERVEROUTPUT ON;

DECLARE
    V_USER_ID NUMBER;
    V_USERNAME VARCHAR2(100);
    V_ACTION_TYPE VARCHAR2(20);
    V_OLD_VALUE VARCHAR2(1000);
    V_NEW_VALUE VARCHAR2(1000);
BEGIN
    SAVEPOINT TEST_PAYMENT_AUDIT;

    V_USER_ID := RECBMS_AUTH_PKG.GET_CURRENT_USER_ID;

    IF V_USER_ID IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20007,
            'Please log in before running this test.'
        );
    END IF;

    -- Temporarily update the payment
    UPDATE BENEFIT_PAYMENTS
    SET PAYMENT_STATUS = 'FAILED'
    WHERE PAYMENT_ID = 260
      AND PAYMENT_STATUS = 'PENDING';

    IF SQL%ROWCOUNT <> 1 THEN
        RAISE_APPLICATION_ERROR(
            -20008,
            'Expected payment was not updated.'
        );
    END IF;

    -- Retrieve the audit record
    SELECT USERNAME,
           ACTION_TYPE,
           OLD_VALUE,
           NEW_VALUE
    INTO V_USERNAME,
         V_ACTION_TYPE,
         V_OLD_VALUE,
         V_NEW_VALUE
    FROM SYSTEM_AUDIT_HISTORY
    WHERE TABLE_NAME = 'BENEFIT_PAYMENTS'
      AND RECORD_ID = '260'
      AND USER_ID = V_USER_ID
      AND ACTION_TYPE = 'UPDATE'
    ORDER BY AUDIT_ID DESC
    FETCH FIRST 1 ROW ONLY;

    IF V_USERNAME = 'TESTSW29079'
       AND V_ACTION_TYPE = 'UPDATE'
       AND V_OLD_VALUE LIKE '%STATUS=PENDING%'
       AND V_NEW_VALUE LIKE '%STATUS=FAILED%' THEN

        DBMS_OUTPUT.PUT_LINE('PAYMENT AUDIT TEST: PASSED');
        DBMS_OUTPUT.PUT_LINE('USERNAME: ' || V_USERNAME);
        DBMS_OUTPUT.PUT_LINE('ACTION: ' || V_ACTION_TYPE);
        DBMS_OUTPUT.PUT_LINE('OLD VALUE: ' || V_OLD_VALUE);
        DBMS_OUTPUT.PUT_LINE('NEW VALUE: ' || V_NEW_VALUE);

    ELSE
        RAISE_APPLICATION_ERROR(
            -20009,
            'Payment audit values do not match expected results.'
        );
    END IF;

    ROLLBACK TO TEST_PAYMENT_AUDIT;

    DBMS_OUTPUT.PUT_LINE('TEST DATA ROLLED BACK.');

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO TEST_PAYMENT_AUDIT;
        RAISE;
END;
/

-- =========================================================
-- TEST 3: AUDIT BENEFICIARY UPDATE
--
-- Trigger: TRG_AUDIT_BENEFICIARIES
-- Table: BENEFICIARIES
-- Event: UPDATE
--
-- Expected:
-- USERNAME = TESTSW29079
-- ACTION_TYPE = UPDATE
-- OLD PHONE = NULL
-- NEW PHONE = 0788000000
--
-- Author: Umwali Keza Kenia
-- Student ID: 29079
-- =========================================================

SET SERVEROUTPUT ON;

DECLARE
    V_USER_ID NUMBER;
    V_USERNAME VARCHAR2(100);
    V_ACTION_TYPE VARCHAR2(20);
    V_OLD_VALUE VARCHAR2(1000);
    V_NEW_VALUE VARCHAR2(1000);
BEGIN
    SAVEPOINT TEST_BENEFICIARY_AUDIT;

    V_USER_ID := RECBMS_AUTH_PKG.GET_CURRENT_USER_ID;

    IF V_USER_ID IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20010,
            'Please log in before running this test.'
        );
    END IF;

    UPDATE BENEFICIARIES
    SET PHONE_NUMBER = '0788000000'
    WHERE BENEFICIARY_ID = 251
      AND PHONE_NUMBER IS NULL;

    IF SQL%ROWCOUNT <> 1 THEN
        RAISE_APPLICATION_ERROR(
            -20011,
            'Expected beneficiary was not updated.'
        );
    END IF;

    SELECT USERNAME,
           ACTION_TYPE,
           OLD_VALUE,
           NEW_VALUE
    INTO V_USERNAME,
         V_ACTION_TYPE,
         V_OLD_VALUE,
         V_NEW_VALUE
    FROM SYSTEM_AUDIT_HISTORY
    WHERE TABLE_NAME = 'BENEFICIARIES'
      AND RECORD_ID = '251'
      AND USER_ID = V_USER_ID
      AND ACTION_TYPE = 'UPDATE'
    ORDER BY AUDIT_ID DESC
    FETCH FIRST 1 ROW ONLY;

    IF V_USERNAME = 'TESTSW29079'
       AND V_ACTION_TYPE = 'UPDATE'
       AND V_OLD_VALUE LIKE '%PHONE=%'
       AND V_NEW_VALUE LIKE '%PHONE=0788000000%' THEN

        DBMS_OUTPUT.PUT_LINE('BENEFICIARY AUDIT TEST: PASSED');
        DBMS_OUTPUT.PUT_LINE('USERNAME: ' || V_USERNAME);
        DBMS_OUTPUT.PUT_LINE('ACTION: ' || V_ACTION_TYPE);
        DBMS_OUTPUT.PUT_LINE('OLD VALUE: ' || V_OLD_VALUE);
        DBMS_OUTPUT.PUT_LINE('NEW VALUE: ' || V_NEW_VALUE);

    ELSE
        RAISE_APPLICATION_ERROR(
            -20012,
            'Beneficiary audit values do not match expected results.'
        );
    END IF;

    ROLLBACK TO TEST_BENEFICIARY_AUDIT;

    DBMS_OUTPUT.PUT_LINE('TEST DATA ROLLED BACK.');

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO TEST_BENEFICIARY_AUDIT;
        RAISE;
END;
/

-- =========================================================
-- TEST 4: AUDIT FOOD BENEFIT USAGE UPDATE
--
-- Trigger: TRG_AUDIT_BENEFIT_USAGE
-- Table: BENEFIT_USAGE
-- Event: UPDATE
--
-- Expected:
-- USERNAME = TESTSW29079
-- ACTION_TYPE = UPDATE
-- OLD STATUS = USED
-- NEW STATUS = CANCELLED
--
-- Author: Umwali Keza Kenia
-- Student ID: 29079
-- =========================================================

SET SERVEROUTPUT ON;

DECLARE
    V_USER_ID NUMBER;
    V_USERNAME VARCHAR2(100);
    V_ACTION_TYPE VARCHAR2(20);
    V_OLD_VALUE VARCHAR2(1000);
    V_NEW_VALUE VARCHAR2(1000);
BEGIN
    SAVEPOINT TEST_FOOD_USAGE_AUDIT;

    V_USER_ID := RECBMS_AUTH_PKG.GET_CURRENT_USER_ID;

    IF V_USER_ID IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20013,
            'Please log in before running this test.'
        );
    END IF;

    UPDATE BENEFIT_USAGE
    SET USAGE_STATUS = 'CANCELLED'
    WHERE USAGE_ID = 128
      AND USAGE_STATUS = 'USED';

    IF SQL%ROWCOUNT <> 1 THEN
        RAISE_APPLICATION_ERROR(
            -20014,
            'Expected food benefit usage was not updated.'
        );
    END IF;

    SELECT USERNAME,
           ACTION_TYPE,
           OLD_VALUE,
           NEW_VALUE
    INTO V_USERNAME,
         V_ACTION_TYPE,
         V_OLD_VALUE,
         V_NEW_VALUE
    FROM SYSTEM_AUDIT_HISTORY
    WHERE TABLE_NAME = 'BENEFIT_USAGE'
      AND RECORD_ID = '128'
      AND USER_ID = V_USER_ID
      AND ACTION_TYPE = 'UPDATE'
    ORDER BY AUDIT_ID DESC
    FETCH FIRST 1 ROW ONLY;

    IF V_USERNAME = 'TESTSW29079'
       AND V_ACTION_TYPE = 'UPDATE'
       AND V_OLD_VALUE LIKE '%STATUS=USED%'
       AND V_NEW_VALUE LIKE '%STATUS=CANCELLED%' THEN

        DBMS_OUTPUT.PUT_LINE('FOOD USAGE AUDIT TEST: PASSED');
        DBMS_OUTPUT.PUT_LINE('USERNAME: ' || V_USERNAME);
        DBMS_OUTPUT.PUT_LINE('ACTION: ' || V_ACTION_TYPE);
        DBMS_OUTPUT.PUT_LINE('OLD VALUE: ' || V_OLD_VALUE);
        DBMS_OUTPUT.PUT_LINE('NEW VALUE: ' || V_NEW_VALUE);

    ELSE
        RAISE_APPLICATION_ERROR(
            -20015,
            'Food usage audit values do not match expected results.'
        );
    END IF;

    ROLLBACK TO TEST_FOOD_USAGE_AUDIT;

    DBMS_OUTPUT.PUT_LINE('TEST DATA ROLLED BACK.');

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO TEST_FOOD_USAGE_AUDIT;
        RAISE;
END;
/

-- =========================================================
-- TEST 5: AUDIT HEALTHCARE ASSISTANCE UPDATE
--
-- Trigger: TRG_AUDIT_HEALTHCARE_ASSISTANCE
-- Table: HEALTHCARE_ASSISTANCE
-- Event: UPDATE
--
-- Expected:
-- USERNAME = TESTSW29079
-- ACTION_TYPE = UPDATE
-- STATUS = PROVIDED
-- NEW NOTES = Audit trigger test.
--
-- Author: Umwali Keza Kenia
-- Student ID: 29079
-- =========================================================

SET SERVEROUTPUT ON;

DECLARE
    V_USER_ID NUMBER;
    V_USERNAME VARCHAR2(100);
    V_ACTION_TYPE VARCHAR2(20);
    V_OLD_VALUE VARCHAR2(1000);
    V_NEW_VALUE VARCHAR2(1000);
BEGIN
    SAVEPOINT TEST_HEALTHCARE_AUDIT;

    V_USER_ID := RECBMS_AUTH_PKG.GET_CURRENT_USER_ID;

    IF V_USER_ID IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20016,
            'Please log in before running this test.'
        );
    END IF;

    UPDATE HEALTHCARE_ASSISTANCE
    SET NOTES = 'Audit trigger test.'
    WHERE ASSISTANCE_ID = 133
      AND ASSISTANCE_STATUS = 'PROVIDED';

    IF SQL%ROWCOUNT <> 1 THEN
        RAISE_APPLICATION_ERROR(
            -20017,
            'Expected healthcare assistance record was not updated.'
        );
    END IF;

    SELECT USERNAME,
           ACTION_TYPE,
           OLD_VALUE,
           NEW_VALUE
    INTO V_USERNAME,
         V_ACTION_TYPE,
         V_OLD_VALUE,
         V_NEW_VALUE
    FROM SYSTEM_AUDIT_HISTORY
    WHERE TABLE_NAME = 'HEALTHCARE_ASSISTANCE'
      AND RECORD_ID = '133'
      AND USER_ID = V_USER_ID
      AND ACTION_TYPE = 'UPDATE'
    ORDER BY AUDIT_ID DESC
    FETCH FIRST 1 ROW ONLY;

    IF V_USERNAME = 'TESTSW29079'
       AND V_ACTION_TYPE = 'UPDATE'
       AND V_OLD_VALUE LIKE '%STATUS=PROVIDED%'
       AND V_NEW_VALUE LIKE '%NOTES=Audit trigger test.%'
       AND V_NEW_VALUE LIKE '%STATUS=PROVIDED%' THEN

        DBMS_OUTPUT.PUT_LINE('HEALTHCARE AUDIT TEST: PASSED');
        DBMS_OUTPUT.PUT_LINE('USERNAME: ' || V_USERNAME);
        DBMS_OUTPUT.PUT_LINE('ACTION: ' || V_ACTION_TYPE);
        DBMS_OUTPUT.PUT_LINE('OLD VALUE: ' || V_OLD_VALUE);
        DBMS_OUTPUT.PUT_LINE('NEW VALUE: ' || V_NEW_VALUE);

    ELSE
        RAISE_APPLICATION_ERROR(
            -20018,
            'Healthcare audit values do not match expected results.'
        );
    END IF;

    ROLLBACK TO TEST_HEALTHCARE_AUDIT;

    DBMS_OUTPUT.PUT_LINE('TEST DATA ROLLED BACK.');

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO TEST_HEALTHCARE_AUDIT;
        RAISE;
END;
/

-- =========================================================
-- TEST 6: AUDIT BENEFICIARY FOLLOW-UP UPDATE
--
-- Trigger: TRG_AUDIT_BENEFICIARY_FOLLOWUPS
-- Table: BENEFICIARY_FOLLOWUPS
-- Event: UPDATE
--
-- Expected:
-- USERNAME = TESTSW29079
-- ACTION_TYPE = UPDATE
-- OLD OBSERVATIONS = Existing observations
-- NEW OBSERVATIONS = Audit trigger test.
--
-- Author: Umwali Keza Kenia
-- Student ID: 29079
-- =========================================================

SET SERVEROUTPUT ON;

DECLARE
    V_USER_ID NUMBER;
    V_USERNAME VARCHAR2(100);
    V_ACTION_TYPE VARCHAR2(20);
    V_OLD_VALUE VARCHAR2(1000);
    V_NEW_VALUE VARCHAR2(1000);
BEGIN
    SAVEPOINT TEST_FOLLOWUP_AUDIT;

    V_USER_ID := RECBMS_AUTH_PKG.GET_CURRENT_USER_ID;

    IF V_USER_ID IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20019,
            'Please log in before running this test.'
        );
    END IF;

    UPDATE BENEFICIARY_FOLLOWUPS
    SET OBSERVATIONS = 'Audit trigger test.'
    WHERE FOLLOWUP_ID = 133;

    IF SQL%ROWCOUNT <> 1 THEN
        RAISE_APPLICATION_ERROR(
            -20020,
            'Expected follow-up record was not updated.'
        );
    END IF;

    SELECT USERNAME,
           ACTION_TYPE,
           OLD_VALUE,
           NEW_VALUE
    INTO V_USERNAME,
         V_ACTION_TYPE,
         V_OLD_VALUE,
         V_NEW_VALUE
    FROM SYSTEM_AUDIT_HISTORY
    WHERE TABLE_NAME = 'BENEFICIARY_FOLLOWUPS'
      AND RECORD_ID = '133'
      AND USER_ID = V_USER_ID
      AND ACTION_TYPE = 'UPDATE'
    ORDER BY AUDIT_ID DESC
    FETCH FIRST 1 ROW ONLY;

    IF V_USERNAME = 'TESTSW29079'
       AND V_ACTION_TYPE = 'UPDATE'
       AND V_OLD_VALUE LIKE '%Living conditions and general welfare were reviewed.%'
       AND V_NEW_VALUE LIKE '%OBSERVATIONS=Audit trigger test.%' THEN

        DBMS_OUTPUT.PUT_LINE('FOLLOW-UP AUDIT TEST: PASSED');
        DBMS_OUTPUT.PUT_LINE('USERNAME: ' || V_USERNAME);
        DBMS_OUTPUT.PUT_LINE('ACTION: ' || V_ACTION_TYPE);
        DBMS_OUTPUT.PUT_LINE('OLD VALUE: ' || V_OLD_VALUE);
        DBMS_OUTPUT.PUT_LINE('NEW VALUE: ' || V_NEW_VALUE);

    ELSE
        RAISE_APPLICATION_ERROR(
            -20021,
            'Follow-up audit values do not match expected results.'
        );
    END IF;

    ROLLBACK TO TEST_FOLLOWUP_AUDIT;

    DBMS_OUTPUT.PUT_LINE('TEST DATA ROLLED BACK.');

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO TEST_FOLLOWUP_AUDIT;
        RAISE;
END;
/