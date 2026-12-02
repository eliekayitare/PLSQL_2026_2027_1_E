-- ===========================================
-- PACKAGE : trg_support_pkg
-- Purpose : shared trigger logic - error codes, standard
--           messages and maintenance mode (R1-R11)
-- Public  : c_err_invalid_student, c_err_student_not_active,
--           c_err_course_full, c_err_invalid_score,
--           c_err_grade_change, c_err_course_in_use,
--           c_err_capacity_too_low, c_err_maintenance_mode,
--           c_err_gpa_too_low,
--           c_status_inactive, c_status_suspended,
--           c_status_graduated, c_status_dropped,
--           raise_error, set_maintenance_mode,
--           is_maintenance_mode
-- Author  : Keza Uluat Kendra | ID: 29083
-- ===========================================
CREATE OR REPLACE PACKAGE trg_support_pkg IS
  c_err_invalid_student     CONSTANT PLS_INTEGER := -20101;
  c_err_student_not_active  CONSTANT PLS_INTEGER := -20102;
  c_err_course_full         CONSTANT PLS_INTEGER := -20103;
  c_err_invalid_score       CONSTANT PLS_INTEGER := -20104;
  c_err_grade_change        CONSTANT PLS_INTEGER := -20105;
  c_err_course_in_use       CONSTANT PLS_INTEGER := -20106;
  c_err_capacity_too_low    CONSTANT PLS_INTEGER := -20107;
  c_err_maintenance_mode    CONSTANT PLS_INTEGER := -20108;
  c_err_gpa_too_low         CONSTANT PLS_INTEGER := -20109;

  c_status_inactive         CONSTANT VARCHAR2(20) := 'Inactive';
  c_status_suspended        CONSTANT VARCHAR2(20) := 'Suspended';
  c_status_graduated        CONSTANT VARCHAR2(20) := 'Graduated';
  c_status_dropped          CONSTANT VARCHAR2(20) := 'Dropped';

  PROCEDURE raise_error(p_code   IN PLS_INTEGER,
                        p_detail IN VARCHAR2 DEFAULT NULL);

  PROCEDURE set_maintenance_mode(p_on IN BOOLEAN);

  FUNCTION is_maintenance_mode RETURN BOOLEAN;
END trg_support_pkg;
/

SHOW ERRORS PACKAGE trg_support_pkg

CREATE OR REPLACE PACKAGE BODY trg_support_pkg IS

  g_maintenance_mode BOOLEAN := FALSE;

  -- -------------------------------------------
  -- error_text (private)
  -- Purpose : standard message for an error code
  -- Params  : p_code - one of the c_err_ constants
  -- Rules   : R1-R11 (one text per rule error)
  -- -------------------------------------------
  FUNCTION error_text(p_code IN PLS_INTEGER) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE p_code
             WHEN c_err_invalid_student    THEN 'Invalid student data'
             WHEN c_err_student_not_active THEN 'Student is not active'
             WHEN c_err_course_full        THEN 'Course is full'
             WHEN c_err_invalid_score      THEN 'Invalid score'
             WHEN c_err_grade_change       THEN 'Grade cannot be changed without the score'
             WHEN c_err_course_in_use      THEN 'Course still has enrollments'
             WHEN c_err_capacity_too_low   THEN 'Capacity is lower than the Active enrollments'
             WHEN c_err_maintenance_mode   THEN 'Enrollments are in maintenance mode'
             WHEN c_err_gpa_too_low        THEN 'GPA too low for a 500-level course'
             ELSE 'Registrar rule violated'
           END;
  END error_text;

  -- -------------------------------------------
  -- raise_error
  -- Purpose : raise a rule error with the standard message
  -- Params  : p_code   - error code constant
  --           p_detail - optional extra information
  -- Rules   : used by every trigger (R1-R11)
  -- -------------------------------------------
  PROCEDURE raise_error(p_code   IN PLS_INTEGER,
                        p_detail IN VARCHAR2 DEFAULT NULL) IS
  BEGIN
    IF p_detail IS NULL THEN
      RAISE_APPLICATION_ERROR(p_code, error_text(p_code));
    ELSE
      RAISE_APPLICATION_ERROR(p_code, error_text(p_code) || ': ' || p_detail);
    END IF;
  END raise_error;

  -- -------------------------------------------
  -- set_maintenance_mode
  -- Purpose : switch maintenance mode on or off
  -- Params  : p_on - TRUE = on, FALSE/NULL = off
  -- Rules   : R10
  -- -------------------------------------------
  PROCEDURE set_maintenance_mode(p_on IN BOOLEAN) IS
  BEGIN
    g_maintenance_mode := NVL(p_on, FALSE);
  END set_maintenance_mode;

  -- -------------------------------------------
  -- is_maintenance_mode
  -- Purpose : tell whether maintenance mode is on
  -- Params  : none
  -- Rules   : R10
  -- -------------------------------------------
  FUNCTION is_maintenance_mode RETURN BOOLEAN IS
  BEGIN
    RETURN g_maintenance_mode;
  END is_maintenance_mode;

END trg_support_pkg;
/

SHOW ERRORS PACKAGE BODY trg_support_pkg

SET SERVEROUTPUT ON

PROMPT ===== Phase 1 test: raise_error and Assignment 5 helpers =====
BEGIN
  BEGIN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full, 'CS202 has 25 of 25 seats taken');
    DBMS_OUTPUT.PUT_LINE('FAIL: no error raised');
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('SQLCODE = ' || SQLCODE || ' | SQLERRM = ' || SQLERRM);
      IF SQLCODE = trg_support_pkg.c_err_course_full THEN
        DBMS_OUTPUT.PUT_LINE('PASS: SQLCODE equals c_err_course_full');
      ELSE
        DBMS_OUTPUT.PUT_LINE('FAIL: SQLCODE is not c_err_course_full');
      END IF;
  END;

  BEGIN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low, 'student 1016 has GPA 2.7 for CS501');
    DBMS_OUTPUT.PUT_LINE('FAIL: no error raised');
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('SQLCODE = ' || SQLCODE || ' | SQLERRM = ' || SQLERRM);
      IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
        DBMS_OUTPUT.PUT_LINE('PASS: SQLCODE equals c_err_gpa_too_low');
      ELSE
        DBMS_OUTPUT.PUT_LINE('FAIL: SQLCODE is not c_err_gpa_too_low');
      END IF;
  END;

  DBMS_OUTPUT.PUT_LINE('Maintenance mode at start : ' ||
                       CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'ON' ELSE 'OFF' END);
  trg_support_pkg.set_maintenance_mode(TRUE);
  DBMS_OUTPUT.PUT_LINE('After set_maintenance_mode(TRUE)  : ' ||
                       CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'ON' ELSE 'OFF' END);
  trg_support_pkg.set_maintenance_mode(FALSE);
  DBMS_OUTPUT.PUT_LINE('After set_maintenance_mode(FALSE) : ' ||
                       CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'ON' ELSE 'OFF' END);

  DBMS_OUTPUT.PUT_LINE('letter_grade(95)  = ' || reg_util_pkg.letter_grade(95));
  DBMS_OUTPUT.PUT_LINE('letter_grade(80)  = ' || reg_util_pkg.letter_grade(80));
  DBMS_OUTPUT.PUT_LINE('letter_grade(59.5)= ' || reg_util_pkg.letter_grade(59.5));
  DBMS_OUTPUT.PUT_LINE('round_score(87.3) = ' || reg_util_pkg.round_score(87.3));
  DBMS_OUTPUT.PUT_LINE('round_score(72.8) = ' || reg_util_pkg.round_score(72.8));
END;
/
