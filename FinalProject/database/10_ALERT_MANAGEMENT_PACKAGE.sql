
-- ============================================================
-- NTAIMS ALERT MANAGEMENT PACKAGE
-- Purpose:
-- 1. Mark an alert as a false positive.
-- 2. Escalate an alert for further investigation.
-- ============================================================

CREATE OR REPLACE PACKAGE NTAIMS_ALERT_MGMT_PKG AS

    PROCEDURE MARK_FALSE_POSITIVE(
        P_ALERT_ID IN NUMBER,
        P_USER_ID  IN NUMBER
    );

    PROCEDURE ESCALATE_ALERT(
        P_ALERT_ID IN NUMBER,
        P_USER_ID  IN NUMBER
    );

END NTAIMS_ALERT_MGMT_PKG;
/

CREATE OR REPLACE PACKAGE BODY NTAIMS_ALERT_MGMT_PKG AS

    PROCEDURE MARK_FALSE_POSITIVE(
        P_ALERT_ID IN NUMBER,
        P_USER_ID  IN NUMBER
    ) IS
        V_CURRENT_STATUS ALERTS.ALERT_STATUS%TYPE;
    BEGIN
        NTAIMS_USER_SECURITY_PKG.CHECK_USER_ROLE(
            P_USER_ID,
            'SECURITY_ANALYST'
        );

        SELECT ALERT_STATUS
        INTO V_CURRENT_STATUS
        FROM ALERTS
        WHERE ALERT_ID = P_ALERT_ID
        FOR UPDATE;

        IF V_CURRENT_STATUS IN ('FALSE_POSITIVE', 'RESOLVED') THEN
            RAISE_APPLICATION_ERROR(
                -20011,
                'This alert cannot be marked as a false positive.'
            );
        END IF;

        UPDATE ALERTS
        SET ALERT_STATUS = 'FALSE_POSITIVE'
        WHERE ALERT_ID = P_ALERT_ID;

        COMMIT;

        DBMS_OUTPUT.PUT_LINE(
            'Alert successfully marked as FALSE_POSITIVE.'
        );

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20012, 'Alert not found.');
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END MARK_FALSE_POSITIVE;


    PROCEDURE ESCALATE_ALERT(
        P_ALERT_ID IN NUMBER,
        P_USER_ID  IN NUMBER
    ) IS
        V_CURRENT_STATUS ALERTS.ALERT_STATUS%TYPE;
    BEGIN
        NTAIMS_USER_SECURITY_PKG.CHECK_USER_ROLE(
            P_USER_ID,
            'SECURITY_ANALYST'
        );

        SELECT ALERT_STATUS
        INTO V_CURRENT_STATUS
        FROM ALERTS
        WHERE ALERT_ID = P_ALERT_ID
        FOR UPDATE;

        IF V_CURRENT_STATUS IN ('FALSE_POSITIVE', 'RESOLVED') THEN
            RAISE_APPLICATION_ERROR(
                -20013,
                'This alert cannot be escalated.'
            );
        END IF;

        UPDATE ALERTS
        SET ALERT_STATUS = 'ESCALATED'
        WHERE ALERT_ID = P_ALERT_ID;

        COMMIT;

        DBMS_OUTPUT.PUT_LINE(
            'Alert successfully escalated.'
        );

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20014, 'Alert not found.');
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END ESCALATE_ALERT;

END NTAIMS_ALERT_MGMT_PKG;
/
