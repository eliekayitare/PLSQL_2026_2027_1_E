-- =========================================================================
-- PACKAGE: reg_util_pkg
-- Purpose: Shared pure helper functions and overloaded routines (R3, R5, R6)
-- Public : letter_grade, round_score, student_name (x2), seats_left (x2),
--          format_rwf
-- Author : Patrick NIYONKURU | ID: 20251SEN018
-- =========================================================================

CREATE OR REPLACE PACKAGE reg_util_pkg IS
FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2;
FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER;
    
-- Overloaded student_name functions
FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2;
FUNCTION student_name(p_first_name IN VARCHAR2, p_last_name IN VARCHAR2) RETURN VARCHAR2;
    
-- Overloaded seats_left functions
FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER;
FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER;
    
FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2;
END reg_util_pkg;
/

CREATE OR REPLACE PACKAGE BODY reg_util_pkg IS

-- Purpose: Converts numeric score to letter grade using reg_constants_pkg (R6)
-- Params : p_score IN NUMBER
FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2 IS
BEGIN
IF p_score IS NULL THEN
RETURN NULL;
ELSIF p_score >= reg_constants_pkg.c_grade_a_min THEN
RETURN 'A';
ELSIF p_score >= reg_constants_pkg.c_grade_b_min THEN
RETURN 'B';
ELSIF p_score >= reg_constants_pkg.c_grade_c_min THEN
RETURN 'C';
ELSIF p_score >= reg_constants_pkg.c_grade_d_min THEN
RETURN 'D';
ELSE
RETURN 'F';
END IF;
END letter_grade;

-- Purpose: Rounds score to nearest step defined in reg_constants_pkg (R5)
-- Params : p_score IN NUMBER
FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER IS
v_factor NUMBER;
BEGIN
IF p_score IS NULL THEN
RETURN NULL;
END IF;
v_factor := 1 / reg_constants_pkg.c_score_round_step;
RETURN ROUND(p_score * v_factor) / v_factor;
END round_score;

-- Purpose: Version 1 - Looks up student full name by ID
-- Params : p_student_id IN NUMBER
FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2 IS
v_first students.first_name%TYPE;
v_last  students.last_name%TYPE;
BEGIN
SELECT first_name, last_name INTO v_first, v_last FROM students WHERE student_id = p_student_id;
RETURN student_name(v_first, v_last);
EXCEPTION
WHEN NO_DATA_FOUND THEN
RETURN 'Unknown student';
END student_name;

-- Purpose: Version 2 - Formats first and last name cleanly in proper case
 -- Params : p_first_name IN VARCHAR2, p_last_name IN VARCHAR2
FUNCTION student_name(p_first_name IN VARCHAR2, p_last_name IN VARCHAR2) RETURN VARCHAR2 IS
BEGIN
RETURN INITCAP(TRIM(p_first_name)) || ' ' || INITCAP(TRIM(p_last_name));
END student_name;

-- Purpose: Version 1 - Calculates remaining seats by course ID (R3)
-- Params : p_course_id IN NUMBER
FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER IS
v_max      courses.max_students%TYPE;
 v_enrolled NUMBER;
BEGIN
SELECT max_students INTO v_max FROM courses WHERE course_id = p_course_id;
SELECT COUNT(*) INTO v_enrolled FROM enrollments WHERE course_id = p_course_id AND status = reg_constants_pkg.c_status_active;
RETURN v_max - v_enrolled;
EXCEPTION
WHEN NO_DATA_FOUND THEN
RETURN NULL;
END seats_left;

-- Purpose: Version 2 - Looks up course ID by code and delegates to Version 1
 -- Params : p_course_code IN VARCHAR2
FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER IS
v_course_id courses.course_id%TYPE;
BEGIN
SELECT course_id INTO v_course_id FROM courses WHERE UPPER(course_code) = UPPER(TRIM(p_course_code));
RETURN seats_left(v_course_id);
EXCEPTION
WHEN NO_DATA_FOUND THEN
RETURN NULL;
END seats_left;

-- Purpose: Formats numeric currency amount as 'RWF X,XXX,XXX'
-- Params : p_amount IN NUMBER
FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2 IS
BEGIN
IF p_amount IS NULL THEN
RETURN 'RWF 0';
END IF;
RETURN 'RWF ' || TRIM(TO_CHAR(p_amount, '999,999,999,990'));
END format_rwf;
END reg_util_pkg;
/

/*
OVERLOADING EXPLANATION:
Oracle resolves overloaded subprograms at compile time by examining the signature 
(the number of parameters, their data type families, and parameter order). 
- student_name(1001) passes 1 NUMBER -> matches Version 1.
- student_name('alice', 'johnson') passes 2 VARCHAR2s -> matches Version 2.
- seats_left(103) passes 1 NUMBER -> matches Version 1.
- seats_left('CS202') passes 1 VARCHAR2 -> matches Version 2.
Two versions that both accept a single NUMBER parameter would cause a compilation 
or runtime ambiguity error (PLS-00307: too many declarations of '...' match this call) 
because Oracle cannot distinguish which routine to invoke from the argument type alone.
*/

-- Prove all functions work inside a SQL SELECT statement
SELECT 
c.course_code,reg_util_pkg.seats_left(c.course_id) AS seats_by_id,reg_util_pkg.seats_left(c.course_code) AS seats_by_code,reg_util_pkg.round_score(87.3) AS rounded_test,reg_util_pkg.letter_grade(87.3) AS grade_test,reg_util_pkg.student_name(1001) AS name_by_id,
reg_util_pkg.student_name('  alice ', ' johnson ') AS name_by_parts,reg_util_pkg.format_rwf(1500000) AS formatted_tuition FROM courses c WHERE c.course_id = 103;