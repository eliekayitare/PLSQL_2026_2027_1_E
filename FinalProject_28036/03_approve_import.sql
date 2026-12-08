-- INSY 8311 Final Project | ISIMBI KABERA Ghislaine | 28036
-- Run as SOCIAL_28036 in XEPDB1.

INSERT INTO app_users (oracle_username, role_code, active_flag)
VALUES ('SOCIAL_28036', 'ADMIN', 'Y');

COMMIT;

CREATE OR REPLACE PROCEDURE approve_import (
    p_batch_id IN NUMBER
)
AS
    v_username VARCHAR2(128) := SYS_CONTEXT('USERENV', 'SESSION_USER');
    v_user_id  app_users.user_id%TYPE;
    v_role     app_users.role_code%TYPE;
    v_active   app_users.active_flag%TYPE;
BEGIN
    SELECT user_id, role_code, active_flag
    INTO v_user_id, v_role, v_active
    FROM app_users
    WHERE oracle_username = v_username;

    IF v_active = 'N' THEN
        RAISE_APPLICATION_ERROR(-20010, 'Your account is inactive.');
    END IF;

    IF v_role <> 'ADMIN' THEN
        RAISE_APPLICATION_ERROR(-20011, 'Only administrators can approve imports.');
    END IF;

    UPDATE import_batches
    SET batch_status = 'APPROVED',
        approved_by = v_user_id
    WHERE batch_id = p_batch_id
      AND batch_status = 'PENDING';

    IF SQL%ROWCOUNT = 0 THEN
        RAISE_APPLICATION_ERROR(-20012, 'Batch does not exist or is no longer pending.');
    END IF;

    INSERT INTO audit_log (
        actor_username, action_name, record_reference, change_details
    ) VALUES (
        v_username, 'APPROVE_IMPORT', 'Batch ' || p_batch_id,
        'Status changed from PENDING to APPROVED.'
    );
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20013, 'Your Oracle login is not registered.');
END;
/

SHOW ERRORS PROCEDURE approve_import