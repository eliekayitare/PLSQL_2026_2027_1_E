-- =====================================================================
-- 03_security_rules.sql
--   PKG_RULES    : every rule threshold in ONE place (change a number,
--                  recompile, and the whole system behaves differently)
--   PKG_SECURITY : the access check that EVERY action calls first
--                  (unknown user, inactive account, role not allowed)
--
-- Error codes used (ORA-20xxx):
--   -20001 account inactive      -20002 role not allowed
--   -20003 Oracle login has no unique application account
--   -20004 supplied user ID does not match the authenticated account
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
  e_identity_mismatch EXCEPTION; PRAGMA EXCEPTION_INIT(e_identity_mismatch, -20004);

  -- Call this FIRST in every action. Stops with a clear error if not allowed.
  PROCEDURE check_access (p_user_id IN NUMBER, p_action IN VARCHAR2);

  -- Who is acting right now (set by check_access); triggers use these for the history.
  FUNCTION current_user_id  RETURN NUMBER;
  FUNCTION current_username RETURN VARCHAR2;

  -- Every action calls this when it finishes, so a later direct SQL change
  -- is never wrongly recorded under the last application user.
  PROCEDURE clear_context;
END pkg_security;
/

CREATE OR REPLACE PACKAGE BODY pkg_security AS
  g_user_id  NUMBER;
  g_username VARCHAR2(50);

  PROCEDURE check_access (p_user_id IN NUMBER, p_action IN VARCHAR2) IS
    v_session_user VARCHAR2(128) := SYS_CONTEXT('USERENV', 'SESSION_USER');
    v_user_id  app_users.user_id%TYPE;
    v_username app_users.username%TYPE;
    v_active   app_users.is_active%TYPE;
    v_role     roles.role_name%TYPE;
    v_allowed  NUMBER;
  BEGIN
    g_user_id  := NULL;
    g_username := NULL;

    BEGIN
      SELECT u.user_id, u.username, u.is_active, r.role_name,
             CASE WHEN EXISTS (
               SELECT 1 FROM role_permissions rp
                WHERE rp.role_id = u.role_id AND rp.action_code = p_action
             ) THEN 1 ELSE 0 END
        INTO v_user_id, v_username, v_active, v_role, v_allowed
        FROM app_users u
        JOIN roles r ON r.role_id = u.role_id
       -- Provision individual, unquoted Oracle accounts as SLLPAS_<app_username>.
       -- Compare the exact Oracle login even if the session uses a linguistic collation.
       WHERE UTL_RAW.CAST_TO_RAW('SLLPAS_' || UPPER(u.username)) =
             UTL_RAW.CAST_TO_RAW(v_session_user);
    EXCEPTION
      WHEN NO_DATA_FOUND OR TOO_MANY_ROWS THEN
        RAISE_APPLICATION_ERROR(-20003,
          'Your Oracle login must be linked to exactly one application account.');
    END;

    IF NVL(v_active, 'N') <> 'Y' THEN
      RAISE_APPLICATION_ERROR(-20001, 'Your account is inactive. Contact the admin.');
    END IF;

    IF p_user_id IS NULL OR p_user_id <> v_user_id THEN
      RAISE_APPLICATION_ERROR(-20004, 'The supplied user ID does not match your Oracle login.');
    END IF;

    IF v_allowed = 0 THEN
      RAISE_APPLICATION_ERROR(-20002, 'Role ' || v_role || ' cannot ' || p_action || '.');
    END IF;

    g_user_id  := v_user_id;
    g_username := v_username;
  END check_access;

  FUNCTION current_user_id  RETURN NUMBER   IS BEGIN RETURN g_user_id;  END;
  FUNCTION current_username RETURN VARCHAR2 IS BEGIN RETURN NVL(g_username, SYS_CONTEXT('USERENV', 'SESSION_USER')); END;

  PROCEDURE clear_context IS
  BEGIN
    g_user_id  := NULL;
    g_username := NULL;
  END clear_context;
END pkg_security;
/
SHOW ERRORS

-- Use separate restricted Oracle connections when testing the role checks.
-- The SLLPAS schema-owner login has no application identity.

-- Audit writes are callable only from these same-schema packages and triggers.
CREATE OR REPLACE PACKAGE pkg_audit AUTHID DEFINER
  ACCESSIBLE BY (PACKAGE pkg_load, PACKAGE pkg_claims, PACKAGE pkg_analytics,
                 TRIGGER trg_claims_audit, TRIGGER trg_users_audit) AS
  PROCEDURE log_action (p_action    IN VARCHAR2,
                        p_table     IN VARCHAR2,
                        p_record_id IN VARCHAR2,
                        p_column    IN VARCHAR2 DEFAULT NULL,
                        p_old       IN VARCHAR2 DEFAULT NULL,
                        p_new       IN VARCHAR2 DEFAULT NULL,
                        p_reason    IN VARCHAR2 DEFAULT NULL);
END pkg_audit;
/
SHOW ERRORS

CREATE OR REPLACE PACKAGE BODY pkg_audit AS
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
    VALUES (pkg_security.current_username, SYS_CONTEXT('USERENV', 'SESSION_USER'), p_action, p_table, p_record_id,
            p_column, SUBSTR(p_old,1,400), SUBSTR(p_new,1,400), SUBSTR(p_reason,1,400));
  END log_action;
END pkg_audit;
/
SHOW ERRORS
