CREATE OR REPLACE TRIGGER TRG_MATCH_AUTHORIZATION
BEFORE UPDATE OF MATCH_STATUS, REVIEWED_BY, REVIEWED_AT
ON MATCHES
FOR EACH ROW
DECLARE
    v_authorized NUMBER;
BEGIN
    IF :OLD.MATCH_STATUS IN ('CONFIRMED', 'REJECTED') THEN
        IF :NEW.MATCH_STATUS <> :OLD.MATCH_STATUS
           OR NVL(:NEW.REVIEWED_BY, -1) <> NVL(:OLD.REVIEWED_BY, -1)
           OR NVL(:NEW.REVIEWED_AT, TIMESTAMP '1900-01-01 00:00:00')
              <> NVL(:OLD.REVIEWED_AT, TIMESTAMP '1900-01-01 00:00:00')
        THEN
            RAISE_APPLICATION_ERROR(-20054,
                'Reviewed match details cannot be changed.');
        END IF;
        RETURN;
    END IF;

    IF :NEW.MATCH_STATUS = :OLD.MATCH_STATUS THEN
        IF NVL(:NEW.REVIEWED_BY, -1) <> NVL(:OLD.REVIEWED_BY, -1)
           OR NVL(:NEW.REVIEWED_AT, TIMESTAMP '1900-01-01 00:00:00')
              <> NVL(:OLD.REVIEWED_AT, TIMESTAMP '1900-01-01 00:00:00')
        THEN
            RAISE_APPLICATION_ERROR(-20055,
                'Review details can only be set during authorized review.');
        END IF;
        RETURN;
    END IF;

    IF :OLD.MATCH_STATUS <> 'PENDING'
       OR :NEW.MATCH_STATUS NOT IN ('CONFIRMED', 'REJECTED') THEN
        RAISE_APPLICATION_ERROR(-20050,
            'Only pending matches can be confirmed or rejected.');
    END IF;

    IF :NEW.REVIEWED_BY IS NULL THEN
        RAISE_APPLICATION_ERROR(-20052,
            'A reviewer is required.');
    END IF;

    SELECT COUNT(*) INTO v_authorized
    FROM USERS U
    JOIN USER_ROLES UR ON UR.USER_ID = U.USER_ID
    JOIN ROLES R ON R.ROLE_ID = UR.ROLE_ID
    WHERE U.USER_ID = :NEW.REVIEWED_BY
      AND U.ACCOUNT_STATUS = 'ACTIVE'
      AND R.ROLE_NAME IN ('SECURITY_OFFICER', 'ADMIN');

    IF v_authorized = 0 THEN
        RAISE_APPLICATION_ERROR(-20053,
            'Only an active Security Officer or Administrator may review matches.');
    END IF;

    :NEW.REVIEWED_AT := SYSTIMESTAMP;
END;
/