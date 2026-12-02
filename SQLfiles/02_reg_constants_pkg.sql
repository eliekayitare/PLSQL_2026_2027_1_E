
SET SERVEROUTPUT ON



CREATE OR REPLACE PACKAGE reg_constants_pkg IS

    -- R6: lowest score for each letter grade
    c_grade_a      CONSTANT NUMBER := 90;
    c_grade_b      CONSTANT NUMBER := 80;
    c_grade_c      CONSTANT NUMBER := 70;
    c_grade_d      CONSTANT NUMBER := 60;
    c_pass_mark    CONSTANT NUMBER := 60;   

    -- R5: allowed score range and rounding step
    c_score_min    CONSTANT NUMBER := 0;
    c_score_max    CONSTANT NUMBER := 100;
    c_score_step   CONSTANT NUMBER := 0.5;

    -- R7: GPA formula
    c_gpa_divisor  CONSTANT NUMBER := 25;
    c_gpa_max      CONSTANT NUMBER := 4;
    c_gpa_decimals CONSTANT NUMBER := 2;    

    -- R4: 500-level courses need a minimum GPA
    c_advanced_level   CONSTANT NUMBER := 5;    
    c_min_gpa_advanced CONSTANT NUMBER := 3.0;

    -- R10: tuition per credit, in RWF
    c_tuition_per_credit CONSTANT NUMBER := 150000;
    c_currency           CONSTANT VARCHAR2(3) := 'RWF';

    -- R1 / R3: status value used for students and enrollments
    c_status_active CONSTANT VARCHAR2(20) := 'Active';

    -- R8: the five action names allowed in REGISTRAR_LOG
    c_act_enroll     CONSTANT VARCHAR2(30) := 'ENROLL';
    c_act_enroll_rej CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_act_score      CONSTANT VARCHAR2(30) := 'SCORE';
    c_act_score_rej  CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_act_gpa_update CONSTANT VARCHAR2(30) := 'GPA_UPDATE';

END reg_constants_pkg;
/

-- read some constants from a PL/SQL block
BEGIN
    DBMS_OUTPUT.PUT_LINE('A from    : ' || reg_constants_pkg.c_grade_a);
    DBMS_OUTPUT.PUT_LINE('Step      : ' || reg_constants_pkg.c_score_step);
    DBMS_OUTPUT.PUT_LINE('Tuition   : ' || reg_constants_pkg.c_tuition_per_credit);
    
    DBMS_OUTPUT.PUT_LINE('Status    : ' || reg_constants_pkg.c_status_active);
    DBMS_OUTPUT.PUT_LINE('Log action: ' || reg_constants_pkg.c_act_gpa_update);
END;
/

--  only a PACKAGE row should exist, no PACKAGE BODY
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REG_CONSTANTS_PKG';