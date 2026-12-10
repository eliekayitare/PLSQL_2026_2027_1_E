-- =====================================================================
-- AeroState: 12_audit_pkg.sql   (run as AEROSTATE, after 05 and 11)
-- AEROSTATE_AUDIT: one procedure every trigger/procedure calls to write
-- a history row: who (application user), what, and when.
-- =====================================================================
CREATE OR REPLACE PACKAGE aerostate_audit AS
  PROCEDURE log_action (p_table  IN VARCHAR2,
                        p_action IN VARCHAR2,
                        p_key    IN VARCHAR2,
                        p_old    IN VARCHAR2 DEFAULT NULL,
                        p_new    IN VARCHAR2 DEFAULT NULL);
END aerostate_audit;
/

CREATE OR REPLACE PACKAGE BODY aerostate_audit AS
  PROCEDURE log_action (p_table  IN VARCHAR2,
                        p_action IN VARCHAR2,
                        p_key    IN VARCHAR2,
                        p_old    IN VARCHAR2 DEFAULT NULL,
                        p_new    IN VARCHAR2 DEFAULT NULL) IS
  BEGIN
    INSERT INTO audit_log (table_name, action, record_key, old_value, new_value, changed_by)
    VALUES (p_table, p_action, p_key,
            SUBSTR(p_old, 1, 1000), SUBSTR(p_new, 1, 1000),
            aerostate_security.current_app_user);
  END log_action;
END aerostate_audit;
/
SHOW ERRORS
