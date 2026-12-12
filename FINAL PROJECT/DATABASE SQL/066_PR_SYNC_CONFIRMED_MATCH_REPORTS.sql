CREATE OR REPLACE PROCEDURE PR_SYNC_CONFIRMED_MATCH_REPORTS (
    p_officer_id IN NUMBER
)
AS
    TYPE t_report_ids IS TABLE OF REPORTS.REPORT_ID%TYPE;

    v_report_ids t_report_ids;
    v_authorized NUMBER;
    v_updated    NUMBER := 0;

BEGIN
    -- Check that the officer is authorized
    IF p_officer_id IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20150,
            'Officer ID is required.'
        );
    END IF;

    SELECT COUNT(*)
    INTO v_authorized
    FROM USERS U
    JOIN USER_ROLES UR ON UR.USER_ID = U.USER_ID
    JOIN ROLES R ON R.ROLE_ID = UR.ROLE_ID
    WHERE U.USER_ID = p_officer_id
      AND U.ACCOUNT_STATUS = 'ACTIVE'
      AND R.ROLE_NAME IN ('SECURITY_OFFICER', 'ADMIN');

    IF v_authorized = 0 THEN
        RAISE_APPLICATION_ERROR(
            -20151,
            'Only an active Security Officer or Administrator can synchronize reports.'
        );
    END IF;

    -- Set the officer responsible for audit logging
    FB_SUPPORT_PKG.SET_CURRENT_USER(p_officer_id);

    -- Collect all OPEN reports linked to confirmed matches
    SELECT DISTINCT REPORT_ID
    BULK COLLECT INTO v_report_ids
    FROM (
        SELECT M.LOST_REPORT_ID AS REPORT_ID
        FROM MATCHES M
        WHERE M.MATCH_STATUS = 'CONFIRMED'

        UNION

        SELECT M.FOUND_REPORT_ID AS REPORT_ID
        FROM MATCHES M
        WHERE M.MATCH_STATUS = 'CONFIRMED'
    )
    WHERE REPORT_ID IN (
        SELECT REPORT_ID
        FROM REPORTS
        WHERE REPORT_STATUS = 'OPEN'
    );

    -- Update all collected reports
    IF v_report_ids.COUNT > 0 THEN

        FORALL i IN 1..v_report_ids.COUNT
            UPDATE REPORTS
            SET REPORT_STATUS = 'MATCHED'
            WHERE REPORT_ID = v_report_ids(i)
              AND REPORT_STATUS = 'OPEN';

        v_updated := SQL%ROWCOUNT;

    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Reports successfully synchronized: ' || v_updated
    );

END;
/