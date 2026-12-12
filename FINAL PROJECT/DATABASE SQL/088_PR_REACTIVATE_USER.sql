
CREATE OR REPLACE PROCEDURE PR_REACTIVATE_USER (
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
            -20170,
            'Only an active Administrator can reactivate accounts.'
        );
    END IF;

    -- Prevent self-reactivation
    IF p_admin_id = p_user_id THEN
        RAISE_APPLICATION_ERROR(
            -20171,
            'An Administrator cannot reactivate their own account.'
        );
    END IF;

    -- Check target user
    SELECT ACCOUNT_STATUS
    INTO v_user_status
    FROM USERS
    WHERE USER_ID = p_user_id;

    IF v_user_status <> 'SUSPENDED' THEN
        RAISE_APPLICATION_ERROR(
            -20172,
            'Only a suspended user account can be reactivated.'
        );
    END IF;

    -- Set administrator for audit logging
    FB_SUPPORT_PKG.SET_CURRENT_USER(p_admin_id);

    UPDATE USERS
    SET ACCOUNT_STATUS = 'ACTIVE'
    WHERE USER_ID = p_user_id;

    FB_SUPPORT_PKG.LOG_ACTION(
        p_admin_id,
        'USER_REACTIVATED',
        'USERS',
        p_user_id,
        'SUSPENDED',
        'ACTIVE',
        'User account reactivated by Administrator.'
    );

    DBMS_OUTPUT.PUT_LINE(
        'User account successfully reactivated. User ID: ' || p_user_id
    );

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(
            -20173,
            'The specified user does not exist.'
        );
END;
/
