-- ===========================================
-- PACKAGE : trg_support_pkg
-- Purpose : shared trigger support - error codes, standard
--           error messages, maintenance mode (R1-R11)
-- Public  : c_err_* constants (9), raise_error,
--           set_maintenance_mode, is_maintenance_mode
-- Author  : Barahira Shimwa Organ | ID: 28993
-- ===========================================
CREATE OR REPLACE PACKAGE trg_support_pkg IS
  c_err_invalid_student    CONSTANT PLS_INTEGER := -20101;  -- R1
  c_err_student_not_active CONSTANT PLS_INTEGER := -20102;  -- R3
  c_err_course_full        CONSTANT PLS_INTEGER := -20103;  -- R4
  c_err_invalid_score      CONSTANT PLS_INTEGER := -20104;  -- R5
  c_err_grade_change       CONSTANT PLS_INTEGER := -20105;  -- R6
  c_err_course_in_use      CONSTANT PLS_INTEGER := -20106;  -- R9
  c_err_capacity_too_low   CONSTANT PLS_INTEGER := -20107;  -- R9
  c_err_maintenance_mode   CONSTANT PLS_INTEGER := -20108;  -- R10
  c_err_gpa_too_low        CONSTANT PLS_INTEGER := -20109;  -- R11

  PROCEDURE raise_error(p_code   IN PLS_INTEGER,
                        p_detail IN VARCHAR2 DEFAULT NULL);

  PROCEDURE set_maintenance_mode(p_on IN BOOLEAN);
  FUNCTION  is_maintenance_mode RETURN BOOLEAN;
END trg_support_pkg;
/

CREATE OR REPLACE PACKAGE BODY trg_support_pkg IS

  -- private flag for R10: only set_maintenance_mode can change it
  g_maintenance BOOLEAN := FALSE;

  -- -------------------------------------------
  -- PRIVATE error_text
  -- Purpose: standard message for each error code
  -- Params : p_code IN
  -- -------------------------------------------
  FUNCTION error_text(p_code IN PLS_INTEGER) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE p_code
             WHEN c_err_invalid_student    THEN 'Invalid student data'
             WHEN c_err_student_not_active THEN 'Student is not active'
             WHEN c_err_course_full        THEN 'Course is full'
             WHEN c_err_invalid_score      THEN 'Invalid score'
             WHEN c_err_grade_change       THEN 'Grade can only change through the score'
             WHEN c_err_course_in_use      THEN 'Course still has enrollments'
             WHEN c_err_capacity_too_low   THEN 'Capacity below current Active enrollments'
             WHEN c_err_maintenance_mode   THEN 'Enrollments are in maintenance mode'
             WHEN c_err_gpa_too_low        THEN 'GPA too low for a 500-level course'
             ELSE 'Registrar rule violated'
           END;
  END error_text;

  -- -------------------------------------------
  -- PUBLIC raise_error
  -- Purpose: raises the error with the standard text + detail
  -- Params : p_code IN, p_detail IN (optional)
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
  -- PUBLIC set_maintenance_mode / is_maintenance_mode (R10)
  -- -------------------------------------------
  PROCEDURE set_maintenance_mode(p_on IN BOOLEAN) IS
  BEGIN
    g_maintenance := NVL(p_on, FALSE);
  END set_maintenance_mode;

  FUNCTION is_maintenance_mode RETURN BOOLEAN IS
  BEGIN
    RETURN g_maintenance;
  END is_maintenance_mode;

END trg_support_pkg;
/

-- ---------- Test the package before any trigger exists ----------
SET SERVEROUTPUT ON
BEGIN
  -- test 1: course full
  BEGIN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
                                'CS202 has 25 of 25 seats taken');
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('SQLCODE = ' || SQLCODE);
      DBMS_OUTPUT.PUT_LINE('SQLERRM = ' || SQLERRM);
      DBMS_OUTPUT.PUT_LINE(CASE WHEN SQLCODE = trg_support_pkg.c_err_course_full
                                THEN 'PASS' ELSE 'FAIL' END);
  END;

  -- test 2: GPA too low
  BEGIN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
                                'student 1016 in CS501');
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('SQLCODE = ' || SQLCODE);
      DBMS_OUTPUT.PUT_LINE('SQLERRM = ' || SQLERRM);
      DBMS_OUTPUT.PUT_LINE(CASE WHEN SQLCODE = trg_support_pkg.c_err_gpa_too_low
                                THEN 'PASS' ELSE 'FAIL' END);
  END;

  -- maintenance mode switch
  trg_support_pkg.set_maintenance_mode(TRUE);
  DBMS_OUTPUT.PUT_LINE('Maintenance after ON : '
    || CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'ON' ELSE 'OFF' END);
  trg_support_pkg.set_maintenance_mode(FALSE);
  DBMS_OUTPUT.PUT_LINE('Maintenance after OFF: '
    || CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'ON' ELSE 'OFF' END);

  -- Project 5 helpers still work
  DBMS_OUTPUT.PUT_LINE('round_score(87.3)  = ' || reg_util_pkg.round_score(87.3));
  DBMS_OUTPUT.PUT_LINE('letter_grade(87.5) = ' || reg_util_pkg.letter_grade(87.5));
  DBMS_OUTPUT.PUT_LINE('letter_grade(NULL) = '
    || NVL(reg_util_pkg.letter_grade(NULL), 'NULL'));
END;
/