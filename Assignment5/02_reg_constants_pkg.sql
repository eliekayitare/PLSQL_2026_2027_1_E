-- ===========================================
-- PACKAGE : reg_constants_pkg (specification only, no body)
-- Purpose : every fixed value of the Registrar Module (R1-R10)
-- Public  : c_grade_a_min, c_grade_b_min, c_grade_c_min,
--           c_grade_d_min, c_pass_mark, c_score_min, c_score_max,
--           c_score_step, c_gpa_divisor, c_gpa_max, c_min_gpa_500,
--           c_advanced_level, c_tuition_per_credit,
--           c_student_active, c_enroll_active, c_act_enroll,
--           c_act_enroll_rejected, c_act_score, c_act_score_rejected,
--           c_act_gpa_update
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================
CREATE OR REPLACE PACKAGE reg_constants_pkg AS
  -- R6: lower bound of each letter grade
  c_grade_a_min        CONSTANT NUMBER := 90;
  c_grade_b_min        CONSTANT NUMBER := 80;
  c_grade_c_min        CONSTANT NUMBER := 70;
  c_grade_d_min        CONSTANT NUMBER := 60;
  c_pass_mark          CONSTANT NUMBER := 60;

  -- R5: score range and rounding step
  c_score_min          CONSTANT NUMBER := 0;
  c_score_max          CONSTANT NUMBER := 100;
  c_score_step         CONSTANT NUMBER := 0.5;

  -- R7: GPA formula
  c_gpa_divisor        CONSTANT NUMBER := 25;
  c_gpa_max            CONSTANT NUMBER := 4;

  -- R4: 500-level courses and their minimum GPA
  c_advanced_level     CONSTANT NUMBER := 500;
  c_min_gpa_500        CONSTANT NUMBER := 3.0;

  -- R10: tuition
  c_tuition_per_credit CONSTANT NUMBER := 150000;

  -- R1 / R3: status values
  c_student_active     CONSTANT VARCHAR2(20) := 'Active';
  c_enroll_active      CONSTANT VARCHAR2(20) := 'Active';

  -- R8: log action names
  c_act_enroll          CONSTANT VARCHAR2(30) := 'ENROLL';
  c_act_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
  c_act_score           CONSTANT VARCHAR2(30) := 'SCORE';
  c_act_score_rejected  CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
  c_act_gpa_update      CONSTANT VARCHAR2(30) := 'GPA_UPDATE';
END reg_constants_pkg;
/
