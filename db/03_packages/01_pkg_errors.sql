-- PKG_ERRORS: every UHIS error code and message in one place.
-- Callers raise with   pkg_errors.raise_error(pkg_errors.c_not_authorised, 'detail');
-- and can catch with   EXCEPTION WHEN pkg_errors.e_not_authorised THEN ...
-- (PRAGMA EXCEPTION_INIT needs a literal number, so each code is written twice.)

CREATE OR REPLACE PACKAGE pkg_errors AS
  -- security (R5 and the login rules)
  c_login_failed      CONSTANT PLS_INTEGER := -20010;
  c_not_logged_in     CONSTANT PLS_INTEGER := -20011;
  c_not_authorised    CONSTANT PLS_INTEGER := -20012;   -- R5
  c_inactive_user     CONSTANT PLS_INTEGER := -20013;
  c_wrong_district    CONSTANT PLS_INTEGER := -20014;
  c_weak_password     CONSTANT PLS_INTEGER := -20015;
  c_admin_exists      CONSTANT PLS_INTEGER := -20016;
  c_bad_user_data     CONSTANT PLS_INTEGER := -20017;
  -- configuration
  c_missing_parameter CONSTANT PLS_INTEGER := -20020;
  -- scenarios
  c_bad_scenario      CONSTANT PLS_INTEGER := -20021;
  c_no_assessment     CONSTANT PLS_INTEGER := -20022;
  c_own_approval      CONSTANT PLS_INTEGER := -20023;
  c_wrong_status      CONSTANT PLS_INTEGER := -20024;
  c_bad_simulation    CONSTANT PLS_INTEGER := -20025;
  -- business rules R1-R6
  c_no_district       CONSTANT PLS_INTEGER := -20101;   -- R1
  c_duplicate_benefit CONSTANT PLS_INTEGER := -20102;   -- R2
  c_budget_exceeded   CONSTANT PLS_INTEGER := -20103;   -- R3
  c_subsidy_too_high  CONSTANT PLS_INTEGER := -20104;   -- R4
  c_scenario_locked   CONSTANT PLS_INTEGER := -20106;   -- R6
  -- import
  c_already_loaded    CONSTANT PLS_INTEGER := -20201;
  c_no_households     CONSTANT PLS_INTEGER := -20202;
  -- Ask UHIS (phase 8)
  c_ai_unavailable    CONSTANT PLS_INTEGER := -20301;
  c_ai_bad_question   CONSTANT PLS_INTEGER := -20302;

  e_login_failed      EXCEPTION;  PRAGMA EXCEPTION_INIT (e_login_failed,      -20010);
  e_not_logged_in     EXCEPTION;  PRAGMA EXCEPTION_INIT (e_not_logged_in,     -20011);
  e_not_authorised    EXCEPTION;  PRAGMA EXCEPTION_INIT (e_not_authorised,    -20012);
  e_inactive_user     EXCEPTION;  PRAGMA EXCEPTION_INIT (e_inactive_user,     -20013);
  e_wrong_district    EXCEPTION;  PRAGMA EXCEPTION_INIT (e_wrong_district,    -20014);
  e_weak_password     EXCEPTION;  PRAGMA EXCEPTION_INIT (e_weak_password,     -20015);
  e_admin_exists      EXCEPTION;  PRAGMA EXCEPTION_INIT (e_admin_exists,      -20016);
  e_bad_user_data     EXCEPTION;  PRAGMA EXCEPTION_INIT (e_bad_user_data,     -20017);
  e_missing_parameter EXCEPTION;  PRAGMA EXCEPTION_INIT (e_missing_parameter, -20020);
  e_bad_scenario      EXCEPTION;  PRAGMA EXCEPTION_INIT (e_bad_scenario,      -20021);
  e_no_assessment     EXCEPTION;  PRAGMA EXCEPTION_INIT (e_no_assessment,     -20022);
  e_own_approval      EXCEPTION;  PRAGMA EXCEPTION_INIT (e_own_approval,      -20023);
  e_wrong_status      EXCEPTION;  PRAGMA EXCEPTION_INIT (e_wrong_status,      -20024);
  e_bad_simulation    EXCEPTION;  PRAGMA EXCEPTION_INIT (e_bad_simulation,    -20025);
  e_no_district       EXCEPTION;  PRAGMA EXCEPTION_INIT (e_no_district,       -20101);
  e_duplicate_benefit EXCEPTION;  PRAGMA EXCEPTION_INIT (e_duplicate_benefit, -20102);
  e_budget_exceeded   EXCEPTION;  PRAGMA EXCEPTION_INIT (e_budget_exceeded,   -20103);
  e_subsidy_too_high  EXCEPTION;  PRAGMA EXCEPTION_INIT (e_subsidy_too_high,  -20104);
  e_scenario_locked   EXCEPTION;  PRAGMA EXCEPTION_INIT (e_scenario_locked,   -20106);
  e_already_loaded    EXCEPTION;  PRAGMA EXCEPTION_INIT (e_already_loaded,    -20201);
  e_no_households     EXCEPTION;  PRAGMA EXCEPTION_INIT (e_no_households,     -20202);

  FUNCTION  message (p_code PLS_INTEGER) RETURN VARCHAR2;
  PROCEDURE raise_error (p_code PLS_INTEGER, p_detail VARCHAR2 DEFAULT NULL);
END pkg_errors;
/

CREATE OR REPLACE PACKAGE BODY pkg_errors AS

  FUNCTION message (p_code PLS_INTEGER) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE p_code
      WHEN c_login_failed      THEN 'Login failed: wrong username or password'
      WHEN c_not_logged_in     THEN 'Not logged in: call pkg_security.login first'
      WHEN c_not_authorised    THEN 'Not authorised: your role cannot do this'
      WHEN c_inactive_user     THEN 'Account is inactive: ask an administrator'
      WHEN c_wrong_district    THEN 'Not authorised: a district officer sees only their own district'
      WHEN c_weak_password     THEN 'Weak password: at least 8 characters, with letters and digits'
      WHEN c_admin_exists      THEN 'An administrator already exists: use pkg_security.create_user'
      WHEN c_bad_user_data     THEN 'Invalid user data'
      WHEN c_missing_parameter THEN 'Rule limit missing in SCENARIO_PARAMETER'
      WHEN c_bad_scenario      THEN 'Invalid scenario'
      WHEN c_no_assessment     THEN 'No household assessment: run pkg_assessment.assess_households first'
      WHEN c_own_approval      THEN 'Four-eyes rule: you cannot approve your own scenario'
      WHEN c_bad_simulation    THEN 'Invalid simulation values'
      WHEN c_wrong_status      THEN 'This step is not allowed in the scenario''s current status'
      WHEN c_no_district       THEN 'R1: the household has no valid district'
      WHEN c_duplicate_benefit THEN 'R2: the household already receives this benefit in this period'
      WHEN c_budget_exceeded   THEN 'R3: the amount exceeds the approved or available budget'
      WHEN c_subsidy_too_high  THEN 'R4: the subsidy exceeds the maximum per household'
      WHEN c_scenario_locked   THEN 'R6: the scenario is no longer a DRAFT and is locked; create a new version'
      WHEN c_already_loaded    THEN 'Data already loaded: run pkg_import.reset_loaded_data first'
      WHEN c_no_households     THEN 'No households loaded: run pkg_import.load_households first'
      WHEN c_ai_unavailable    THEN 'Ask UHIS: the AI service (Ollama) did not answer'
      WHEN c_ai_bad_question   THEN 'Ask UHIS: invalid question or data area'
      ELSE 'UHIS error ' || p_code
    END;
  END message;

  PROCEDURE raise_error (p_code PLS_INTEGER, p_detail VARCHAR2 DEFAULT NULL) IS
  BEGIN
    RAISE_APPLICATION_ERROR(p_code,
      message(p_code) || CASE WHEN p_detail IS NOT NULL THEN ' (' || p_detail || ')' END);
  END raise_error;

END pkg_errors;
/
SHOW ERRORS PACKAGE BODY pkg_errors
