
CREATE OR REPLACE TRIGGER TRG_CLAIM_AUTHORIZATION
BEFORE UPDATE OF CLAIM_STATUS ON CLAIMS
FOR EACH ROW
DECLARE
    v_authorized       NUMBER;
    v_verified_evidence NUMBER;
BEGIN
    -- No action is needed if the status has not changed.
    IF :NEW.CLAIM_STATUS = :OLD.CLAIM_STATUS THEN
        RETURN;
    END IF;

    -- Only pending claims may be reviewed.
    IF :OLD.CLAIM_STATUS <> 'PENDING' THEN
        RAISE_APPLICATION_ERROR(
            -20010,
            'Only pending claims can be approved or rejected.'
        );
    END IF;

    -- Require an authorized reviewer.
    IF :NEW.CLAIM_STATUS IN ('APPROVED', 'REJECTED') THEN
        IF :NEW.REVIEWED_BY IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20011,
                'A reviewer must be assigned before reviewing a claim.'
            );
        END IF;

        SELECT COUNT(*)
        INTO v_authorized
        FROM USERS U
        JOIN USER_ROLES UR ON UR.USER_ID = U.USER_ID
        JOIN ROLES R ON R.ROLE_ID = UR.ROLE_ID
        WHERE U.USER_ID = :NEW.REVIEWED_BY
          AND U.ACCOUNT_STATUS = 'ACTIVE'
          AND R.ROLE_NAME IN ('SECURITY_OFFICER', 'ADMIN');

        IF v_authorized = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20012,
                'Only an active Security Officer or Administrator may review claims.'
            );
        END IF;

        -- Approval requires verified evidence.
        IF :NEW.CLAIM_STATUS = 'APPROVED' THEN
            SELECT COUNT(*)
            INTO v_verified_evidence
            FROM EVIDENCE
            WHERE CLAIM_ID = :OLD.CLAIM_ID
              AND VERIFIED_BY IS NOT NULL
              AND VERIFIED_AT IS NOT NULL;

            IF v_verified_evidence = 0 THEN
                RAISE_APPLICATION_ERROR(
                    -20014,
                    'Claim approval rejected: at least one piece of verified evidence is required.'
                );
            END IF;
        END IF;

        :NEW.REVIEWED_AT := SYSTIMESTAMP;

        -- Audit the successful claim status change.
        FB_SUPPORT_PKG.LOG_ACTION(
            p_user_id        => :NEW.REVIEWED_BY,
            p_action_type    => 'CLAIM_STATUS_CHANGED',
            p_table_name     => 'CLAIMS',
            p_record_id      => :OLD.CLAIM_ID,
            p_old_status     => :OLD.CLAIM_STATUS,
            p_new_status     => :NEW.CLAIM_STATUS,
            p_action_details => 'Claim reviewed by authorized officer.'
        );
    ELSE
        RAISE_APPLICATION_ERROR(
            -20013,
            'Invalid claim status transition.'
        );
    END IF;
END;
/
