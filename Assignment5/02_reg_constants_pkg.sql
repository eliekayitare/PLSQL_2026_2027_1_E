-- PACKAGE : reg_constants_pkg  (SPECIFICATION ONLY - no body)
-- Purpose : holds every fixed value of the Registrar Module
--           (grade boundaries, score range, GPA formula, tuition rate,
--           status values, log action names) so each is defined ONCE.
-- Public  : c_grade_a_min, c_grade_b_min, c_grade_c_min, c_grade_d_min,
--           c_pass_mark, c_min_score, c_max_score, c_score_step,
--           c_gpa_divisor, c_gpa_max, c_min_gpa_advanced, c_advanced_level,
--           c_tuition_per_credit, c_student_active, c_enrollment_active,
--           c_act_enroll, c_act_enroll_rejected, c_act_score,
--           c_act_score_rejected, c_act_gpa_update
-- Author  : Samuella | ID: 28288
SET SERVEROUTPUT ON;

CREATE OR REPLACE PACKAGE reg_constants_pkg AS

    c_grade_a_min        CONSTANT NUMBER := 90;
    c_grade_b_min        CONSTANT NUMBER := 80;
    c_grade_c_min        CONSTANT NUMBER := 70;
    c_grade_d_min        CONSTANT NUMBER := 60;

    c_pass_mark          CONSTANT NUMBER := 60;

    c_min_score          CONSTANT NUMBER := 0;
    c_max_score          CONSTANT NUMBER := 100;
    c_score_step         CONSTANT NUMBER := 0.5;

    c_gpa_divisor        CONSTANT NUMBER := 25;
    c_gpa_max            CONSTANT NUMBER := 4;

    c_advanced_level     CONSTANT NUMBER := 500;
    c_min_gpa_advanced   CONSTANT NUMBER := 3.0;

    c_tuition_per_credit CONSTANT NUMBER := 150000;

    c_student_active     CONSTANT VARCHAR2(20) := 'Active';
    c_enrollment_active  CONSTANT VARCHAR2(20) := 'Active';

    c_act_enroll          CONSTANT VARCHAR2(30) := 'ENROLL';
    c_act_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_act_score           CONSTANT VARCHAR2(30) := 'SCORE';
    c_act_score_rejected  CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_act_gpa_update      CONSTANT VARCHAR2(30) := 'GPA_UPDATE';

END reg_constants_pkg;
/

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REG_CONSTANTS_PKG'
ORDER BY object_type;

BEGIN
    DBMS_OUTPUT.PUT_LINE('Grade A from : ' || reg_constants_pkg.c_grade_a_min);
    DBMS_OUTPUT.PUT_LINE('Score range  : ' || reg_constants_pkg.c_min_score || ' to ' || reg_constants_pkg.c_max_score
                         || ' (step ' || reg_constants_pkg.c_score_step || ')');
    DBMS_OUTPUT.PUT_LINE('GPA formula  : average / ' || reg_constants_pkg.c_gpa_divisor
                         || ', max ' || reg_constants_pkg.c_gpa_max);
    DBMS_OUTPUT.PUT_LINE('Tuition/credit: RWF ' || TO_CHAR(reg_constants_pkg.c_tuition_per_credit, '999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Active status: ' || reg_constants_pkg.c_student_active);
    DBMS_OUTPUT.PUT_LINE('Log actions  : ' || reg_constants_pkg.c_act_enroll || ', '
                         || reg_constants_pkg.c_act_enroll_rejected || ', '
                         || reg_constants_pkg.c_act_score || ', '
                         || reg_constants_pkg.c_act_score_rejected || ', '
                         || reg_constants_pkg.c_act_gpa_update);
END;
/
