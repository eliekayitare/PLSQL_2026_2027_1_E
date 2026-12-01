-- ===========================================
-- PACKAGE : reg_constants_pkg
-- Purpose : every fixed value of the Registrar Module, defined once
--           (grade bounds, score range, GPA formula, tuition rate,
--           status names and log action names) - specification only
-- Public  : c_grade_a_min, c_grade_b_min, c_grade_c_min, c_grade_d_min,
--           c_pass_mark, c_letter_a .. c_letter_f,
--           c_score_min, c_score_max, c_score_step,
--           c_gpa_divisor, c_gpa_max, c_gpa_decimals,
--           c_min_gpa_500_level, c_restricted_level, c_level_size,
--           c_tuition_per_credit, c_currency,
--           c_student_active, c_enrollment_active, c_unknown_student,
--           c_log_enroll, c_log_enroll_rejected, c_log_score,
--           c_log_score_rejected, c_log_gpa_update
-- Author  : Abijuru Annabelle Marie Pierre | ID: 28929
-- ===========================================

CREATE OR REPLACE PACKAGE reg_constants_pkg IS

    c_grade_a_min          CONSTANT NUMBER := 90;
    c_grade_b_min          CONSTANT NUMBER := 80;
    c_grade_c_min          CONSTANT NUMBER := 70;
    c_grade_d_min          CONSTANT NUMBER := 60;
    c_pass_mark            CONSTANT NUMBER := 60;

    c_letter_a             CONSTANT VARCHAR2(1) := 'A';
    c_letter_b             CONSTANT VARCHAR2(1) := 'B';
    c_letter_c             CONSTANT VARCHAR2(1) := 'C';
    c_letter_d             CONSTANT VARCHAR2(1) := 'D';
    c_letter_f             CONSTANT VARCHAR2(1) := 'F';

    c_score_min            CONSTANT NUMBER := 0;
    c_score_max            CONSTANT NUMBER := 100;
    c_score_step           CONSTANT NUMBER := 0.5;

    c_gpa_divisor          CONSTANT NUMBER := 25;
    c_gpa_max              CONSTANT NUMBER := 4;
    c_gpa_decimals         CONSTANT PLS_INTEGER := 2;

    c_min_gpa_500_level    CONSTANT NUMBER := 3.0;
    c_restricted_level     CONSTANT NUMBER := 500;
    c_level_size           CONSTANT NUMBER := 100;

    c_tuition_per_credit   CONSTANT NUMBER := 150000;
    c_currency             CONSTANT VARCHAR2(3) := 'RWF';

    c_student_active       CONSTANT VARCHAR2(20) := 'Active';
    c_enrollment_active    CONSTANT VARCHAR2(20) := 'Active';
    c_unknown_student      CONSTANT VARCHAR2(30) := 'Unknown student';

    c_log_enroll           CONSTANT VARCHAR2(30) := 'ENROLL';
    c_log_enroll_rejected  CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_log_score            CONSTANT VARCHAR2(30) := 'SCORE';
    c_log_score_rejected   CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_log_gpa_update       CONSTANT VARCHAR2(30) := 'GPA_UPDATE';

END reg_constants_pkg;
/
SHOW ERRORS PACKAGE reg_constants_pkg

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REG_CONSTANTS_PKG';