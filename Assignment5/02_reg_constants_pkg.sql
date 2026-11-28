SET SERVEROUTPUT ON;
-- ============================================================
-- PACKAGE : reg_constants_pkg
-- Purpose : Stores all fixed values used by Registrar Module 2.0
-- Public  : Grade boundaries, score limits, GPA rules,
--           tuition rate, statuses and log action names.
-- Author  : [SHEMA CEDRIC]  ID  : [29545]
-- ============================================================

CREATE OR REPLACE PACKAGE reg_constants_pkg AS
    c_grade_a_min CONSTANT NUMBER := 90;
    c_grade_b_min CONSTANT NUMBER := 80;
    c_grade_c_min CONSTANT NUMBER := 70;
    c_grade_d_min CONSTANT NUMBER := 60;
    c_pass_mark CONSTANT NUMBER := 60;
    c_score_min CONSTANT NUMBER := 0;
    c_score_max CONSTANT NUMBER := 100;
    c_score_rounding_step CONSTANT NUMBER := 0.5;
    c_gpa_divisor CONSTANT NUMBER := 25;
    c_gpa_max CONSTANT NUMBER := 4;
    c_500_min_gpa CONSTANT NUMBER := 3.0;
    c_tuition_per_credit CONSTANT NUMBER := 150000;
    c_status_active CONSTANT VARCHAR2(20) := 'Active';
    c_log_enroll CONSTANT VARCHAR2(30) := 'ENROLL';
    c_log_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_log_score CONSTANT VARCHAR2(30) := 'SCORE';
    c_log_score_rejected CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_log_gpa_update CONSTANT VARCHAR2(30) := 'GPA_UPDATE';

END;
/

-- ============================================================
-- TEST: CHECK PACKAGE COMPILATION
-- ============================================================

BEGIN
    DBMS_OUTPUT.PUT_LINE(
        'Grade A starts at: ' ||
        reg_constants_pkg.c_grade_a_min
    );

    DBMS_OUTPUT.PUT_LINE(
        'Tuition per credit: ' ||
        reg_constants_pkg.c_tuition_per_credit
    );

    DBMS_OUTPUT.PUT_LINE(
        'Maximum GPA: ' ||
        reg_constants_pkg.c_gpa_max
    );
END;
/
-- ============================================================
-- END OF PHASE 1
-- ============================================================