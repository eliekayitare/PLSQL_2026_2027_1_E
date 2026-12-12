
CREATE OR REPLACE TRIGGER TRG_HANDOVER_AUTHORIZATION
BEFORE INSERT ON HANDOVERS
FOR EACH ROW
DECLARE
    v_claim_status CLAIMS.CLAIM_STATUS%TYPE;
    v_authorized   NUMBER;
BEGIN
    -- Rule 1: The claim must already be approved.
    SELECT CLAIM_STATUS
    INTO v_claim_status
    FROM CLAIMS
    WHERE CLAIM_ID = :NEW.CLAIM_ID;

    IF v_claim_status <> 'APPROVED' THEN
        RAISE_APPLICATION_ERROR(
            -20040,
            'Handover rejected: the claim must be approved first.'
        );
    END IF;

    -- Rule 2: Only an active Security Officer or Administrator
    -- may record the handover.
    SELECT COUNT(*)
    INTO v_authorized
    FROM USERS U
    JOIN USER_ROLES UR ON UR.USER_ID = U.USER_ID
    JOIN ROLES R ON R.ROLE_ID = UR.ROLE_ID
    WHERE U.USER_ID = :NEW.HANDED_OVER_BY
      AND U.ACCOUNT_STATUS = 'ACTIVE'
      AND R.ROLE_NAME IN ('SECURITY_OFFICER', 'ADMIN');

    IF v_authorized = 0 THEN
        RAISE_APPLICATION_ERROR(
            -20041,
            'Handover rejected: only an active Security Officer or Administrator may hand over an item.'
        );
    END IF;

    -- Rule 3: The existing table constraint ensures
    -- the handover officer and receiver are different.
END;
/
