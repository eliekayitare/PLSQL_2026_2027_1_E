-- ==========================================
-- FILE: 02_trg_support_pkg.sql
-- ==========================================
CREATE OR REPLACE PACKAGE trg_support_pkg IS
  -- Error codes (R1 to R11)
  c_err_invalid_student   CONSTANT PLS_INTEGER := -20101;
  c_err_student_not_active CONSTANT PLS_INTEGER := -20102;
  c_err_course_full       CONSTANT PLS_INTEGER := -20103;
  c_err_invalid_score     CONSTANT PLS_INTEGER := -20104;
  c_err_grade_change      CONSTANT PLS_INTEGER := -20105;
  c_err_course_in_use     CONSTANT PLS_INTEGER := -20106;
  c_err_capacity_too_low  CONSTANT PLS_INTEGER := -20107;
  c_err_maintenance_mode  CONSTANT PLS_INTEGER := -20108;
  c_err_gpa_too_low       CONSTANT PLS_INTEGER := -20109;

  -- Procedures and Functions
  PROCEDURE raise_error(p_code IN PLS_INTEGER, p_detail IN VARCHAR2 DEFAULT NULL);
  PROCEDURE set_maintenance_mode(p_on IN BOOLEAN);
  FUNCTION is_maintenance_mode RETURN BOOLEAN;
END trg_support_pkg;
/

CREATE OR REPLACE PACKAGE BODY trg_support_pkg IS
  -- Private variable for maintenance mode
  g_maintenance_mode BOOLEAN := FALSE;

  -- Private function to return standard error text
  FUNCTION get_error_text(p_code IN PLS_INTEGER) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE p_code
      WHEN c_err_invalid_student THEN 'Invalid student data'
      WHEN c_err_student_not_active THEN 'Student is not active'
      WHEN c_err_course_full THEN 'Course is full'
      WHEN c_err_invalid_score THEN 'Invalid score'
      WHEN c_err_grade_change THEN 'Cannot change grade without changing score'
      WHEN c_err_course_in_use THEN 'Course has enrollments and cannot be deleted'
      WHEN c_err_capacity_too_low THEN 'New max_students is lower than current active enrollments'
      WHEN c_err_maintenance_mode THEN 'System is in maintenance mode'
      WHEN c_err_gpa_too_low THEN 'Student GPA is too low for this course'
      ELSE 'Unknown database rule violation'
    END;
  END get_error_text;

  PROCEDURE raise_error(p_code IN PLS_INTEGER, p_detail IN VARCHAR2 DEFAULT NULL) IS
    v_msg VARCHAR2(400);
  BEGIN
    v_msg := get_error_text(p_code);
    IF p_detail IS NOT NULL THEN
      v_msg := v_msg || ': ' || p_detail;
    END IF;
    RAISE_APPLICATION_ERROR(p_code, v_msg);
  END raise_error;

  PROCEDURE set_maintenance_mode(p_on IN BOOLEAN) IS
  BEGIN
    g_maintenance_mode := p_on;
  END set_maintenance_mode;

  FUNCTION is_maintenance_mode RETURN BOOLEAN IS
  BEGIN
    RETURN g_maintenance_mode;
  END is_maintenance_mode;
END trg_support_pkg;
/
SHOW ERRORS