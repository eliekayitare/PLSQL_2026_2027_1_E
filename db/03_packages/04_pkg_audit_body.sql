-- PKG_AUDIT (body)
CREATE OR REPLACE PACKAGE BODY pkg_audit AS

  PROCEDURE log_action (p_action    VARCHAR2,
                        p_table     VARCHAR2 DEFAULT NULL,
                        p_key       VARCHAR2 DEFAULT NULL,
                        p_old_value VARCHAR2 DEFAULT NULL,
                        p_new_value VARCHAR2 DEFAULT NULL) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
  BEGIN
    INSERT INTO audit_log (username, action, table_name, record_key, old_value, new_value)
    VALUES (SUBSTR(NVL(pkg_security.current_username, SYS_CONTEXT('USERENV', 'SESSION_USER')), 1, 30),
            SUBSTR(p_action, 1, 30), SUBSTR(p_table, 1, 30), SUBSTR(p_key, 1, 60),
            SUBSTR(p_old_value, 1, 4000), SUBSTR(p_new_value, 1, 4000));
    COMMIT;          -- an autonomous transaction must end itself
  END log_action;

END pkg_audit;
/
SHOW ERRORS PACKAGE BODY pkg_audit
