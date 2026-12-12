
CREATE OR REPLACE PROCEDURE PR_MARK_ITEM_RETURNED (
    p_claim_id   IN NUMBER,
    p_officer_id IN NUMBER
)
AS
    v_status       VARCHAR2(20);
    v_found_report NUMBER;
    v_lost_report  NUMBER;
    v_authorized   NUMBER;
    v_count        NUMBER;

    -- Custom exception: the claim has not been approved.
    e_claim_not_approved EXCEPTION;
BEGIN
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
            -20143,
            'Only an active Security Officer or Administrator can mark an item returned.'
        );
    END IF;

    SELECT CLAIM_STATUS, FOUND_REPORT_ID
    INTO v_status, v_found_report
    FROM CLAIMS
    WHERE CLAIM_ID = p_claim_id;

    IF v_status <> 'APPROVED' THEN
        RAISE e_claim_not_approved;
    END IF;

    SELECT COUNT(*)
    INTO v_count
    FROM HANDOVERS
    WHERE CLAIM_ID = p_claim_id;

    IF v_count = 0 THEN
        RAISE_APPLICATION_ERROR(
            -20141,
            'A recorded handover is required.'
        );
    END IF;

    SELECT MIN(LOST_REPORT_ID)
    INTO v_lost_report
    FROM MATCHES
    WHERE FOUND_REPORT_ID = v_found_report
      AND MATCH_STATUS = 'CONFIRMED';

    IF v_lost_report IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20142,
            'No confirmed lost report is linked to this found report.'
        );
    END IF;

    FB_SUPPORT_PKG.SET_CURRENT_USER(p_officer_id);

    UPDATE REPORTS
    SET REPORT_STATUS = 'RETURNED'
    WHERE REPORT_ID IN (v_found_report, v_lost_report);

    FB_SUPPORT_PKG.LOG_ACTION(
        p_officer_id,
        'ITEM_RETURNED',
        'CLAIMS',
        p_claim_id,
        'APPROVED',
        'RETURNED',
        'Item handover completed.'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Item successfully marked as returned.'
    );

EXCEPTION
    WHEN e_claim_not_approved THEN
        RAISE_APPLICATION_ERROR(
            -20140,
            'Only approved claims can be marked returned.'
        );

    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(
            -20144,
            'Claim or related record was not found.'
        );
END;
/
