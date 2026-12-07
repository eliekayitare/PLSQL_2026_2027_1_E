-- =========================================================
-- TRIGGER 1: AUTOMATIC BENEFICIARY FOLLOW-UP NOTIFICATION
-- Table: BENEFICIARY_FOLLOWUPS
-- Timing: AFTER INSERT
-- Level: ROW
-- Event: INSERT
--
-- Rule:
-- Automatically creates an unread notification whenever
-- a beneficiary follow-up is recorded.
--
-- Author: Umwali Keza Kenia
-- Student ID: 29079
-- =========================================================

CREATE OR REPLACE TRIGGER TRG_FOLLOWUP_NOTIFICATION
AFTER INSERT ON BENEFICIARY_FOLLOWUPS
FOR EACH ROW
BEGIN
    INSERT INTO SYSTEM_NOTIFICATIONS (
        BENEFICIARY_ID,
        NOTIFICATION_TYPE,
        FOLLOWUP_ID,
        NOTIFICATION_MESSAGE
    )
    VALUES (
        :NEW.BENEFICIARY_ID,
        'FOLLOWUP',
        :NEW.FOLLOWUP_ID,
        'A new beneficiary follow-up has been recorded.'
    );
END;
/


-- =========================================================
-- TRIGGER 2: AUTOMATIC HEALTHCARE ASSISTANCE NOTIFICATION
-- Table: HEALTHCARE_ASSISTANCE
-- Timing: AFTER INSERT
-- Level: ROW
-- Event: INSERT
--
-- Rule:
-- Automatically creates an unread notification whenever
-- healthcare assistance is recorded for a beneficiary.
--
-- Author: Umwali Keza Kenia
-- Student ID: 29079
-- =========================================================

CREATE OR REPLACE TRIGGER TRG_HEALTHCARE_NOTIFICATION
AFTER INSERT ON HEALTHCARE_ASSISTANCE
FOR EACH ROW
BEGIN
    INSERT INTO SYSTEM_NOTIFICATIONS (
        BENEFICIARY_ID,
        NOTIFICATION_TYPE,
        ASSISTANCE_ID,
        NOTIFICATION_MESSAGE
    )
    VALUES (
        :NEW.BENEFICIARY_ID,
        'HEALTHCARE_ASSISTANCE',
        :NEW.ASSISTANCE_ID,
        'Healthcare assistance has been recorded for this beneficiary.'
    );
END;
/


-- =========================================================
-- TRIGGER 3: AUTOMATIC FOOD-BENEFIT USAGE NOTIFICATION
-- Table: BENEFIT_USAGE
-- Timing: AFTER INSERT
-- Level: ROW
-- Event: INSERT
--
-- Rule:
-- Automatically creates an unread notification whenever
-- a beneficiary successfully uses a food benefit.
-- Notifications are only created when USAGE_STATUS = 'USED'.
--
-- Author: Umwali Keza Kenia
-- Student ID: 29079
-- =========================================================

CREATE OR REPLACE TRIGGER TRG_FOOD_USAGE_NOTIFICATION
AFTER INSERT ON BENEFIT_USAGE
FOR EACH ROW
BEGIN
    IF :NEW.USAGE_STATUS = 'USED' THEN
        INSERT INTO SYSTEM_NOTIFICATIONS (
            BENEFICIARY_ID,
            NOTIFICATION_TYPE,
            USAGE_ID,
            NOTIFICATION_MESSAGE
        )
        VALUES (
            :NEW.BENEFICIARY_ID,
            'FOOD_USAGE',
            :NEW.USAGE_ID,
            'A food benefit has been used by this beneficiary.'
        );
    END IF;
END;
/

-- =========================================================
-- TRIGGER 4: AUTOMATIC CANCELLATION OF REJECTED PAYMENTS
-- Table: BENEFIT_APPLICATIONS
-- Timing: AFTER UPDATE
-- Level: ROW
-- Event: UPDATE OF APPLICATION_STATUS
--
-- RULE:
-- When a benefit application is changed to REJECTED,
-- automatically cancel all PENDING payments associated
-- with that application.
--
-- Author: Umwali Keza Kenia
-- Student ID: 29079
-- =========================================================

CREATE OR REPLACE TRIGGER TRG_CANCEL_REJECTED_PAYMENTS
AFTER UPDATE OF APPLICATION_STATUS
ON BENEFIT_APPLICATIONS
FOR EACH ROW
WHEN (
    NEW.APPLICATION_STATUS = 'REJECTED'
    AND OLD.APPLICATION_STATUS <> 'REJECTED'
)
BEGIN
    UPDATE BENEFIT_PAYMENTS
    SET PAYMENT_STATUS = 'CANCELLED'
    WHERE APPLICATION_ID = :NEW.APPLICATION_ID
      AND PAYMENT_STATUS = 'PENDING';
END;
/