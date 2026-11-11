--PHASE 1 – HELPER FUNCTIONS
--Phase 1 – Function 1:fn_letter_grade

 code:

SET SERVEROUTPUT ON;

BEGIN
    FOR stud IN (
        SELECT s.first_name,
               s.last_name,
               e.score
        FROM students s
        JOIN enrollments e
            ON s.student_id = e.student_id
        WHERE e.score IS NOT NULL
    )
    LOOP
        DBMS_OUTPUT.PUT_LINE(
            'Student: ' || stud.first_name || ' ' ||
            stud.last_name ||
            ' | Score: ' || stud.score ||
            ' | Grade: ' || fn_letter_grade(stud.score)
        );
    END LOOP;
END;
/
-- This function is created to return the full name
-- of a student using their student ID. It gets the
-- first name and last name from the STUDENTS table.
-- If the student ID does not exist, it returns
-- 'Unknown student'.

--Function 2 – fn_student_name

 Code: 
CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN students.student_id%TYPE
)
RETURN VARCHAR2
IS
    v_name VARCHAR2(100);
BEGIN
    SELECT first_name || ' ' || last_name
    INTO v_name
    FROM students
    WHERE student_id = p_student_id;

    RETURN v_name;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'Unknown student';
END;
/

SET SERVEROUTPUT ON;

BEGIN
    DBMS_OUTPUT.PUT_LINE(
        fn_student_name(1001)
    );

    DBMS_OUTPUT.PUT_LINE(
        fn_student_name(9999)
    );
END;
/ 
-- These two functions are created to work with student
-- information. The first function converts a student's
-- score into a letter grade (A, B, C, D or F).
-- The second function uses the student ID to find and
-- return the student's full name. If the student ID
-- does not exist, it returns 'Unknown student'. 

--– Function 3: fn_seats_left

 Code:

CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN courses.course_id%TYPE
)
RETURN NUMBER
IS
    v_seats NUMBER;
BEGIN
    SELECT c.max_students - COUNT(e.enrollment_id)
    INTO v_seats
    FROM courses c
    LEFT JOIN enrollments e
        ON c.course_id = e.course_id
        AND e.status = 'Active'
    WHERE c.course_id = p_course_id
    GROUP BY c.max_students;

    RETURN v_seats;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END;
/
SET SERVEROUTPUT ON;

BEGIN
    FOR crs IN (
        SELECT course_id, course_code
        FROM courses
    )
    LOOP
        DBMS_OUTPUT.PUT_LINE(
            'Course: ' || crs.course_code ||
            ' | Seats left: ' ||
            fn_seats_left(crs.course_id)
        );
    END LOOP;
END;
/

--Function 4: fn_student_average 

Code:

CREATE OR REPLACE FUNCTION fn_student_average (
    p_student_id IN students.student_id%TYPE
)
RETURN NUMBER
IS
    v_average NUMBER;
BEGIN
    SELECT ROUND(AVG(score), 2)
    INTO v_average
    FROM enrollments
    WHERE student_id = p_student_id
    AND score IS NOT NULL;

    RETURN v_average;
END;
/

SET SERVEROUTPUT ON;

BEGIN
    FOR stud IN (
        SELECT student_id, first_name, last_name
        FROM students
    )
    LOOP
        DBMS_OUTPUT.PUT_LINE(
            'Student: ' || stud.first_name || ' ' ||
            stud.last_name ||
            ' | Average: ' ||
            NVL(TO_CHAR(fn_student_average(stud.student_id)), 'No grades')
        );
    END LOOP;
END;
/
-- This function is created to calculate the average
-- score of a student using their graded courses.
-- It ignores courses without scores and rounds the
-- average to two decimal places. If the student has
-- no graded courses, it returns NULL. 

--Function 5 – fn_can_enroll

 Code: 
CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id IN courses.course_id%TYPE
)
RETURN VARCHAR2
IS
    v_status students.status%TYPE;
    v_course_code courses.course_code%TYPE;
    v_gpa students.gpa%TYPE;
    v_count NUMBER;
BEGIN
    -- Check student existence and status
    BEGIN
        SELECT status, gpa
        INTO v_status, v_gpa
        FROM students
        WHERE student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;

    IF v_status <> 'Active' THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;

    -- Check course existence
    BEGIN
        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'COURSE NOT FOUND';
    END;

    -- Check duplicate enrollment
    SELECT COUNT(*)
    INTO v_count
    FROM enrollments
    WHERE student_id = p_student_id
    AND course_id = p_course_id;

    IF v_count > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    -- Check available seats
    IF fn_seats_left(p_course_id) <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    -- Check GPA for 500-level courses
    IF SUBSTR(v_course_code, 1, 1) = '5'
       AND v_gpa < 3.0 THEN
        RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
END;
/


SET SERVEROUTPUT ON;

BEGIN
    DBMS_OUTPUT.PUT_LINE(
        'Test 1: ' || fn_can_enroll(1010, 103)
    );

    DBMS_OUTPUT.PUT_LINE(
        'Test 2: ' || fn_can_enroll(1001, 101)
    );

    DBMS_OUTPUT.PUT_LINE(
        'Test 3: ' || fn_can_enroll(9999, 101)
    );

    DBMS_OUTPUT.PUT_LINE(
        'Test 4: ' || fn_can_enroll(1030, 999)
    );
END;
/


SELECT
    student_id,
    course_id,
    fn_can_enroll(student_id, course_id) AS enrollment_result
FROM enrollments
WHERE ROWNUM <= 5;

SELECT
    enrollment_id,
    score,
    fn_letter_grade(score) AS letter_grade
FROM enrollments
WHERE score IS NOT NULL; 
-- This function is created to check if a student can
-- register for a particular course. First, it checks
-- if the student exists and if their status is Active.
-- Then, it checks if the course exists and if the student
-- is already enrolled in that course. After that, it
-- checks if the course has available seats and whether
-- the student's GPA is high enough for a 500-level course.
-- If all conditions are satisfied, it returns 'OK'.
-- Otherwise, it returns a message explaining why the
-- student cannot enroll in the course. 
