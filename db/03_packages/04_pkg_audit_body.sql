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

  PROCEDURE log_change (p_action    VARCHAR2,
                        p_table     VARCHAR2,
                        p_key       VARCHAR2,
                        p_old_value VARCHAR2,
                        p_new_value VARCHAR2) IS
  BEGIN                               -- no PRAGMA, no COMMIT: part of the caller's transaction
    INSERT INTO audit_log (username, action, table_name, record_key, old_value, new_value)
    VALUES (SUBSTR(NVL(pkg_security.current_username, SYS_CONTEXT('USERENV', 'SESSION_USER')), 1, 30),
            SUBSTR(p_action, 1, 30), SUBSTR(p_table, 1, 30), SUBSTR(p_key, 1, 60),
            SUBSTR(p_old_value, 1, 4000), SUBSTR(p_new_value, 1, 4000));
  END log_change;

  FUNCTION differs (p_before VARCHAR2, p_after VARCHAR2) RETURN BOOLEAN IS
  BEGIN
    RETURN p_before <> p_after
        OR (p_before IS NULL AND p_after IS NOT NULL)
        OR (p_before IS NOT NULL AND p_after IS NULL);
  END differs;

  PROCEDURE add_diff (p_old    IN OUT NOCOPY VARCHAR2,
                      p_new    IN OUT NOCOPY VARCHAR2,
                      p_column VARCHAR2,
                      p_before VARCHAR2,
                      p_after  VARCHAR2) IS
  BEGIN
    IF differs(p_before, p_after) THEN
      p_old := SUBSTR(p_old || p_column || '=' || NVL(p_before, '(null)') || '; ', 1, 4000);
      p_new := SUBSTR(p_new || p_column || '=' || NVL(p_after,  '(null)') || '; ', 1, 4000);
    END IF;
  END add_diff;

END pkg_audit;
/
SHOW ERRORS PACKAGE BODY pkg_audit
