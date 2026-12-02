
CREATE OR REPLACE PACKAGE reg_constants_pkg AS
    c_grade_a_min        CONSTANT NUMBER := 90;
    c_grade_b_min        CONSTANT NUMBER := 80;
    c_grade_c_min        CONSTANT NUMBER := 70;
    c_grade_d_min        CONSTANT NUMBER := 60;
    c_pass_mark          CONSTANT NUMBER := 60;

    c_score_min          CONSTANT NUMBER := 0;
    c_score_max          CONSTANT NUMBER := 100;
    c_round_step         CONSTANT NUMBER := 0.5;

    c_gpa_divisor        CONSTANT NUMBER := 25;
    c_gpa_max            CONSTANT NUMBER := 4;
    c_grad_min_gpa       CONSTANT NUMBER := 3.0;

    c_tuition_per_credit CONSTANT NUMBER := 150000;

    c_status_active      CONSTANT VARCHAR2(20) := 'Active';

    c_act_enroll         CONSTANT VARCHAR2(30) := 'ENROLL';
    c_act_enroll_rej     CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_act_score          CONSTANT VARCHAR2(30) := 'SCORE';
    c_act_score_rej      CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_act_gpa_update     CONSTANT VARCHAR2(30) := 'GPA_UPDATE';
END reg_constants_pkg;
/