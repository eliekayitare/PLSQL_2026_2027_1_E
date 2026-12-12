
CREATE OR REPLACE PROCEDURE PR_SUSPEND_USER (
    p_admin_id IN NUMBER,
    p_user_id  IN NUMBER
)
AS
    v_admin_count NUMBER;
    v_user_status VARCHAR2(20);
BEGIN
    -- Validate administrator
    SELECT COUNT(*)
    INTO v_admin_count
    FROM USERS U
    JOIN USER_ROLES UR ON UR.USER_ID = U.USER_ID
    JOIN ROLES R ON R.ROLE_ID = UR.ROLE_ID
    WHERE U.USER_ID = p_admin_id
      AND U.ACCOUNT_STATUS = 'ACTIVE'
      AND R.ROLE_NAME = 'ADMIN';

    IF v_admin_count = 0 THEN
        RAISE_APPLICATION_ERROR(
            -20160,
            'Only an active Administrator can suspend accounts.'
        );
    END IF;

    -- Prevent administrator from suspending themselves
    IF p_admin_id = p_user_id THEN
        RAISE_APPLICATION_ERROR(
            -20161,
            'An Administrator cannot suspend their own account.'
        );
    END IF;

    -- Check target user
    SELECT ACCOUNT_STATUS
    INTO v_user_status
    FROM USERS
    WHERE USER_ID = p_user_id;

    IF v_user_status <> 'ACTIVE' THEN
        RAISE_APPLICATION_ERROR(
            -20162,
            'Only an active user account can be suspended.'
        );
    END IF;

    -- Set administrator for audit logging
    FB_SUPPORT_PKG.SET_CURRENT_USER(p_admin_id);

    UPDATE USERS
    SET ACCOUNT_STATUS = 'SUSPENDED'
    WHERE USER_ID = p_user_id;

    FB_SUPPORT_PKG.LOG_ACTION(
        p_admin_id,
        'USER_SUSPENDED',
        'USERS',
        p_user_id,
        'ACTIVE',
        'SUSPENDED',
        'User account suspended by Administrator.'
    );

    DBMS_OUTPUT.PUT_LINE(
        'User account successfully suspended. User ID: ' || p_user_id
    );

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(
            -20163,
            'The specified user does not exist.'
        );
END;
/
