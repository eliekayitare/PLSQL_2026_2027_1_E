-- ===========================================
-- PACKAGE : reg_util_pkg
-- Purpose : Shared read-only utility functions,
--           overloading, and formatting (R5, R6, R10)
-- Public  : letter_grade, round_score,
--           student_name (2 versions),
--           seats_left (2 versions), format_rwf
-- Author  : SEBATWARE Bonny | ID: 28321
-- ===========================================


CREATE OR REPLACE PACKAGE reg_util_pkg AS
FUNCTION letter_grade(
        p_score IN NUMBER
    ) 
    RETURN VARCHAR2;

FUNCTION round_score(
        p_score IN NUMBER
    ) 
 RETURN NUMBER;

FUNCTION student_name(
        p_student_id IN NUMBER
    ) 
    RETURN VARCHAR2;
FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name  IN VARCHAR2
    ) 
RETURN VARCHAR2;

    FUNCTION seats_left(
        p_course_id IN NUMBER
    ) 
    
RETURN NUMBER;

 FUNCTION seats_left(
        p_course_code IN VARCHAR2
    ) 
    
RETURN NUMBER;
FUNCTION format_rwf(
        p_amount IN NUMBER
    ) 
    
 RETURN VARCHAR2;

END reg_util_pkg;
/


