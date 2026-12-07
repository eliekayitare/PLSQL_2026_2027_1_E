
-- =========================================================
-- TEST 1: AUTOMATIC BENEFICIARY FOLLOW-UP NOTIFICATION
-- Trigger: TRG_FOLLOWUP_NOTIFICATION
-- Table: BENEFICIARY_FOLLOWUPS
-- Timing: AFTER INSERT
-- Level: ROW
-- Event: INSERT
-- Expected: One unread notification is generated.
--
-- Author: Umwali Keza Kenia
-- Student ID: 29079
-- =========================================================

DECLARE
    V_FOLLOWUP_ID NUMBER;
    V_NOTIFICATION_COUNT NUMBER;
    V_NOTIFICATION_TYPE VARCHAR2(30);
    V_NOTIFICATION_STATUS VARCHAR2(20);
BEGIN
    SAVEPOINT TEST_FOLLOWUP_NOTIFICATION;

    -- Record temporary follow-up
    RECBMS_BUSINESS_PKG.RECORD_BENEFICIARY_FOLLOWUP(
        P_BENEFICIARY_ID     => 251,
        P_SOCIAL_WORKER_ID   => 2,
        P_FOLLOWUP_DATE      => SYSDATE,
        P_FOLLOWUP_TYPE      => 'HOME_VISIT',
        P_OBSERVATIONS       => 'Trigger 1 automatic notification test.',
        P_SUPPORT_PROVIDED   => 'Test support',
        P_NEXT_FOLLOWUP_DATE => SYSDATE + 7,
        P_FOLLOWUP_STATUS    => 'COMPLETED',
        P_FOLLOWUP_ID        => V_FOLLOWUP_ID
    );

    DBMS_OUTPUT.PUT_LINE(
        'FOLLOW-UP ID: ' || V_FOLLOWUP_ID
    );

    -- Verify automatic notification
    SELECT COUNT(*)
    INTO V_NOTIFICATION_COUNT
    FROM SYSTEM_NOTIFICATIONS
    WHERE FOLLOWUP_ID = V_FOLLOWUP_ID;

    IF V_NOTIFICATION_COUNT = 1 THEN
        SELECT NOTIFICATION_TYPE, NOTIFICATION_STATUS
        INTO V_NOTIFICATION_TYPE, V_NOTIFICATION_STATUS
        FROM SYSTEM_NOTIFICATIONS
        WHERE FOLLOWUP_ID = V_FOLLOWUP_ID;

        DBMS_OUTPUT.PUT_LINE('TRIGGER TEST: PASSED');
        DBMS_OUTPUT.PUT_LINE(
            'NOTIFICATION TYPE: ' || V_NOTIFICATION_TYPE
        );
        DBMS_OUTPUT.PUT_LINE(
            'NOTIFICATION STATUS: ' || V_NOTIFICATION_STATUS
        );
    ELSE
        RAISE_APPLICATION_ERROR(
            -20001,
            'Trigger did not create the expected notification.'
        );
    END IF;

    -- Remove temporary test records
    ROLLBACK TO TEST_FOLLOWUP_NOTIFICATION;

    DBMS_OUTPUT.PUT_LINE('TEST DATA ROLLED BACK.');

END;
/


-- =========================================================
-- TEST 2: AUTOMATIC HEALTHCARE ASSISTANCE NOTIFICATION
-- Trigger: TRG_HEALTHCARE_NOTIFICATION
-- Table: HEALTHCARE_ASSISTANCE
-- Timing: AFTER INSERT
-- Level: ROW
-- Event: INSERT
-- Expected: One unread healthcare notification is generated.
--
-- Author: Umwali Keza Kenia
-- Student ID: 29079
-- =========================================================

DECLARE
    V_ASSISTANCE_ID NUMBER;
    V_NOTIFICATION_COUNT NUMBER;
    V_NOTIFICATION_TYPE VARCHAR2(30);
    V_NOTIFICATION_STATUS VARCHAR2(20);
BEGIN
    SAVEPOINT TEST_HEALTHCARE_NOTIFICATION;

    -- Record temporary healthcare assistance
    RECBMS_BUSINESS_PKG.RECORD_HEALTHCARE_ASSISTANCE(
        P_APPLICATION_ID      => 13,
        P_BENEFICIARY_ID      => 13,
        P_PROVIDER_ID         => 41,
        P_HANDLED_BY          => 2,
        P_ASSISTANCE_DATE     => SYSDATE,
        P_ASSISTANCE_TYPE     => 'MEDICAL CONSULTATION',
        P_SERVICE_DESCRIPTION => 'Trigger 2 automatic notification test.',
        P_ASSISTANCE_STATUS   => 'PROVIDED',
        P_NOTES               => 'Temporary trigger test.',
        P_ASSISTANCE_ID       => V_ASSISTANCE_ID
    );

    DBMS_OUTPUT.PUT_LINE(
        'ASSISTANCE ID: ' || V_ASSISTANCE_ID
    );

    -- Verify automatic notification
    SELECT COUNT(*)
    INTO V_NOTIFICATION_COUNT
    FROM SYSTEM_NOTIFICATIONS
    WHERE ASSISTANCE_ID = V_ASSISTANCE_ID;

    IF V_NOTIFICATION_COUNT = 1 THEN
        SELECT NOTIFICATION_TYPE, NOTIFICATION_STATUS
        INTO V_NOTIFICATION_TYPE, V_NOTIFICATION_STATUS
        FROM SYSTEM_NOTIFICATIONS
        WHERE ASSISTANCE_ID = V_ASSISTANCE_ID;

        DBMS_OUTPUT.PUT_LINE('TRIGGER TEST: PASSED');
        DBMS_OUTPUT.PUT_LINE(
            'NOTIFICATION TYPE: ' || V_NOTIFICATION_TYPE
        );
        DBMS_OUTPUT.PUT_LINE(
            'NOTIFICATION STATUS: ' || V_NOTIFICATION_STATUS
        );
    ELSE
        RAISE_APPLICATION_ERROR(
            -20002,
            'Trigger did not create the expected notification.'
        );
    END IF;

    -- Remove temporary test records
    ROLLBACK TO TEST_HEALTHCARE_NOTIFICATION;

    DBMS_OUTPUT.PUT_LINE('TEST DATA ROLLED BACK.');

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO TEST_HEALTHCARE_NOTIFICATION;
        RAISE;
END;
/


-- =========================================================
-- TEST 3: AUTOMATIC FOOD-BENEFIT USAGE NOTIFICATION
-- Trigger: TRG_FOOD_USAGE_NOTIFICATION
-- Table: BENEFIT_USAGE
-- Timing: AFTER INSERT
-- Level: ROW
-- Event: INSERT
-- Expected: One unread notification is generated when
--           food-benefit usage status is USED.
--
-- Author: Umwali Keza Kenia
-- Student ID: 29079
-- =========================================================

DECLARE
    V_USAGE_ID NUMBER;
    V_NOTIFICATION_COUNT NUMBER;
    V_NOTIFICATION_TYPE VARCHAR2(30);
    V_NOTIFICATION_STATUS VARCHAR2(20);
    V_TRANSACTION_REFERENCE VARCHAR2(40);
BEGIN
    SAVEPOINT TEST_FOOD_USAGE_NOTIFICATION;

    V_TRANSACTION_REFERENCE :=
        'TRG3TEST' || TO_CHAR(SYSTIMESTAMP, 'YYYYMMDDHH24MISSFF3');

    -- Record temporary food-benefit usage
    RECBMS_BUSINESS_PKG.RECORD_FOOD_BENEFIT_USAGE(
        P_APPLICATION_ID       => 648,
        P_BENEFICIARY_ID       => 648,
        P_PROVIDER_ID          => 178,
        P_RECORDED_BY          => 2,
        P_BENEFIT_DESCRIPTION  => 'Monthly Food Package',
        P_DISCOUNT_AMOUNT      => 3000,
        P_USAGE_STATUS         => 'USED',
        P_TRANSACTION_REFERENCE => V_TRANSACTION_REFERENCE,
        P_NOTES                => 'Trigger 3 automatic notification test.',
        P_USAGE_ID             => V_USAGE_ID
    );

    DBMS_OUTPUT.PUT_LINE('USAGE ID: ' || V_USAGE_ID);

    -- Verify automatic notification
    SELECT COUNT(*)
    INTO V_NOTIFICATION_COUNT
    FROM SYSTEM_NOTIFICATIONS
    WHERE USAGE_ID = V_USAGE_ID;

    IF V_NOTIFICATION_COUNT = 1 THEN
        SELECT NOTIFICATION_TYPE, NOTIFICATION_STATUS
        INTO V_NOTIFICATION_TYPE, V_NOTIFICATION_STATUS
        FROM SYSTEM_NOTIFICATIONS
        WHERE USAGE_ID = V_USAGE_ID;

        DBMS_OUTPUT.PUT_LINE('TRIGGER TEST: PASSED');
        DBMS_OUTPUT.PUT_LINE(
            'NOTIFICATION TYPE: ' || V_NOTIFICATION_TYPE
        );
        DBMS_OUTPUT.PUT_LINE(
            'NOTIFICATION STATUS: ' || V_NOTIFICATION_STATUS
        );
    ELSE
        RAISE_APPLICATION_ERROR(
            -20003,
            'Trigger did not create the expected notification.'
        );
    END IF;

    -- Remove temporary test records
    ROLLBACK TO TEST_FOOD_USAGE_NOTIFICATION;

    DBMS_OUTPUT.PUT_LINE('TEST DATA ROLLED BACK.');

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO TEST_FOOD_USAGE_NOTIFICATION;
        RAISE;
END;
/

-- =========================================================
-- TEST 4: AUTOMATIC CANCELLATION OF REJECTED PAYMENTS
-- Trigger: TRG_CANCEL_REJECTED_PAYMENTS
-- Table: BENEFIT_APPLICATIONS
-- Timing: AFTER UPDATE
-- Level: ROW
-- Event: UPDATE OF APPLICATION_STATUS
--
-- Expected:
-- When application 204 is rejected, its pending payment
-- must automatically change to CANCELLED.
--
-- Author: Umwali Keza Kenia
-- Student ID: 29079
-- =========================================================

DECLARE
    V_PAYMENT_ID NUMBER;
    V_PAYMENT_STATUS VARCHAR2(20);
    V_APPLICATION_STATUS VARCHAR2(20);
BEGIN
    SAVEPOINT TEST_REJECTED_PAYMENT;

    -- Create a temporary pending payment
    INSERT INTO BENEFIT_PAYMENTS (
        APPLICATION_ID,
        BENEFICIARY_ID,
        PAYMENT_AMOUNT,
        PAYMENT_METHOD,
        PAYMENT_STATUS,
        TRANSACTION_REFERENCE
    )
    VALUES (
        204,
        204,
        5000,
        'MOBILE_MONEY',
        'PENDING',
        'TRG4TEST' || TO_CHAR(SYSTIMESTAMP, 'YYYYMMDDHH24MISSFF3')
    )
    RETURNING PAYMENT_ID INTO V_PAYMENT_ID;

    DBMS_OUTPUT.PUT_LINE(
        'TEMPORARY PAYMENT ID: ' || V_PAYMENT_ID
    );

    -- Reject the application through the business package
    RECBMS_BUSINESS_PKG.DECIDE_BENEFIT_APPLICATION(
        P_APPLICATION_ID => 204,
        P_DECISION => 'REJECTED',
        P_DECISION_REASON => 'Trigger 4 automatic cancellation test.'
    );

    -- Verify the payment was automatically cancelled
    SELECT PAYMENT_STATUS
    INTO V_PAYMENT_STATUS
    FROM BENEFIT_PAYMENTS
    WHERE PAYMENT_ID = V_PAYMENT_ID;

    SELECT APPLICATION_STATUS
    INTO V_APPLICATION_STATUS
    FROM BENEFIT_APPLICATIONS
    WHERE APPLICATION_ID = 204;

    DBMS_OUTPUT.PUT_LINE(
        'APPLICATION STATUS: ' || V_APPLICATION_STATUS
    );

    DBMS_OUTPUT.PUT_LINE(
        'PAYMENT STATUS: ' || V_PAYMENT_STATUS
    );

    IF V_APPLICATION_STATUS = 'REJECTED'
       AND V_PAYMENT_STATUS = 'CANCELLED'
    THEN
        DBMS_OUTPUT.PUT_LINE('TRIGGER TEST: PASSED');
    ELSE
        RAISE_APPLICATION_ERROR(
            -20004,
            'Trigger did not automatically cancel the pending payment.'
        );
    END IF;

    -- Restore original application and remove test payment
    ROLLBACK TO TEST_REJECTED_PAYMENT;

    DBMS_OUTPUT.PUT_LINE('TEST DATA ROLLED BACK.');

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO TEST_REJECTED_PAYMENT;
        RAISE;
END;
/