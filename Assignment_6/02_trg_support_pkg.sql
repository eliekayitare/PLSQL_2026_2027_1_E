-- ===========================================
-- PACKAGE : trg_support_pkg
-- Purpose : shared logic of all Registrar triggers: the error codes, one
--           single place that raises every trigger error with the same
--           message format, and the maintenance-mode switch (R10)
-- Public  : c_err_invalid_student, c_err_student_not_active,
--           c_err_course_full, c_err_invalid_score, c_err_grade_change,
--           c_err_course_in_use, c_err_capacity_too_low,
--           c_err_maintenance_mode, c_err_gpa_too_low,
--           raise_error, set_maintenance_mode, is_maintenance_mode
-- Private : error_text (function), g_maintenance_mode (variable)
-- Rules   : R1, R3, R4, R5, R6, R9, R10, R11 (error codes), R10 (switch)
-- Author  : SINGIZWA Benitha | ID: 27908
-- ===========================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

CREATE OR REPLACE PACKAGE trg_support_pkg AS

  -- One constant per error of the rules table. Triggers never type a number.
  c_err_invalid_student    CONSTANT PLS_INTEGER := -20101;  -- R1
  c_err_student_not_active CONSTANT PLS_INTEGER := -20102;  -- R3
  c_err_course_full        CONSTANT PLS_INTEGER := -20103;  -- R4
  c_err_invalid_score      CONSTANT PLS_INTEGER := -20104;  -- R5
  c_err_grade_change       CONSTANT PLS_INTEGER := -20105;  -- R6
  c_err_course_in_use      CONSTANT PLS_INTEGER := -20106;  -- R9 (delete)
  c_err_capacity_too_low   CONSTANT PLS_INTEGER := -20107;  -- R9 (max_students)
  c_err_maintenance_mode   CONSTANT PLS_INTEGER := -20108;  -- R10
  c_err_gpa_too_low        CONSTANT PLS_INTEGER := -20109;  -- R11

  -- Raises the error p_code with the standard text of that code followed by
  -- the detail
  PROCEDURE raise_error (p_code   IN PLS_INTEGER,
                         p_detail IN VARCHAR2 DEFAULT NULL);

  -- R10: switch maintenance mode on (TRUE) or off (FALSE)
  PROCEDURE set_maintenance_mode (p_on IN BOOLEAN);

  -- R10: TRUE while maintenance mode is on
  FUNCTION is_maintenance_mode RETURN BOOLEAN;

END trg_support_pkg;
/

CREATE OR REPLACE PACKAGE BODY trg_support_pkg AS

  -- -------------------------------------------------------------------
  -- Private package variable = SESSION STATE. It is not in the
  -- specification, so it can only be changed through set_maintenance_mode.
  -- -------------------------------------------------------------------
  g_maintenance_mode BOOLEAN := FALSE;

  -- ===========================================
  -- FUNCTION: error_text   (PRIVATE)
  -- Purpose : the standard message text of an error code
  -- Params  : p_code IN PLS_INTEGER
  -- Returns : VARCHAR2
  -- ===========================================
  FUNCTION error_text (p_code IN PLS_INTEGER) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE p_code
             WHEN c_err_invalid_student    THEN 'Invalid student data'
             WHEN c_err_student_not_active THEN 'Student is not active'
             WHEN c_err_course_full        THEN 'Course is full'
             WHEN c_err_invalid_score      THEN 'Invalid score'
             WHEN c_err_grade_change       THEN 'Grade cannot be changed directly, change the score'
             WHEN c_err_course_in_use      THEN 'Course is in use and cannot be deleted'
             WHEN c_err_capacity_too_low   THEN 'Capacity is lower than the Active enrollments'
             WHEN c_err_maintenance_mode   THEN 'Maintenance mode is on, enrollments cannot be changed'
             WHEN c_err_gpa_too_low        THEN 'GPA too low for this course'
             ELSE 'Unexpected error'
           END;
  END error_text;

  -- ===========================================
  -- PROCEDURE: raise_error
  -- Purpose : the ONE place that calls RAISE_APPLICATION_ERROR for the
  --           triggers, so every message has the same format
  -- Params  : p_code IN PLS_INTEGER (one of the c_err_ constants),
  --           p_detail IN VARCHAR2 DEFAULT NULL
  -- Note    : a code outside -20999 .. -20000 is replaced by -20000, because
  --           RAISE_APPLICATION_ERROR would reject it with ORA-21000
  -- ===========================================
  PROCEDURE raise_error (p_code   IN PLS_INTEGER,
                         p_detail IN VARCHAR2 DEFAULT NULL) IS
    v_code PLS_INTEGER := p_code;
  BEGIN
    IF v_code IS NULL OR v_code NOT BETWEEN -20999 AND -20000 THEN
      v_code := -20000;
    END IF;

    RAISE_APPLICATION_ERROR(
      v_code,
      SUBSTR(error_text(p_code)
             || CASE WHEN p_detail IS NOT NULL THEN ': ' || p_detail END,
             1, 2000));
  END raise_error;

  -- ===========================================
  -- PROCEDURE: set_maintenance_mode
  -- Purpose : switches the private flag; a NULL counts as OFF
  -- Params  : p_on IN BOOLEAN
  -- Rules   : R10
  -- ===========================================
  PROCEDURE set_maintenance_mode (p_on IN BOOLEAN) IS
  BEGIN
    g_maintenance_mode := NVL(p_on, FALSE);
  END set_maintenance_mode;

  -- ===========================================
  -- FUNCTION: is_maintenance_mode
  -- Returns : TRUE while maintenance mode is on
  -- Rules   : R10
  -- ===========================================
  FUNCTION is_maintenance_mode RETURN BOOLEAN IS
  BEGIN
    RETURN g_maintenance_mode;
  END is_maintenance_mode;

END trg_support_pkg;
/

SHOW ERRORS

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'TRG_SUPPORT_PKG'
ORDER  BY object_type;

-- ---------------------------------------------------------------------
-- Test of the package BEFORE any trigger exists
-- ---------------------------------------------------------------------

-- T1: raise_error with two different codes. Each call is in its own inner
--     block with a WHEN OTHERS handler that prints SQLCODE and SQLERRM and
--     checks that SQLCODE equals the constant that was passed.
BEGIN
  BEGIN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
                                'CS202 has 25 of 25 seats taken');
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('SQLCODE = ' || SQLCODE);
      DBMS_OUTPUT.PUT_LINE('SQLERRM = ' || SQLERRM);
      DBMS_OUTPUT.PUT_LINE(CASE WHEN SQLCODE = trg_support_pkg.c_err_course_full
                                THEN 'PASS: SQLCODE equals c_err_course_full'
                                ELSE 'FAIL: wrong SQLCODE' END);
  END;

  BEGIN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score,
                                'score 105 is not between 0 and 100');
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('SQLCODE = ' || SQLCODE);
      DBMS_OUTPUT.PUT_LINE('SQLERRM = ' || SQLERRM);
      DBMS_OUTPUT.PUT_LINE(CASE WHEN SQLCODE = trg_support_pkg.c_err_invalid_score
                                THEN 'PASS: SQLCODE equals c_err_invalid_score'
                                ELSE 'FAIL: wrong SQLCODE' END);
  END;

  -- without a detail the message is only the standard text
  BEGIN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_maintenance_mode);
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('SQLCODE = ' || SQLCODE);
      DBMS_OUTPUT.PUT_LINE('SQLERRM = ' || SQLERRM);
      DBMS_OUTPUT.PUT_LINE(CASE WHEN SQLCODE = trg_support_pkg.c_err_maintenance_mode
                                THEN 'PASS: SQLCODE equals c_err_maintenance_mode'
                                ELSE 'FAIL: wrong SQLCODE' END);
  END;
END;
/

-- T2: the maintenance flag starts FALSE and changes only through the procedure
DECLARE
  FUNCTION yn (p_flag IN BOOLEAN) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE WHEN p_flag THEN 'ON' ELSE 'OFF' END;
  END yn;
BEGIN
  DBMS_OUTPUT.PUT_LINE('At start        : ' || yn(trg_support_pkg.is_maintenance_mode));
  trg_support_pkg.set_maintenance_mode(TRUE);
  DBMS_OUTPUT.PUT_LINE('After set(TRUE) : ' || yn(trg_support_pkg.is_maintenance_mode));
  trg_support_pkg.set_maintenance_mode(FALSE);
  DBMS_OUTPUT.PUT_LINE('After set(FALSE): ' || yn(trg_support_pkg.is_maintenance_mode));
END;
/

-- T3: the Assignment 5 helpers still return the right values
--     (reg_util_pkg.letter_grade / round_score are reused by the triggers)
BEGIN
  DBMS_OUTPUT.PUT_LINE('letter_grade(95)   = ' || reg_util_pkg.letter_grade(95)
                       || '   (expected A)');
  DBMS_OUTPUT.PUT_LINE('letter_grade(89.5) = ' || reg_util_pkg.letter_grade(89.5)
                       || '   (expected B)');
  DBMS_OUTPUT.PUT_LINE('letter_grade(70)   = ' || reg_util_pkg.letter_grade(70)
                       || '   (expected C)');
  DBMS_OUTPUT.PUT_LINE('letter_grade(60)   = ' || reg_util_pkg.letter_grade(60)
                       || '   (expected D)');
  DBMS_OUTPUT.PUT_LINE('letter_grade(59.5) = ' || reg_util_pkg.letter_grade(59.5)
                       || '   (expected F)');
  DBMS_OUTPUT.PUT_LINE('letter_grade(NULL) = ' || NVL(reg_util_pkg.letter_grade(NULL), 'NULL')
                       || '   (expected NULL)');
  DBMS_OUTPUT.PUT_LINE('round_score(87.3)  = ' || reg_util_pkg.round_score(87.3)
                       || '   (expected 87.5)');
  DBMS_OUTPUT.PUT_LINE('round_score(87.2)  = ' || reg_util_pkg.round_score(87.2)
                       || '   (expected 87)');
  DBMS_OUTPUT.PUT_LINE('round_score(99.8)  = ' || reg_util_pkg.round_score(99.8)
                       || '   (expected 100)');
END;
/
