-- ===========================================
-- PACKAGE : reg_constants_pkg
-- Purpose : Central constants for grade thresholds,
--           score rounding, GPA rules, tuition rate,
--           status values, and log actions (R1-R10)
-- Public  : c_grade_a_min, c_grade_b_min,
--           c_grade_c_min, c_grade_d_min,
--           c_pass_mark, c_score_min, c_score_max,
--           c_score_round_step, c_gpa_divisor,
--           c_gpa_max, c_min_gpa_500_level,
--           c_tuition_per_credit, c_status_active,
--           c_log_enroll, c_log_enroll_rejected,
--           c_log_score, c_log_score_rejected,
--           c_log_gpa_update
-- Author  : SEBATWARE Bonny | ID: 28321
-- ===========================================
CREATE OR REPLACE PACKAGE reg_constants_pkg AS

c_grade_a_min         CONSTANT NUMBER(5,2)  := 90;
c_grade_b_min         CONSTANT NUMBER(5,2)  := 80;
c_grade_c_min         CONSTANT NUMBER(5,2)  := 70;
c_grade_d_min         CONSTANT NUMBER(5,2)  := 60;
c_pass_mark           CONSTANT NUMBER(5,2)  := 60;
c_score_min           CONSTANT NUMBER(5,2)  := 0;
c_score_max           CONSTANT NUMBER(5,2)  := 100;
  c_score_round_step    CONSTANT NUMBER(3,1)  := 0.5;
c_gpa_divisor         CONSTANT NUMBER(5,2)  := 25;
 c_gpa_max             CONSTANT NUMBER(3,2)  := 4.00;
 c_min_gpa_500_level   CONSTANT NUMBER(3,2)  := 3.00;
c_tuition_per_credit  CONSTANT NUMBER(10)   := 150000;
 c_status_active       CONSTANT VARCHAR2(20) := 'Active';
 c_log_enroll          CONSTANT VARCHAR2(30) := 'ENROLL';
  c_log_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
 c_log_score           CONSTANT VARCHAR2(30) := 'SCORE';
c_log_score_rejected  CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
 c_log_gpa_update      CONSTANT VARCHAR2(30) := 'GPA_UPDATE';

END reg_constants_pkg;
/

-- TO CHECK THE PACKAGE TYPE AND STATUS
SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REG_CONSTANTS_PKG';

