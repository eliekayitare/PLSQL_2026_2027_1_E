-- ===========================================
-- PACKAGE : reg_util_pkg
-- Purpose : Shared utility functions
-- Public :
-- letter_grade
-- round_score
-- student_name (2 versions)
-- seats_left (2 versions)
-- format_rwf
-- Author : Cyusa Salim  ID: 29677
-- ===========================================
CREATE OR REPLACE PACKAGE reg_util_pkg IS

    FUNCTION letter_grade(
        p_score NUMBER
    ) RETURN VARCHAR2;

    FUNCTION round_score(
        p_score NUMBER
    ) RETURN NUMBER;

    FUNCTION student_name(
        p_student_id NUMBER
    ) RETURN VARCHAR2;

    FUNCTION student_name(
        p_first_name VARCHAR2,
        p_last_name VARCHAR2
    ) RETURN VARCHAR2;

    FUNCTION seats_left(
        p_course_id NUMBER
    ) RETURN NUMBER;

    FUNCTION seats_left(
        p_course_code VARCHAR2
    ) RETURN NUMBER;

    FUNCTION format_rwf(
        p_amount NUMBER
    ) RETURN VARCHAR2;

END reg_util_pkg;
/

--Package body
CREATE OR REPLACE PACKAGE BODY reg_util_pkg IS
 
FUNCTION letter_grade(
p_score NUMBER
) RETURN VARCHAR2
IS
BEGIN
 
IF p_score >= 90 THEN
RETURN 'A';
ELSIF p_score >= 80 THEN
RETURN 'B';
ELSIF p_score >= 70 THEN
RETURN 'C';
ELSIF p_score >= 60 THEN
RETURN 'D';
ELSE
RETURN 'F';
END IF;
 
END letter_grade;
  
FUNCTION round_score(
p_score NUMBER
) RETURN NUMBER
IS
BEGIN
RETURN ROUND(p_score * 2) / 2;
END round_score;
  
FUNCTION student_name(
p_student_id NUMBER
) RETURN VARCHAR2
IS
BEGIN
RETURN 'Student-' || p_student_id;
END student_name;
  
FUNCTION student_name(
p_first_name VARCHAR2,
p_last_name VARCHAR2
) RETURN VARCHAR2
IS
BEGIN
RETURN INITCAP(
p_first_name || ' ' || p_last_name
);
END student_name;
 
FUNCTION seats_left(
p_course_id NUMBER
) RETURN NUMBER
IS
BEGIN
RETURN 0;
END seats_left;
 
FUNCTION seats_left(
p_course_code VARCHAR2
) RETURN NUMBER
IS
BEGIN
RETURN 0;
END seats_left; 

FUNCTION format_rwf(
p_amount NUMBER
) RETURN VARCHAR2
IS
BEGIN
RETURN 'RWF ' || TO_CHAR(p_amount);
END format_rwf;
 
END reg_util_pkg;
/


--Package specification verification
CREATE OR REPLACE PACKAGE reg_util_pkg IS
    FUNCTION letter_grade(
        p_score NUMBER
    ) RETURN VARCHAR2;
END reg_util_pkg;
/

--Package body verification
CREATE OR REPLACE PACKAGE BODY reg_util_pkg IS
    FUNCTION letter_grade(
        p_score NUMBER
    ) RETURN VARCHAR2
    IS
    BEGIN
        RETURN 'A';
    END letter_grade;
END reg_util_pkg;
/
