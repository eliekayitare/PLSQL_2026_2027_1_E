CREATE OR REPLACE PACKAGE reg_constants_pkg IS

    c_grade_a       CONSTANT NUMBER := 90;
    c_grade_b       CONSTANT NUMBER := 80;
    c_grade_c       CONSTANT NUMBER := 70;
    c_grade_d       CONSTANT NUMBER := 60;
    c_pass_mark     CONSTANT NUMBER := 60;

    c_score_min     CONSTANT NUMBER := 0;
    c_score_max     CONSTANT NUMBER := 100;
    c_round_step    CONSTANT NUMBER := 0.5;

    c_gpa_divisor   CONSTANT NUMBER := 25;
    c_gpa_max       CONSTANT NUMBER := 4;
    c_gpa_500_min   CONSTANT NUMBER := 3.0;

    c_tuition_rate  CONSTANT NUMBER := 150000;

    c_active_status CONSTANT VARCHAR2(20) := 'Active';

    c_log_enroll          CONSTANT VARCHAR2(30) := 'ENROLL';
    c_log_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_log_score           CONSTANT VARCHAR2(30) := 'SCORE';
    c_log_score_rejected  CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_log_gpa_update      CONSTANT VARCHAR2(30) := 'GPA_UPDATE';

END reg_constants_pkg;
/

SELECT OBJECT_NAME, OBJECT_TYPE, STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'REG_CONSTANTS_PKG'
ORDER BY OBJECT_TYPE;
