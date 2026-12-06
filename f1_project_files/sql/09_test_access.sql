SET SERVEROUTPUT ON
DECLARE
    PROCEDURE t (p_user IN VARCHAR2, p_action IN VARCHAR2) IS
    BEGIN
        pkg_security.check_access(p_user, p_action);
        DBMS_OUTPUT.PUT_LINE(RPAD(p_user, 14) || RPAD(p_action, 18) || 'ALLOWED');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE(RPAD(p_user, 14) || RPAD(p_action, 18) || SQLERRM);
    END t;
BEGIN
    t('insp_anna', 'LOG_INSPECTION');
    t('insp_anna', 'APPROVE_CERT');
    t('insp_paul', 'LOG_INSPECTION');
    t('team_ferrari', 'REPORT_BREAKDOWN');
    t('team_ferrari', 'UNLOCK_SEASON');
    t('fia_director', 'APPROVE_CERT');
    t('ghost_user', 'VIEW_DATA');
END;
/
