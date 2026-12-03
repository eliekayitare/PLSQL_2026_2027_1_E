-- ============================================
-- PACKAGE : trg_support_pkg
-- Phase   : 1 (Error codes and maintenance mode)
-- Purpose : Shared error codes, one standard
--           error format (raise_error) and the
--           maintenance-mode flag (rule R10)
-- Rules   : R1-R11 (error codes), R10
-- Author  : Obay Eljinaid Benoof Abbas | ID: 28801
-- ============================================

CREATE OR REPLACE PACKAGE trg_support_pkg AS
  -- Error-code constants
  c_err_invalid_student    CONSTANT PLS_INTEGER := -20101;
  c_err_student_not_active CONSTANT PLS_INTEGER := -20102;
  c_err_course_full        CONSTANT PLS_INTEGER := -20103;
  c_err_invalid_score      CONSTANT PLS_INTEGER := -20104;
  c_err_grade_change       CONSTANT PLS_INTEGER := -20105;
  c_err_course_in_use      CONSTANT PLS_INTEGER := -20106;
  c_err_capacity_too_low   CONSTANT PLS_INTEGER := -20107;
  c_err_maintenance_mode   CONSTANT PLS_INTEGER := -20108;
  c_err_gpa_too_low        CONSTANT PLS_INTEGER := -20109;

  PROCEDURE raise_error(p_code   IN PLS_INTEGER,
                        p_detail IN VARCHAR2 DEFAULT NULL);

  PROCEDURE set_maintenance_mode(p_on IN BOOLEAN);

  FUNCTION is_maintenance_mode RETURN BOOLEAN;
END trg_support_pkg;
/

CREATE OR REPLACE PACKAGE BODY trg_support_pkg AS
  -- Private flag: can only be changed through set_maintenance_mode
  g_maintenance BOOLEAN := FALSE;

  -- Private function: standard text for each error code
  FUNCTION error_text(p_code IN PLS_INTEGER) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE p_code
      WHEN c_err_invalid_student    THEN 'Invalid student data'
      WHEN c_err_student_not_active THEN 'Student is not Active'
      WHEN c_err_course_full        THEN 'Course is full'
      WHEN c_err_invalid_score      THEN 'Invalid score'
      WHEN c_err_grade_change       THEN 'Grade cannot be changed on its own'
      WHEN c_err_course_in_use      THEN 'Course is in use'
      WHEN c_err_capacity_too_low   THEN 'Capacity too low'
      WHEN c_err_maintenance_mode   THEN 'Maintenance mode is on'
      WHEN c_err_gpa_too_low        THEN 'GPA too low'
      ELSE 'Unknown error'
    END;
  END error_text;

  PROCEDURE raise_error(p_code   IN PLS_INTEGER,
                        p_detail IN VARCHAR2 DEFAULT NULL) IS
  BEGIN
    RAISE_APPLICATION_ERROR(
      p_code,
      SUBSTR(error_text(p_code) ||
             CASE WHEN p_detail IS NOT NULL THEN ': ' || p_detail END,
             1, 2000));
  END raise_error;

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

SHOW ERRORS PACKAGE trg_support_pkg
SHOW ERRORS PACKAGE BODY trg_support_pkg

COLUMN object_name FORMAT A20
COLUMN object_type FORMAT A15
COLUMN status      FORMAT A8

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'TRG_SUPPORT_PKG'
ORDER BY object_type;





-- ============================================
-- Phase 1 TEST: trg_support_pkg and reg_util_pkg
-- ============================================
SET SERVEROUTPUT ON

DECLARE
BEGIN
  -- Test 1: raise_error with c_err_course_full
  BEGIN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
                                'CS202 has 25 of 25 seats taken');
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('T1 SQLCODE: ' || SQLCODE);
      DBMS_OUTPUT.PUT_LINE('T1 SQLERRM: ' || SQLERRM);
      IF SQLCODE = trg_support_pkg.c_err_course_full THEN
        DBMS_OUTPUT.PUT_LINE('T1 PASS');
      ELSE
        DBMS_OUTPUT.PUT_LINE('T1 FAIL');
      END IF;
  END;

  -- Test 2: raise_error with c_err_gpa_too_low (no detail)
  BEGIN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low);
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('T2 SQLCODE: ' || SQLCODE);
      DBMS_OUTPUT.PUT_LINE('T2 SQLERRM: ' || SQLERRM);
      IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
        DBMS_OUTPUT.PUT_LINE('T2 PASS');
      ELSE
        DBMS_OUTPUT.PUT_LINE('T2 FAIL');
      END IF;
  END;

  -- Test 3: Assignment 5 functions still work
  DBMS_OUTPUT.PUT_LINE('letter_grade(95)   = ' || reg_util_pkg.letter_grade(95));
  DBMS_OUTPUT.PUT_LINE('letter_grade(89.5) = ' || reg_util_pkg.letter_grade(89.5));
  DBMS_OUTPUT.PUT_LINE('letter_grade(60)   = ' || reg_util_pkg.letter_grade(60));
  DBMS_OUTPUT.PUT_LINE('letter_grade(59.5) = ' || reg_util_pkg.letter_grade(59.5));
  DBMS_OUTPUT.PUT_LINE('letter_grade(NULL) = ' ||
                       NVL(reg_util_pkg.letter_grade(NULL), '(null)'));
  DBMS_OUTPUT.PUT_LINE('round_score(87.3)  = ' || reg_util_pkg.round_score(87.3));
  DBMS_OUTPUT.PUT_LINE('round_score(87.2)  = ' || reg_util_pkg.round_score(87.2));

  -- Test 4: maintenance mode flag (private variable, default FALSE)
  IF trg_support_pkg.is_maintenance_mode THEN
    DBMS_OUTPUT.PUT_LINE('M1 initial: TRUE (unexpected)');
  ELSE
    DBMS_OUTPUT.PUT_LINE('M1 initial: FALSE');
  END IF;
  trg_support_pkg.set_maintenance_mode(TRUE);
  IF trg_support_pkg.is_maintenance_mode THEN
    DBMS_OUTPUT.PUT_LINE('M2 after ON: TRUE');
  END IF;
  trg_support_pkg.set_maintenance_mode(FALSE);
  IF NOT trg_support_pkg.is_maintenance_mode THEN
    DBMS_OUTPUT.PUT_LINE('M3 after OFF: FALSE');
  END IF;
END;
/
