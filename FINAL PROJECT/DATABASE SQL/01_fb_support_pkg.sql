
-- ============================================================
-- FINDBACK RWANDA
-- File: 01_fb_support_pkg.sql
-- Purpose: Shared user context, audit logging and error handling
-- ============================================================

CREATE OR REPLACE PACKAGE FB_SUPPORT_PKG AS

    PROCEDURE SET_CURRENT_USER(
        p_user_id IN NUMBER
    );

    FUNCTION GET_CURRENT_USER
        RETURN NUMBER;

    PROCEDURE LOG_ACTION(
        p_user_id        IN NUMBER,
        p_action_type    IN VARCHAR2,
        p_table_name     IN VARCHAR2,
        p_record_id      IN NUMBER,
        p_old_status     IN VARCHAR2 DEFAULT NULL,
        p_new_status     IN VARCHAR2 DEFAULT NULL,
        p_action_details IN VARCHAR2 DEFAULT NULL
    );

    PROCEDURE RAISE_BUSINESS_ERROR(
        p_error_code IN NUMBER,
        p_message    IN VARCHAR2
    );

END FB_SUPPORT_PKG;
/

CREATE OR REPLACE PACKAGE BODY FB_SUPPORT_PKG AS

    g_current_user_id NUMBER := 5;

     PROCEDURE SET_CURRENT_USER(
        p_user_id IN NUMBER
    ) IS
        v_count NUMBER;
    BEGIN
        IF p_user_id IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20001,
                'User ID is required.'
            );
        END IF;

        SELECT COUNT(*)
        INTO v_count
        FROM USERS
        WHERE USER_ID = p_user_id
          AND ACCOUNT_STATUS = 'ACTIVE';

        IF v_count = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20002,
                'User does not exist or is not active.'
            );
        END IF;

        g_current_user_id := p_user_id;
    END SET_CURRENT_USER;


    FUNCTION GET_CURRENT_USER
        RETURN NUMBER
    IS
    BEGIN
        RETURN g_current_user_id;
    END GET_CURRENT_USER;


    PROCEDURE LOG_ACTION(
        p_user_id        IN NUMBER,
        p_action_type    IN VARCHAR2,
        p_table_name     IN VARCHAR2,
        p_record_id      IN NUMBER,
        p_old_status     IN VARCHAR2 DEFAULT NULL,
        p_new_status     IN VARCHAR2 DEFAULT NULL,
        p_action_details IN VARCHAR2 DEFAULT NULL
    ) IS
        v_user_id NUMBER;
    BEGIN
        v_user_id := NVL(
            p_user_id,
            g_current_user_id
        );

        IF v_user_id IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20003,
                'An audit user must be supplied.'
            );
        END IF;

        INSERT INTO AUDIT_LOGS (
            USER_ID,
            ACTION_TYPE,
            TABLE_NAME,
            RECORD_ID,
            OLD_STATUS,
            NEW_STATUS,
            ACTION_DETAILS,
            ACTION_TIMESTAMP
        )
        VALUES (
            v_user_id,
            p_action_type,
            p_table_name,
            p_record_id,
            p_old_status,
            p_new_status,
            p_action_details,
            SYSTIMESTAMP
        );

    END LOG_ACTION;


    PROCEDURE RAISE_BUSINESS_ERROR(
        p_error_code IN NUMBER,
        p_message    IN VARCHAR2
    ) IS
    BEGIN
        RAISE_APPLICATION_ERROR(
            p_error_code,
            p_message
        );
    END RAISE_BUSINESS_ERROR;

END FB_SUPPORT_PKG;
/
