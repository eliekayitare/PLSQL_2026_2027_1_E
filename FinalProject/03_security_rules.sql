-- =====================================================================
-- 03_security_rules.sql
--   PKG_RULES    : every rule threshold in ONE place (change a number,
--                  recompile, and the whole system behaves differently)
--   PKG_SECURITY : the access check that EVERY action calls first
--                  (unknown user, inactive account, role not allowed)
--
-- Error codes used (ORA-20xxx):
--   -20001 account inactive      -20002 role not allowed
--   -20003 user does not exist
-- AUTHOR: Benitha SINGIZWA || ID: 27908
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

CREATE OR REPLACE PACKAGE pkg_rules AS
  c_max_claim_amount      CONSTANT NUMBER := 50000;  -- R3: highest allowed claim (USD)
  c_filing_window_days    CONSTANT NUMBER := 730;    -- R2: days after incident a claim may be filed
  c_manager_approval_limit CONSTANT NUMBER := 1000;  -- R5: settlements above this need a manager (USD)
  c_max_open_per_officer  CONSTANT NUMBER := 50;     -- R8: open claims one officer may hold
  c_hotspot_percent       CONSTANT NUMBER := 150;    -- alert when 30-day claims exceed this % of the airport's average
END pkg_rules;
/
SHOW ERRORS

CREATE OR REPLACE PACKAGE pkg_security AS
  e_inactive      EXCEPTION;  PRAGMA EXCEPTION_INIT(e_inactive,      -20001);
  e_role_denied   EXCEPTION;  PRAGMA EXCEPTION_INIT(e_role_denied,   -20002);
  e_unknown_user  EXCEPTION;  PRAGMA EXCEPTION_INIT(e_unknown_user,  -20003);

  -- Call this FIRST in every action. Stops with a clear error if not allowed.
  PROCEDURE check_access (p_user_id IN NUMBER, p_action IN VARCHAR2);

  -- Who is acting right now (set by check_access); triggers use these for the history.
  FUNCTION current_user_id  RETURN NUMBER;
  FUNCTION current_username RETURN VARCHAR2;

  -- Every action calls this when it finishes, so a later direct SQL change
  -- is never wrongly recorded under the last application user.
  PROCEDURE clear_context;

  -- Writes one row to AUDIT_LOG (who = application user, what, when).
  PROCEDURE log_action (p_action    IN VARCHAR2,
                        p_table     IN VARCHAR2,
                        p_record_id IN VARCHAR2,
                        p_column    IN VARCHAR2 DEFAULT NULL,
                        p_old       IN VARCHAR2 DEFAULT NULL,
                        p_new       IN VARCHAR2 DEFAULT NULL,
                        p_reason    IN VARCHAR2 DEFAULT NULL);
END pkg_security;
/

CREATE OR REPLACE PACKAGE BODY pkg_security AS
  g_user_id  NUMBER;
  g_username VARCHAR2(50);

  PROCEDURE check_access (p_user_id IN NUMBER, p_action IN VARCHAR2) IS
    v_username app_users.username%TYPE;
    v_active   app_users.is_active%TYPE;
    v_role     roles.role_name%TYPE;
    v_allowed  NUMBER;
  BEGIN
    g_user_id  := NULL;
    g_username := NULL;

    BEGIN
      SELECT u.username, u.is_active, r.role_name
        INTO v_username, v_active, v_role
        FROM app_users u
        JOIN roles r ON r.role_id = u.role_id
       WHERE u.user_id = p_user_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20003,
          'User ' || NVL(TO_CHAR(p_user_id), '(none)') || ' does not exist.');
    END;

    IF v_active <> 'Y' THEN
      RAISE_APPLICATION_ERROR(-20001, 'Your account is inactive. Contact the admin.');
    END IF;

    SELECT COUNT(*)
      INTO v_allowed
      FROM role_permissions rp
      JOIN app_users u ON u.role_id = rp.role_id
     WHERE u.user_id = p_user_id
       AND rp.action_code = p_action;

    IF v_allowed = 0 THEN
      RAISE_APPLICATION_ERROR(-20002, 'Role ' || v_role || ' cannot ' || p_action || '.');
    END IF;

    g_user_id  := p_user_id;
    g_username := v_username;
  END check_access;

  FUNCTION current_user_id  RETURN NUMBER   IS BEGIN RETURN g_user_id;  END;
  FUNCTION current_username RETURN VARCHAR2 IS BEGIN RETURN NVL(g_username, USER); END;

  PROCEDURE clear_context IS
  BEGIN
    g_user_id  := NULL;
    g_username := NULL;
  END clear_context;

  PROCEDURE log_action (p_action    IN VARCHAR2,
                        p_table     IN VARCHAR2,
                        p_record_id IN VARCHAR2,
                        p_column    IN VARCHAR2 DEFAULT NULL,
                        p_old       IN VARCHAR2 DEFAULT NULL,
                        p_new       IN VARCHAR2 DEFAULT NULL,
                        p_reason    IN VARCHAR2 DEFAULT NULL) IS
  BEGIN
    INSERT INTO audit_log (changed_by, db_user, action_type, table_name, record_id,
                           column_name, old_value, new_value, reason)
    VALUES (NVL(g_username, USER), USER, p_action, p_table, p_record_id,
            p_column, SUBSTR(p_old,1,400), SUBSTR(p_new,1,400), SUBSTR(p_reason,1,400));
  END log_action;
END pkg_security;
/
SHOW ERRORS

-- Quick self-test (run after the packages compile):
-- EXEC pkg_security.check_access(1, 'LOAD_DATA');   -- admin: OK, prints nothing
--  EXEC pkg_security.check_access(5, 'LOAD_DATA');   -- passenger: ORA-20002 Role PASSENGER cannot LOAD_DATA.
-- EXEC pkg_security.check_access(7, 'DECIDE_CLAIM');-- inactive officer: ORA-20001 Your account is inactive.
