-- ===== Function 1: fn_letter_grade (R6) =====
-- Converts a score to a letter grade; returns NULL when the score is NULL
CREATE OR REPLACE FUNCTION fn_letter_grade (
    p_score IN NUMBER
) RETURN VARCHAR2
IS
BEGIN
    IF p_score IS NULL THEN
        RETURN NULL;                              -- no score, no grade
    END IF;

    RETURN CASE
               WHEN p_score >= 90 THEN 'A'
               WHEN p_score >= 80 THEN 'B'
               WHEN p_score >= 70 THEN 'C'
               WHEN p_score >= 60 THEN 'D'
               ELSE 'F'                           -- below 60
           END;
END fn_letter_grade;
/

-- ===== Function 2: fn_student_name =====
-- Returns first and last name, or 'Unknown student' if the ID does not exist
CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN students.student_id%TYPE
) RETURN VARCHAR2
IS
    v_name VARCHAR2(200);
BEGIN
    SELECT first_name || ' ' || last_name INTO v_name
    FROM   students
    WHERE  student_id = p_student_id;
    RETURN v_name;
EXCEPTION
    WHEN NO_DATA_FOUND THEN                       -- the student does not exist
        RETURN 'Unknown student';
END fn_student_name;
/

-- ===== Function 3: fn_seats_left (R3) =====
-- Returns max_students minus Active enrollments; NULL if the course does not exist
CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN courses.course_id%TYPE
) RETURN NUMBER
IS
    v_max    courses.max_students%TYPE;
    v_active NUMBER;
BEGIN
    SELECT max_students INTO v_max                -- capacity of the course
    FROM   courses
    WHERE  course_id = p_course_id;

    SELECT COUNT(*) INTO v_active                 -- seats already taken
    FROM   enrollments
    WHERE  course_id = p_course_id AND status = 'Active';

    RETURN v_max - v_active;
EXCEPTION
    WHEN NO_DATA_FOUND THEN                       -- the course does not exist
        RETURN NULL;
END fn_seats_left;
/

-- ===== Function 4: fn_student_average (input of R7) =====
-- Average of the student's graded scores, 2 decimals; NULL if nothing is graded
CREATE OR REPLACE FUNCTION fn_student_average (
    p_student_id IN students.student_id%TYPE
) RETURN NUMBER
IS
    v_avg NUMBER;
BEGIN
    SELECT ROUND(AVG(score), 2) INTO v_avg
    FROM   enrollments
    WHERE  student_id = p_student_id AND score IS NOT NULL;   -- only graded scores
    RETURN v_avg;   -- AVG over zero rows is NULL
END fn_student_average;
/

-- ===== Function 5: fn_can_enroll (R1-R4) =====
-- Returns 'OK' or the first rule that fails, checked in the required order
CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE
) RETURN VARCHAR2
IS
    v_status students.status%TYPE;
    v_gpa    students.gpa%TYPE;
    v_code   courses.course_code%TYPE;
    v_count  NUMBER;
BEGIN
    BEGIN                                         -- 1) does the student exist?
        SELECT status, gpa INTO v_status, v_gpa
        FROM   students WHERE student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN 'STUDENT NOT FOUND';
    END;

    IF v_status IS NULL OR v_status <> 'Active' THEN
        RETURN 'STUDENT NOT ACTIVE';                                  -- R1
    END IF;

    BEGIN                                         -- 2) does the course exist?
        SELECT course_code INTO v_code
        FROM   courses WHERE course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN 'COURSE NOT FOUND';
    END;

    SELECT COUNT(*) INTO v_count                  -- 3) already enrolled in this course?
    FROM   enrollments
    WHERE  student_id = p_student_id AND course_id = p_course_id;
    IF v_count > 0 THEN
        RETURN 'ALREADY ENROLLED';                                    -- R2
    END IF;

    IF fn_seats_left(p_course_id) <= 0 THEN       -- 4) no seats left (reuses fn_seats_left)
        RETURN 'COURSE FULL';                                         -- R3
    END IF;

    -- 5) 500-level course (first digit of the code number is 5) needs GPA >= 3.0
    IF TO_NUMBER(SUBSTR(REGEXP_SUBSTR(v_code, '[0-9]+'), 1, 1)) = 5
       AND NVL(v_gpa, 0) < 3.0 THEN
        RETURN 'GPA TOO LOW';                                         -- R4
    END IF;

    RETURN 'OK';                                  -- every rule passed
END fn_can_enroll;
/

-- ===== Check: all five functions must be VALID =====
SELECT object_name, status
FROM   user_objects
WHERE  object_type = 'FUNCTION' AND object_name LIKE 'FN\_%' ESCAPE '\'
ORDER  BY object_name;

-- ===== Proof: each function called inside a SELECT on real rows =====
SELECT enrollment_id, score, fn_letter_grade(score) AS letter_grade FROM enrollments;

SELECT student_id, fn_student_name(student_id) AS full_name FROM students;

SELECT course_code, fn_seats_left(course_id) AS seats_left FROM courses;

SELECT student_id, fn_student_average(student_id) AS avg_score FROM students;

SELECT fn_can_enroll(1010, 103) AS t1,
       fn_can_enroll(1001, 101) AS t2,
       fn_can_enroll(1016, 110) AS t3,
       fn_can_enroll(9999, 101) AS t6,
       fn_can_enroll(1030, 999) AS t7
FROM   dual;

-- Comment: In Phase 1 I created five helper functions that only read data, so they can
-- be called from SQL. fn_letter_grade converts a score to A-F (R6), fn_student_name
-- returns a student's full name, fn_seats_left gives max_students minus Active
-- enrollments (R3), fn_student_average gives the average of graded scores, and
-- fn_can_enroll returns 'OK' or the first failing rule (R1-R4). I then checked that all
-- five are VALID and called each one in a SELECT on real rows.