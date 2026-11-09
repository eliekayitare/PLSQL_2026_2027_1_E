/*
Purpose: Convert a student's score into a letter grade.
Parameter: p_score IN NUMBER - student's score.
Return: VARCHAR2 - letter grade.
Rules applied: R6.
Author: Ornella
Student ID: 29204
*/

CREATE OR REPLACE FUNCTION fn_letter_grade(
    p_score IN NUMBER
)
RETURN VARCHAR2
IS
BEGIN
    IF p_score IS NULL THEN
        RETURN NULL;
    ELSIF p_score >= 90 THEN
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
END;
/








/*
Purpose: Get a student's full name using student ID.
Parameter: p_student_id IN NUMBER.
Return: VARCHAR2 - student's full name.
Rules applied: None directly.
Author: Ornella
Student ID: 29204
*/

CREATE OR REPLACE FUNCTION fn_student_name(
    p_student_id IN NUMBER
)
RETURN VARCHAR2
IS
    v_name VARCHAR2(101);
BEGIN
    SELECT FIRST_NAME || ' ' || LAST_NAME
    INTO v_name
    FROM STUDENTS
    WHERE STUDENT_ID = p_student_id;

    RETURN v_name;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'Unknown student';
END;
/



/*
Purpose: Calculate the remaining seats in a course.
Parameter: p_course_id IN NUMBER.
Return: NUMBER - available seats, or NULL if course is missing.
Rules applied: R3.
Author: Ornella
Student ID: 29204
*/

CREATE OR REPLACE FUNCTION fn_seats_left(
    p_course_id IN NUMBER
)
RETURN NUMBER
IS
    v_max_students NUMBER;
    v_enrolled NUMBER;
BEGIN
    SELECT MAX_STUDENTS
    INTO v_max_students
    FROM COURSES
    WHERE COURSE_ID = p_course_id;

    SELECT COUNT(*)
    INTO v_enrolled
    FROM ENROLLMENTS
    WHERE COURSE_ID = p_course_id
    AND STATUS = 'Active';

    RETURN v_max_students - v_enrolled;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END;
/





/*
Purpose: Calculate the average score of a student.
Parameter: p_student_id IN NUMBER.
Return: NUMBER - average score rounded to 2 decimal places.
Rules applied: R7.
Author: Ornella
Student ID: 29204
*/

CREATE OR REPLACE FUNCTION fn_student_average(
    p_student_id IN NUMBER
)
RETURN NUMBER
IS
    v_average NUMBER;
BEGIN
    SELECT ROUND(AVG(SCORE), 2)
    INTO v_average
    FROM ENROLLMENTS
    WHERE STUDENT_ID = p_student_id
    AND SCORE IS NOT NULL;

    RETURN v_average;
END;
/




/*
Purpose: Check whether a student can enroll in a course.
Parameters:
p_student_id IN NUMBER - student's ID.
p_course_id IN NUMBER - course ID.
Return: VARCHAR2 - OK or the first reason for rejection.
Rules applied: R1, R2, R3, R4.
Author: Ornella
Student ID: 29204
*/

CREATE OR REPLACE FUNCTION fn_can_enroll(
    p_student_id IN NUMBER,
    p_course_id IN NUMBER
)
RETURN VARCHAR2
IS
    v_status VARCHAR2(20);
    v_gpa NUMBER;
    v_course_code VARCHAR2(10);
    v_count NUMBER;
BEGIN
    -- Check whether student exists
    BEGIN
        SELECT STATUS, GPA
        INTO v_status, v_gpa
        FROM STUDENTS
        WHERE STUDENT_ID = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;

    -- Check whether student is active
    IF v_status <> 'Active' THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;

    -- Check whether course exists
    BEGIN
        SELECT COURSE_CODE
        INTO v_course_code
        FROM COURSES
        WHERE COURSE_ID = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'COURSE NOT FOUND';
    END;

    -- Check duplicate enrollment
    SELECT COUNT(*)
    INTO v_count
    FROM ENROLLMENTS
    WHERE STUDENT_ID = p_student_id
    AND COURSE_ID = p_course_id;

    IF v_count > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    -- Check available seats
    IF fn_seats_left(p_course_id) <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    -- Check GPA for 500-level courses
    IF SUBSTR(v_course_code, 1, 1) = '5'
       AND (v_gpa IS NULL OR v_gpa < 3.0) THEN
        RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
END;
/