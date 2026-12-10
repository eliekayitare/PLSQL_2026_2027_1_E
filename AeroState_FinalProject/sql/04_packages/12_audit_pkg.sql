-- =====================================================================
-- AeroState: 12_audit_pkg.sql
-- AEROSTATE_AUDIT: one procedure every trigger/procedure calls to write
-- a history row: who (application user), what, and when.
-- =====================================================================
-- Requirement 6 (history): who did it, what changed and when. 'When' is filled
-- by the table default (SYSTIMESTAMP); 'who' comes from the security package.
CREATE OR REPLACE PACKAGE aerostate_audit AS
  -- p_table = table changed, p_action = INSERT/UPDATE/DELETE/CLOSE_ALERT...,
  -- p_key = id of the row, p_old / p_new = value before and after (optional)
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
    -- No COMMIT here: the history row is saved or undone together with the
    -- action it describes. SUBSTR keeps the text inside the column size.
    INSERT INTO audit_log (table_name, action, record_key, old_value, new_value, changed_by)
    VALUES (p_table, p_action, p_key,
            SUBSTR(p_old, 1, 1000), SUBSTR(p_new, 1, 1000),
            aerostate_security.current_app_user);
  END log_action;
END aerostate_audit;
/
SHOW ERRORS
