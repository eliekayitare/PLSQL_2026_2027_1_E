-- ===========================================
-- FUNCTION 1: FN_LETTER_GRADE
-- PURPOSE: Converts a student's numeric score into a letter grade.
--
-- PARAMETERS:
--   p_score IN NUMBER - The student's numeric score.
--
-- RETURN:
--   VARCHAR2 - Letter grade (A, B, C, D, F).
--   Returns NULL if the supplied score is NULL.
--
-- REQUIREMENTS:
--   R6 - Applies the required letter-grade boundaries.
--
-- AUTHOR: Mugisha Francois
-- STUDENT ID: 20251SEN149
-- ===========================================
CREATE OR REPLACE FUNCTION fn_letter_grade(p_score IN NUMBER)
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
-- ===========================================
-- FUNCTION 2: FN_STUDENT_NAME
-- PURPOSE: Retrieves and returns a student's full name.
--
-- PARAMETERS:
--   p_student_id IN NUMBER - The ID of the student.
--
-- RETURN:
--   VARCHAR2 - The student's full name.
--   Returns 'Unknown student' if the student does not exist.
--
-- REQUIREMENTS:
--   No direct R1-R9 requirement.
--   Supports procedures that need the student's name.
--
-- AUTHOR: Mugisha Francois
-- STUDENT ID: 20251SEN149
-- ===========================================
*/

CREATE OR REPLACE FUNCTION fn_student_name(p_student_id IN NUMBER)
RETURN VARCHAR2
IS
    v_first_name students.first_name%TYPE;
    v_last_name students.last_name%TYPE;
BEGIN
    SELECT first_name, last_name
    INTO v_first_name, v_last_name
    FROM students
    WHERE student_id = p_student_id;

    RETURN v_first_name || ' ' || v_last_name;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'Unknown student';
END;
/

-- ===========================================
-- FUNCTION 3: FN_SEATS_LEFT
-- PURPOSE: Calculates the number of available seats in a course.
--
-- PARAMETERS:
--   p_course_id IN NUMBER - The ID of the course.
--
-- RETURN:
--   NUMBER - Available seats (maximum capacity minus
--            active enrollments).
--   Returns NULL if the course does not exist.
--
-- REQUIREMENTS:
--   R3 - Supports enforcement of the maximum student capacity.
--
-- AUTHOR: Mugisha Francois
-- STUDENT ID: 20251SEN149
-- ===========================================

CREATE OR REPLACE FUNCTION fn_seats_left(p_course_id IN NUMBER)
RETURN NUMBER
IS
    v_max_students courses.max_students%TYPE;
    v_enrollments NUMBER;
BEGIN
    SELECT max_students
    INTO v_max_students
    FROM courses
    WHERE course_id = p_course_id;

    SELECT COUNT(*)
    INTO v_enrollments
    FROM enrollments
    WHERE course_id = p_course_id
    AND status = 'Active';

    RETURN v_max_students - v_enrollments;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END;
/

-- ===========================================
-- FUNCTION 4: FN_STUDENT_AVERAGE
-- PURPOSE: Calculates a student's average score from graded enrollments.
--
-- PARAMETERS:
--   p_student_id IN NUMBER - The ID of the student.
--
-- RETURN:
--   NUMBER - The average score rounded to two decimal places.
--   Returns NULL if the student has no graded enrollments.
--
-- REQUIREMENTS:
--   R7 - Provides the average score used in calculating
--        the student's GPA.
--
-- AUTHOR: Mugisha Francois
-- STUDENT ID: 20251SEN149
-- ===========================================

CREATE OR REPLACE FUNCTION fn_student_average(p_student_id IN NUMBER)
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

-- ===========================================
-- FUNCTION 5: FN_CAN_ENROLL
-- PURPOSE: Checks whether a student is eligible to enroll in a course.
--
-- PARAMETERS:
--   p_student_id IN NUMBER - The ID of the student.
--   p_course_id  IN NUMBER - The ID of the course.
--
-- RETURN:
--   VARCHAR2 - Returns 'OK' if enrollment is allowed.
--   Otherwise, returns the appropriate rejection reason.
--
-- REQUIREMENTS:
--   R1 - Only active students can enroll.
--   R2 - Prevents duplicate enrollments.
--   R3 - Checks available course capacity.
--   R4 - Requires a GPA of at least 3.0 for 500-level courses.
--
-- AUTHOR: Mugisha Francois
-- STUDENT ID: 20251SEN149
-- ===========================================

create or replace function fn_can_enroll(
    p_student_id in number,
    p_course_id in number
)
return varchar2
is
    v_status students.status%type;
    v_gpa students.gpa%type;
    v_course_code courses.course_code%type;
    v_count number;
begin
    -- check whether the student exists
    select count(*)
    into v_count
    from students
    where student_id = p_student_id;

    if v_count = 0 then
        return 'STUDENT NOT FOUND';
    end if;

    -- check whether the student is active
    select status, gpa
    into v_status, v_gpa
    from students
    where student_id = p_student_id;

    if v_status <> 'Active' then
        return 'STUDENT NOT ACTIVE';
    end if;

    -- check whether the course exists
    select count(*)
    into v_count
    from courses
    where course_id = p_course_id;

    if v_count = 0 then
        return 'COURSE NOT FOUND';
    end if;

    -- retrieve the course code
    select course_code
    into v_course_code
    from courses
    where course_id = p_course_id;

    -- check for duplicate enrollment
    select count(*)
    into v_count
    from enrollments
    where student_id = p_student_id
      and course_id = p_course_id;

    if v_count > 0 then
        return 'ALREADY ENROLLED';
    end if;

    -- check whether the course is full
    if fn_seats_left(p_course_id) <= 0 then
        return 'COURSE FULL';
    end if;

    -- check the gpa requirement for 500-level courses
if regexp_substr(v_course_code, '[0-9]') = '5'
and nvl(v_gpa, 0) < 3.0 then
 return 'GPA TOO LOW';
 end if;
return 'OK';
end;
/

-- ==========================================
-- TESTING THE FUNCTIONS
-- ==========================================
SELECT
    fn_letter_grade(e.score) AS letter_grade,
    fn_student_name(e.student_id) AS student_name,
    fn_seats_left(e.course_id) AS seats_left,
    fn_student_average(e.student_id) AS student_average,
    fn_can_enroll(e.student_id, e.course_id) AS enrollment_check
FROM enrollments e
WHERE e.score IS NOT NULL
  AND ROWNUM = 1;