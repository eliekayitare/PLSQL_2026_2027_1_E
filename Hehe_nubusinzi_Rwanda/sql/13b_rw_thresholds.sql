-- Run with F5 as HEHE_RW_PROJECT.
SET SERVEROUTPUT ON
SET VERIFY OFF
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
BEGIN
    IF USER <> 'HEHE_RW' THEN
        RAISE_APPLICATION_ERROR(-20001, 'Connect as HEHE_RW.');
    END IF;
END;
/
ACCEPT admin_pw CHAR PROMPT 'Current admin password: ' HIDE
DECLARE
BEGIN
    pkg_rw_security.login('admin', '&admin_pw');
    pkg_rw_security.check_role('ADMIN');
    v_user := pkg_rw_security.current_user_id;

    -- Demonstration thresholds, not official health limits.
    INSERT INTO thresholds (threshold_name, threshold_value, updated_by)
    VALUES ('DISTRICT_PREVALENCE', 30, v_user);

    INSERT INTO thresholds (threshold_name, threshold_value, updated_by)
    VALUES ('NATIONAL_CONSUMPTION', 4, v_user);

    pkg_rw_security.logout;
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Two thresholds created.');
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        pkg_rw_security.logout;
        RAISE;
END;
/
UNDEFINE admin_pw
SELECT threshold_name, threshold_value FROM thresholds ORDER BY threshold_name;
