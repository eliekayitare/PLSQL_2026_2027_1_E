-- =====================================================================
-- Script  : 03_errors_security_rules.sql
-- Project : CineRate - movie rating and recommendation system
-- Student : BARAHIRA SHIMWA ORGAN   ID: 28993
-- Run as  : CINERATE on XEPDB1   (after 01 and 02)
-- Purpose : three packages used by everything else
--   pkg_errors   : the custom exceptions and their ORA-20xxx codes
--   pkg_security : role / active-account check (rule R3), session user,
--                  bulk-load switch used by the triggers
--   pkg_rules    : the business-rule numbers (change them here, once)
--                  and the functions that apply them
-- =====================================================================
SET DEFINE OFF
SET SERVEROUTPUT ON SIZE UNLIMITED

-- ===========================================================
-- PACKAGE pkg_errors : one named exception per business error
-- ===========================================================
CREATE OR REPLACE PACKAGE pkg_errors AS
  -- codes (used with RAISE_APPLICATION_ERROR)
  c_inactive_account CONSTANT PLS_INTEGER := -20001;
  c_role_denied      CONSTANT PLS_INTEGER := -20002;
  c_unknown_user     CONSTANT PLS_INTEGER := -20003;
  c_bad_rating       CONSTANT PLS_INTEGER := -20011;
  c_movie_not_found  CONSTANT PLS_INTEGER := -20012;
  c_movie_archived   CONSTANT PLS_INTEGER := -20013;
  c_movie_unreleased CONSTANT PLS_INTEGER := -20014;
  c_already_rated    CONSTANT PLS_INTEGER := -20015;
  c_edit_limit       CONSTANT PLS_INTEGER := -20016;
  c_rating_locked    CONSTANT PLS_INTEGER := -20017;
  c_rating_not_found CONSTANT PLS_INTEGER := -20018;
  c_not_pending      CONSTANT PLS_INTEGER := -20021;
  c_own_rating       CONSTANT PLS_INTEGER := -20022;
  c_bad_movie_data   CONSTANT PLS_INTEGER := -20031;
  c_movie_is_archived CONSTANT PLS_INTEGER := -20032;
  c_audit_immutable  CONSTANT PLS_INTEGER := -20051;
  c_bad_admin_action CONSTANT PLS_INTEGER := -20061;

  -- named exceptions (so a caller can write WHEN pkg_errors.e_bad_rating THEN ...)
  e_inactive_account EXCEPTION;  PRAGMA EXCEPTION_INIT(e_inactive_account, -20001);
  e_role_denied      EXCEPTION;  PRAGMA EXCEPTION_INIT(e_role_denied,      -20002);
  e_unknown_user     EXCEPTION;  PRAGMA EXCEPTION_INIT(e_unknown_user,     -20003);
  e_bad_rating       EXCEPTION;  PRAGMA EXCEPTION_INIT(e_bad_rating,       -20011);
  e_movie_not_found  EXCEPTION;  PRAGMA EXCEPTION_INIT(e_movie_not_found,  -20012);
  e_movie_archived   EXCEPTION;  PRAGMA EXCEPTION_INIT(e_movie_archived,   -20013);
  e_movie_unreleased EXCEPTION;  PRAGMA EXCEPTION_INIT(e_movie_unreleased, -20014);
  e_already_rated    EXCEPTION;  PRAGMA EXCEPTION_INIT(e_already_rated,    -20015);
  e_edit_limit       EXCEPTION;  PRAGMA EXCEPTION_INIT(e_edit_limit,       -20016);
  e_rating_locked    EXCEPTION;  PRAGMA EXCEPTION_INIT(e_rating_locked,    -20017);
  e_rating_not_found EXCEPTION;  PRAGMA EXCEPTION_INIT(e_rating_not_found, -20018);
  e_not_pending      EXCEPTION;  PRAGMA EXCEPTION_INIT(e_not_pending,      -20021);
  e_own_rating       EXCEPTION;  PRAGMA EXCEPTION_INIT(e_own_rating,       -20022);
  e_bad_movie_data   EXCEPTION;  PRAGMA EXCEPTION_INIT(e_bad_movie_data,   -20031);
  e_movie_is_archived EXCEPTION; PRAGMA EXCEPTION_INIT(e_movie_is_archived,-20032);
  e_audit_immutable  EXCEPTION;  PRAGMA EXCEPTION_INIT(e_audit_immutable,  -20051);
  e_bad_admin_action EXCEPTION;  PRAGMA EXCEPTION_INIT(e_bad_admin_action, -20061);
END pkg_errors;
/

-- ===========================================================
-- PACKAGE pkg_security : who is acting, and may they do it?  (rule R3)
-- ===========================================================
CREATE OR REPLACE PACKAGE pkg_security AS
  -- Stops with ORA-20003 / ORA-20001 / ORA-20002 unless the account exists,
  -- is ACTIVE, and its role has the action in ROLE_PERMISSIONS.
  -- On success it remembers the user for the audit triggers.
  PROCEDURE check_access (p_user_id IN NUMBER, p_action IN VARCHAR2);

  -- viewer profile linked to the account (ORA-20003 if p_required and none)
  FUNCTION viewer_of (p_user_id IN NUMBER, p_required IN BOOLEAN DEFAULT TRUE) RETURN NUMBER;

  -- application user name for audit rows (falls back to the database user)
  FUNCTION current_user_name RETURN VARCHAR2;

  -- the bulk load switches the row triggers off (the load validates by itself)
  PROCEDURE set_bulk_load (p_on IN BOOLEAN);
  FUNCTION  is_bulk_load RETURN BOOLEAN;
END pkg_security;
/

CREATE OR REPLACE PACKAGE BODY pkg_security AS
  g_username  app_users.username%TYPE;
  g_bulk_load BOOLEAN := FALSE;

  -- Denied attempts must stay in the audit log even though the calling
  -- procedure ends with an error (a failed call is rolled back), so this
  -- insert runs in its own autonomous transaction.
  PROCEDURE log_denied (p_username IN VARCHAR2, p_user_id IN NUMBER,
                        p_action IN VARCHAR2, p_reason IN VARCHAR2)
  IS
    PRAGMA AUTONOMOUS_TRANSACTION;
  BEGIN
    INSERT INTO audit_log (app_user, action, table_name, record_id, new_value)
    VALUES (NVL(p_username, 'user#' || p_user_id), 'DENIED', 'APP_USERS',
            TO_CHAR(p_user_id), SUBSTR(p_action || ': ' || p_reason, 1, 400));
    COMMIT;
  END log_denied;

  PROCEDURE check_access (p_user_id IN NUMBER, p_action IN VARCHAR2)
  IS
    v_name   app_users.username%TYPE;
    v_role   app_users.role_code%TYPE;
    v_status app_users.status%TYPE;
    v_cnt    NUMBER;
  BEGIN
    BEGIN
      SELECT username, role_code, status
        INTO v_name, v_role, v_status
        FROM app_users
       WHERE app_user_id = p_user_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        log_denied(NULL, p_user_id, p_action, 'unknown user');
        RAISE_APPLICATION_ERROR(pkg_errors.c_unknown_user,
          'Unknown user id ' || NVL(TO_CHAR(p_user_id), 'NULL') || '.');
    END;

    IF v_status <> 'ACTIVE' THEN
      log_denied(v_name, p_user_id, p_action, 'account is ' || v_status);
      RAISE_APPLICATION_ERROR(pkg_errors.c_inactive_account,
        'Your account is inactive. Contact the admin.');
    END IF;

    SELECT COUNT(*) INTO v_cnt
      FROM role_permissions
     WHERE role_code = v_role AND action_code = p_action;

    IF v_cnt = 0 THEN
      log_denied(v_name, p_user_id, p_action, 'role ' || v_role || ' not allowed');
      RAISE_APPLICATION_ERROR(pkg_errors.c_role_denied,
        'Role ' || v_role || ' cannot ' || p_action || '.');
    END IF;

    g_username := v_name;   -- remembered for the audit triggers
  END check_access;

  FUNCTION viewer_of (p_user_id IN NUMBER, p_required IN BOOLEAN DEFAULT TRUE)
    RETURN NUMBER
  IS
    v_viewer app_users.viewer_id%TYPE;
  BEGIN
    SELECT viewer_id INTO v_viewer FROM app_users WHERE app_user_id = p_user_id;
    IF v_viewer IS NULL AND p_required THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_unknown_user,
        'Your account is not linked to a viewer profile.');
    END IF;
    RETURN v_viewer;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_unknown_user,
        'Unknown user id ' || NVL(TO_CHAR(p_user_id), 'NULL') || '.');
  END viewer_of;

  FUNCTION current_user_name RETURN VARCHAR2 IS
  BEGIN
    RETURN NVL(g_username, USER);
  END current_user_name;

  PROCEDURE set_bulk_load (p_on IN BOOLEAN) IS
  BEGIN
    g_bulk_load := p_on;
  END set_bulk_load;

  FUNCTION is_bulk_load RETURN BOOLEAN IS
  BEGIN
    RETURN g_bulk_load;
  END is_bulk_load;
END pkg_security;
/

-- ===========================================================
-- PACKAGE pkg_rules : the numbers behind the business rules
-- To change a rule, change ONE constant here and recompile (see demo step 14).
-- ===========================================================
CREATE OR REPLACE PACKAGE pkg_rules AS
  c_min_rating        CONSTANT NUMBER := 1;    -- R1  lowest rating
  c_max_rating        CONSTANT NUMBER := 5;    -- R1  highest rating
  c_max_edits         CONSTANT NUMBER := 3;    -- R2  a rating can be changed 3 times
  c_deviation_stars   CONSTANT NUMBER := 2;    -- R5  this far from the movie average = suspicious
  c_min_ratings_check CONSTANT NUMBER := 20;   -- R5  average is trusted only from 20 ratings
  c_min_ratings_rank  CONSTANT NUMBER := 10;   -- R6  ranked in top lists from 10 ratings
  c_gap_alert_stars   CONSTANT NUMBER := 2;    --     alert when a rating is this far from the prediction

  -- R5: 'PENDING_REVIEW' if the rating is far from the movie average, else 'APPROVED'
  FUNCTION fn_classify_rating (p_movie_id IN NUMBER, p_rating IN NUMBER) RETURN VARCHAR2;

  -- R6: 'Y' if the movie has enough approved ratings to be ranked, else 'N'
  FUNCTION fn_rank_eligible (p_movie_id IN NUMBER) RETURN VARCHAR2;
END pkg_rules;
/

CREATE OR REPLACE PACKAGE BODY pkg_rules AS
  FUNCTION fn_classify_rating (p_movie_id IN NUMBER, p_rating IN NUMBER)
    RETURN VARCHAR2
  IS
    v_avg   movies.avg_rating%TYPE;
    v_count movies.rating_count%TYPE;
  BEGIN
    SELECT avg_rating, rating_count INTO v_avg, v_count
      FROM movies WHERE movie_id = p_movie_id;

    IF v_count >= c_min_ratings_check
       AND v_avg IS NOT NULL
       AND ABS(p_rating - v_avg) >= c_deviation_stars THEN
      RETURN 'PENDING_REVIEW';
    END IF;
    RETURN 'APPROVED';
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN 'APPROVED';       -- unknown movie: the foreign key reports it
  END fn_classify_rating;

  FUNCTION fn_rank_eligible (p_movie_id IN NUMBER) RETURN VARCHAR2
  IS
    v_count movies.rating_count%TYPE;
  BEGIN
    SELECT rating_count INTO v_count FROM movies WHERE movie_id = p_movie_id;
    RETURN CASE WHEN v_count >= c_min_ratings_rank THEN 'Y' ELSE 'N' END;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN 'N';
  END fn_rank_eligible;
END pkg_rules;
/

PROMPT === Compilation errors (expect: no rows selected) ===
SELECT name, type, line, text FROM user_errors ORDER BY name, type, sequence;

PROMPT === Package status (expect VALID) ===
SELECT object_name, object_type, status FROM user_objects
 WHERE object_name IN ('PKG_ERRORS','PKG_SECURITY','PKG_RULES') ORDER BY 1, 2;
