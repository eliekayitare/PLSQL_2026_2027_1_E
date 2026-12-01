-- ===========================================
-- PACKAGE : reg_constants_pkg
-- Purpose : Store shared constants for the
--           Registrar Module 2.0
-- Public  : Grade, score, GPA, tuition,
--           status and log action constants
-- ===========================================

CREATE OR REPLACE PACKAGE reg_constants_pkg IS

    -- Grade boundaries
    c_grade_a       CONSTANT NUMBER := 90;
    c_grade_b       CONSTANT NUMBER := 80;
    c_grade_c       CONSTANT NUMBER := 70;
    c_grade_d       CONSTANT NUMBER := 60;
    c_pass_mark     CONSTANT NUMBER := 60;

    -- Score limits and rounding
    c_score_min     CONSTANT NUMBER := 0;
    c_score_max     CONSTANT NUMBER := 100;
    c_round_step    CONSTANT NUMBER := 0.5;

    -- GPA values
    c_gpa_divisor   CONSTANT NUMBER := 25;
    c_gpa_max       CONSTANT NUMBER := 4;
    c_min_gpa_500   CONSTANT NUMBER := 3.0;

    -- Tuition
    c_tuition_rate  CONSTANT NUMBER := 150000;

    -- Status values
    c_student_active    CONSTANT VARCHAR2(20) := 'Active';
    c_enrollment_active CONSTANT VARCHAR2(20) := 'Active';

    -- Log action names
    c_log_enroll         CONSTANT VARCHAR2(30) := 'ENROLL';
    c_log_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_log_score          CONSTANT VARCHAR2(30) := 'SCORE';
    c_log_score_rejected CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_log_gpa_update     CONSTANT VARCHAR2(30) := 'GPA_UPDATE';

END reg_constants_pkg;
/



SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REG_CONSTANTS_PKG';

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REG_CONSTANTS_PKG';


SET LINESIZE 150;

COLUMN object_name FORMAT A25;
COLUMN object_type FORMAT A15;
COLUMN status FORMAT A10;

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REG_CONSTANTS_PKG';