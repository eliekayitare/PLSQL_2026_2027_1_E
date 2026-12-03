-- ===================================================================
-- PACKAGE : trg_support_pkg
-- Purpose : error codes and one standard error format for all
--           triggers, plus the maintenance mode switch (R10)
-- Public  : c_err_invalid_student, c_err_student_not_active,
--           c_err_course_full, c_err_invalid_score,
--           c_err_grade_change, c_err_course_in_use,
--           c_err_capacity_too_low, c_err_maintenance_mode,
--           c_err_gpa_too_low, raise_error,
--           set_maintenance_mode, is_maintenance_mode
-- Author  : Munyemana Umuhoza Delice Christella | ID: 28208
-- =================================================================
CREATE OR REPLACE PACKAGE trg_support_pkg AS

  c_err_invalid_student    CONSTANT PLS_INTEGER := -20101;
  c_err_student_not_active CONSTANT PLS_INTEGER := -20102;
  c_err_course_full        CONSTANT PLS_INTEGER := -20103;
  c_err_invalid_score      CONSTANT PLS_INTEGER := -20104;
  c_err_grade_change       CONSTANT PLS_INTEGER := -20105;
  c_err_course_in_use      CONSTANT PLS_INTEGER := -20106;
  c_err_capacity_too_low   CONSTANT PLS_INTEGER := -20107;
  c_err_maintenance_mode   CONSTANT PLS_INTEGER := -20108;
  c_err_gpa_too_low        CONSTANT PLS_INTEGER := -20109;

  PROCEDURE raise_error (p_code   IN PLS_INTEGER,
                         p_detail IN VARCHAR2 DEFAULT NULL);

  PROCEDURE set_maintenance_mode (p_on IN BOOLEAN);

  FUNCTION is_maintenance_mode RETURN BOOLEAN;

END trg_support_pkg;
/

CREATE OR REPLACE PACKAGE BODY trg_support_pkg AS

  -- Private flag: can only be changed through set_maintenance_mode
  g_maintenance BOOLEAN := FALSE;

  -- -------------------------------------------------------
  -- error_text (private)
  -- Purpose : standard message text for an error code
  -- Params  : p_code (IN PLS_INTEGER)
  -- Rules   : R1, R3 to R6, R9 to R11 (one text per code)
  -- -------------------------------------------------------
  FUNCTION error_text (p_code IN PLS_INTEGER) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE p_code
             WHEN c_err_invalid_student    THEN 'Invalid student data'
             WHEN c_err_student_not_active THEN 'Student is not active'
             WHEN c_err_course_full        THEN 'Course is full'
             WHEN c_err_invalid_score      THEN 'Invalid score'
             WHEN c_err_grade_change       THEN 'Grade cannot be changed directly'
             WHEN c_err_course_in_use      THEN 'Course still has enrollments'
             WHEN c_err_capacity_too_low   THEN 'Capacity is below the current enrollments'
             WHEN c_err_maintenance_mode   THEN 'Maintenance mode is on'
             WHEN c_err_gpa_too_low        THEN 'GPA is too low for this course'
             ELSE 'Unknown error'
           END;
  END error_text;

  -- ------------------------------------------------------------------
  -- raise_error
  -- Purpose : raise an application error with the standard text,
  --           followed by the detail when one is given
  -- Params  : p_code (IN PLS_INTEGER), p_detail (IN VARCHAR2, optional)
  -- Rules   : used by every trigger; no COMMIT or ROLLBACK
  -- ---------------------------------------------------------------------
  PROCEDURE raise_error (p_code   IN PLS_INTEGER,
                         p_detail IN VARCHAR2 DEFAULT NULL) IS
    v_msg VARCHAR2(2000);
  BEGIN
    v_msg := error_text(p_code);
    IF p_detail IS NOT NULL THEN
      v_msg := v_msg || ': ' || p_detail;
    END IF;
    RAISE_APPLICATION_ERROR(p_code, SUBSTR(v_msg, 1, 2000));
  END raise_error;

  -- -------------------------------------------------------
  -- set_maintenance_mode
  -- Purpose : switch maintenance mode on or off
  -- Params  : p_on (IN BOOLEAN)
  -- Rules   : R10
  -- -------------------------------------------------------
  PROCEDURE set_maintenance_mode (p_on IN BOOLEAN) IS
  BEGIN
    g_maintenance := NVL(p_on, FALSE);
  END set_maintenance_mode;

  -- -------------------------------------------------------
  -- is_maintenance_mode
  -- Purpose : tell whether maintenance mode is on
  -- Params  : none
  -- Rules   : R10
  -- -------------------------------------------------------
  FUNCTION is_maintenance_mode RETURN BOOLEAN IS
  BEGIN
    RETURN g_maintenance;
  END is_maintenance_mode;

END trg_support_pkg;
/

SHOW ERRORS PACKAGE trg_support_pkg
SHOW ERRORS PACKAGE BODY trg_support_pkg

SET SERVEROUTPUT ON
BEGIN
  -- Test 1: course full (-20103)
  BEGIN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
                                'CS202 has 25 of 25 seats taken');
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('Test 1 SQLCODE : ' || SQLCODE);
      DBMS_OUTPUT.PUT_LINE('Test 1 SQLERRM : ' || SQLERRM);
      DBMS_OUTPUT.PUT_LINE('Test 1 matches the constant: '
        || CASE WHEN SQLCODE = trg_support_pkg.c_err_course_full THEN 'YES' ELSE 'NO' END);
  END;

  -- Test 2: invalid score (-20104), no detail
  BEGIN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score);
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('Test 2 SQLCODE : ' || SQLCODE);
      DBMS_OUTPUT.PUT_LINE('Test 2 SQLERRM : ' || SQLERRM);
      DBMS_OUTPUT.PUT_LINE('Test 2 matches the constant: '
        || CASE WHEN SQLCODE = trg_support_pkg.c_err_invalid_score THEN 'YES' ELSE 'NO' END);
  END;

  -- Test 3: maintenance mode starts FALSE and can be switched
  DBMS_OUTPUT.PUT_LINE('Maintenance at start : '
    || CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'ON' ELSE 'OFF' END);
  trg_support_pkg.set_maintenance_mode(TRUE);
  DBMS_OUTPUT.PUT_LINE('After switching on   : '
    || CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'ON' ELSE 'OFF' END);
  trg_support_pkg.set_maintenance_mode(FALSE);
  DBMS_OUTPUT.PUT_LINE('After switching off  : '
    || CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'ON' ELSE 'OFF' END);

  -- Test 4: Assignment 5 helpers still work
  DBMS_OUTPUT.PUT_LINE('letter_grade(95)   = ' || reg_util_pkg.letter_grade(95)   || ' (expected A)');
  DBMS_OUTPUT.PUT_LINE('letter_grade(80)   = ' || reg_util_pkg.letter_grade(80)   || ' (expected B)');
  DBMS_OUTPUT.PUT_LINE('letter_grade(59.5) = ' || reg_util_pkg.letter_grade(59.5) || ' (expected F)');
  DBMS_OUTPUT.PUT_LINE('letter_grade(NULL) = ' || NVL(reg_util_pkg.letter_grade(NULL), 'NULL') || ' (expected NULL)');
  DBMS_OUTPUT.PUT_LINE('round_score(87.3)  = ' || reg_util_pkg.round_score(87.3)  || ' (expected 87.5)');
  DBMS_OUTPUT.PUT_LINE('round_score(87.2)  = ' || reg_util_pkg.round_score(87.2)  || ' (expected 87)');
END;
/