
CREATE OR REPLACE PROCEDURE PR_RECORD_HANDOVER (
    p_claim_id       IN NUMBER,
    p_officer_id     IN NUMBER,
    p_receiver_id    IN NUMBER,
    p_handover_notes IN VARCHAR2 DEFAULT NULL,
    p_reference      IN VARCHAR2 DEFAULT NULL,
    p_handover_id    OUT NUMBER
)
AS
    v_authorized NUMBER;
    v_status     VARCHAR2(20);
BEGIN
    -- Officer and receiver must be different
    IF p_officer_id = p_receiver_id THEN
        RAISE_APPLICATION_ERROR(
            -20130,
            'Officer and receiver must be different.'
        );
    END IF;

    -- Verify officer authorization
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
            -20131,
            'Only an active Security Officer or Administrator can record handovers.'
        );
    END IF;

    -- Verify that the claim is approved
    SELECT CLAIM_STATUS
    INTO v_status
    FROM CLAIMS
    WHERE CLAIM_ID = p_claim_id;

    IF v_status <> 'APPROVED' THEN
        RAISE_APPLICATION_ERROR(
            -20132,
            'Only approved claims can be handed over.'
        );
    END IF;

    -- Record the handover
    INSERT INTO HANDOVERS (
        CLAIM_ID,
        HANDED_OVER_BY,
        RECEIVED_BY,
        HANDOVER_NOTES,
        CONFIRMATION_REFERENCE
    )
    VALUES (
        p_claim_id,
        p_officer_id,
        p_receiver_id,
        p_handover_notes,
        p_reference
    )
    RETURNING HANDOVER_ID INTO p_handover_id;

    -- TRG_HANDOVER_AUDIT automatically records the action

    DBMS_OUTPUT.PUT_LINE(
        'Handover recorded successfully. ID: ' || p_handover_id
    );

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(
            -20133,
            'The specified claim does not exist.'
        );
END;
/
