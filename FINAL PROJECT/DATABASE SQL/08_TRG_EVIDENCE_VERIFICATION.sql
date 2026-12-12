CREATE OR REPLACE TRIGGER TRG_EVIDENCE_VERIFICATION
BEFORE UPDATE OF VERIFIED_BY, VERIFIED_AT ON EVIDENCE
FOR EACH ROW
DECLARE
    v_authorized NUMBER;
BEGIN
    -- Prevent changing verification details after verification.
    IF :OLD.VERIFIED_BY IS NOT NULL THEN
        IF NVL(:NEW.VERIFIED_BY, -1) <> :OLD.VERIFIED_BY
           OR NVL(:NEW.VERIFIED_AT, TIMESTAMP '1900-01-01 00:00:00')
              <> NVL(:OLD.VERIFIED_AT, TIMESTAMP '1900-01-01 00:00:00')
        THEN
            RAISE_APPLICATION_ERROR(
                -20061,
                'Verified evidence cannot have its verification details changed.'
            );
        END IF;
    END IF;

    -- Validate the first verification.
    IF :NEW.VERIFIED_BY IS NOT NULL
       AND :OLD.VERIFIED_BY IS NULL
    THEN
        SELECT COUNT(*)
        INTO v_authorized
        FROM USERS U
        JOIN USER_ROLES UR ON UR.USER_ID = U.USER_ID
        JOIN ROLES R ON R.ROLE_ID = UR.ROLE_ID
        WHERE U.USER_ID = :NEW.VERIFIED_BY
          AND U.ACCOUNT_STATUS = 'ACTIVE'
          AND R.ROLE_NAME IN ('SECURITY_OFFICER', 'ADMIN');

        IF v_authorized = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20060,
                'Evidence verification rejected: only an active Security Officer or Administrator may verify evidence.'
            );
        END IF;

        :NEW.VERIFIED_AT := SYSTIMESTAMP;

        -- Audit the successful verification.
        FB_SUPPORT_PKG.LOG_ACTION(
            p_user_id => :NEW.VERIFIED_BY,
            p_action_type => 'EVIDENCE_VERIFIED',
            p_table_name => 'EVIDENCE',
            p_record_id => :OLD.EVIDENCE_ID,
            p_old_status => NULL,
            p_new_status => 'VERIFIED',
            p_action_details => 'Evidence verified by an authorized officer.'
        );
    END IF;

    -- A timestamp cannot exist without a verifier.
    IF :NEW.VERIFIED_BY IS NULL
       AND :NEW.VERIFIED_AT IS NOT NULL
    THEN
        RAISE_APPLICATION_ERROR(
            -20062,
            'A verification timestamp requires an authorized verifier.'
        );
    END IF;
END;
/