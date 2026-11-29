-- ===========================================
-- PACKAGE : reg_constants_pkg   (specification only, no body)
-- Purpose : the single place for every fixed value of the Registrar
--           Module (R5, R6, R7, R4, R10, status names, log actions)
-- Public  : c_grade_a_min, c_grade_b_min, c_grade_c_min, c_grade_d_min,
--           c_pass_mark, c_min_score, c_max_score, c_score_step,
--           c_gpa_divisor, c_gpa_max, c_gpa_decimals, c_min_gpa_500,
--           c_advanced_level, c_tuition_per_credit,
--           c_student_active, c_enrollment_active,
--           c_act_enroll, c_act_enroll_rejected, c_act_score,
--           c_act_score_rejected, c_act_gpa_update
-- Author  : SINGIZWA Benitha | ID: 27908
-- ===========================================
SET SERVEROUTPUT ON SIZE UNLIMITED

CREATE OR REPLACE PACKAGE reg_constants_pkg AS

  -- R6: lower bound of each letter grade (below c_grade_d_min is an F)
  c_grade_a_min        CONSTANT NUMBER       := 90;
  c_grade_b_min        CONSTANT NUMBER       := 80;
  c_grade_c_min        CONSTANT NUMBER       := 70;
  c_grade_d_min        CONSTANT NUMBER       := 60;
  c_pass_mark          CONSTANT NUMBER       := 60;

  -- R5: valid score range and rounding step
  c_min_score          CONSTANT NUMBER       := 0;
  c_max_score          CONSTANT NUMBER       := 100;
  c_score_step         CONSTANT NUMBER       := 0.5;

  -- R7: GPA = average score / c_gpa_divisor, rounded, never above c_gpa_max
  c_gpa_divisor        CONSTANT NUMBER       := 25;
  c_gpa_max            CONSTANT NUMBER       := 4;
  c_gpa_decimals       CONSTANT PLS_INTEGER  := 2;

  -- R4: 500-level courses (first digit of the course number) need this GPA
  c_advanced_level     CONSTANT VARCHAR2(1)  := '5';
  c_min_gpa_500        CONSTANT NUMBER       := 3.0;

  -- R10: tuition in RWF per credit
  c_tuition_per_credit CONSTANT NUMBER       := 150000;

  -- Status values used by the module (R1, R3, R10)
  c_student_active     CONSTANT VARCHAR2(20) := 'Active';
  c_enrollment_active  CONSTANT VARCHAR2(20) := 'Active';

  -- R8: the five action names allowed in REGISTRAR_LOG
  c_act_enroll          CONSTANT VARCHAR2(30) := 'ENROLL';
  c_act_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
  c_act_score           CONSTANT VARCHAR2(30) := 'SCORE';
  c_act_score_rejected  CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
  c_act_gpa_update      CONSTANT VARCHAR2(30) := 'GPA_UPDATE';

END reg_constants_pkg;
/

SHOW ERRORS

-- Proof: the constants can be read from PL/SQL (package constants cannot be
-- selected directly in plain SQL, only inside PL/SQL code).
BEGIN
  DBMS_OUTPUT.PUT_LINE('Grade bounds A/B/C/D : ' || reg_constants_pkg.c_grade_a_min || '/' ||
                       reg_constants_pkg.c_grade_b_min || '/' ||
                       reg_constants_pkg.c_grade_c_min || '/' ||
                       reg_constants_pkg.c_grade_d_min);
  DBMS_OUTPUT.PUT_LINE('Score range / step   : ' || reg_constants_pkg.c_min_score || ' to ' ||
                       reg_constants_pkg.c_max_score || ' / ' || reg_constants_pkg.c_score_step);
  DBMS_OUTPUT.PUT_LINE('GPA divisor / max    : ' || reg_constants_pkg.c_gpa_divisor || ' / ' ||
                       reg_constants_pkg.c_gpa_max);
  DBMS_OUTPUT.PUT_LINE('Min GPA for 500-level: ' || reg_constants_pkg.c_min_gpa_500);
  DBMS_OUTPUT.PUT_LINE('Tuition per credit   : ' || reg_constants_pkg.c_tuition_per_credit);
  DBMS_OUTPUT.PUT_LINE('Status               : ' || reg_constants_pkg.c_student_active);
  DBMS_OUTPUT.PUT_LINE('Log actions          : ' || reg_constants_pkg.c_act_enroll || ', ' ||
                       reg_constants_pkg.c_act_enroll_rejected || ', ' ||
                       reg_constants_pkg.c_act_score || ', ' ||
                       reg_constants_pkg.c_act_score_rejected || ', ' ||
                       reg_constants_pkg.c_act_gpa_update);
END;
/

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REG_CONSTANTS_PKG'
ORDER  BY object_type;
