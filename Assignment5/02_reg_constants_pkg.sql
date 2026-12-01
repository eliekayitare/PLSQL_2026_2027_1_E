-- ===========================================
-- PACKAGE : reg_constants_pkg
-- Purpose : Shared values for registrar rules R1-R8 and R10
-- Public  : Grade boundaries and letters, pass mark,
--           score range and rounding step, GPA settings,
--           500-level course threshold, tuition rate,
--           Active statuses, and log actions
-- Author  : Ghislaine Isimbi | ID: 28036
-- ===========================================

CREATE OR REPLACE PACKAGE reg_constants_pkg AS
    -- Grade boundaries and pass mark
    c_grade_a_min CONSTANT NUMBER := 90;
    c_grade_b_min CONSTANT NUMBER := 80;
    c_grade_c_min CONSTANT NUMBER := 70;
    c_pass_mark   CONSTANT NUMBER := 60;
    c_grade_d_min CONSTANT NUMBER := c_pass_mark;

    -- Letter grades
    c_grade_a CONSTANT VARCHAR2(1) := 'A';
    c_grade_b CONSTANT VARCHAR2(1) := 'B';
    c_grade_c CONSTANT VARCHAR2(1) := 'C';
    c_grade_d CONSTANT VARCHAR2(1) := 'D';
    c_grade_f CONSTANT VARCHAR2(1) := 'F';

    -- Score and GPA rules
    c_score_min       CONSTANT NUMBER := 0;
    c_score_max       CONSTANT NUMBER := 100;
    c_score_step      CONSTANT NUMBER := 0.5;
    c_gpa_divisor     CONSTANT NUMBER := 25;
    c_gpa_max         CONSTANT NUMBER := 4;
    c_gpa_decimals    CONSTANT PLS_INTEGER := 2;
    c_advanced_level  CONSTANT PLS_INTEGER := 500;
    c_min_gpa_500     CONSTANT NUMBER := 3.0;

    -- Tuition and statuses
    c_tuition_per_credit CONSTANT NUMBER := 150000;
    c_student_active     CONSTANT VARCHAR2(20) := 'Active';
    c_enrollment_active  CONSTANT VARCHAR2(20) := 'Active';

    -- Registrar log actions
    c_action_enroll          CONSTANT VARCHAR2(30) := 'ENROLL';
    c_action_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_action_score           CONSTANT VARCHAR2(30) := 'SCORE';
    c_action_score_rejected  CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_action_gpa_update      CONSTANT VARCHAR2(30) := 'GPA_UPDATE';
END reg_constants_pkg;
/

-- Verify the package specification
SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REG_CONSTANTS_PKG'
  AND object_type = 'PACKAGE';