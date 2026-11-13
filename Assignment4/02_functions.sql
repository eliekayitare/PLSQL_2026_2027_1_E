CREATE OR REPLACE FUNCTION fn_letter_grade (
    p_score IN NUMBER
)
RETURN VARCHAR2
IS
    v_grade VARCHAR2(2);
BEGIN
    IF p_score IS NULL THEN
        RETURN NULL;
    ELSIF p_score >= 90 THEN
        v_grade := 'A';
    ELSIF p_score >= 80 THEN
        v_grade := 'B';
    ELSIF p_score >= 70 THEN
        v_grade := 'C';
    ELSIF p_score >= 60 THEN
        v_grade := 'D';
    ELSE
        v_grade := 'F';
    END IF;

    RETURN v_grade;
END;
/

SELECT
    course_code,
    fn_letter_grade(92) AS grade_a,
    fn_letter_grade(85) AS grade_b,
    fn_letter_grade(75) AS grade_c,
    fn_letter_grade(65) AS grade_d,
    fn_letter_grade(50) AS grade_f
FROM courses
WHERE course_id = 101;

CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN students.student_id%TYPE
)
RETURN VARCHAR2
IS
    v_student_name VARCHAR2(100);
BEGIN
    SELECT first_name || ' ' || last_name
    INTO v_student_name
    FROM students
    WHERE student_id = p_student_id;

    RETURN v_student_name;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'Unknown student';
END;
/

SELECT
    student_id,
    first_name,
    last_name,
    fn_student_name(student_id) AS student_name
FROM students
WHERE student_id IN (1001, 1002);

SELECT fn_student_name(9999) AS student_name
FROM dual;

CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN courses.course_id%TYPE
)
RETURN NUMBER
IS
    v_max_students NUMBER;
    v_active_enrollments NUMBER;
BEGIN
    SELECT max_students
    INTO v_max_students
    FROM courses
    WHERE course_id = p_course_id;

    SELECT COUNT(*)
    INTO v_active_enrollments
    FROM enrollments
    WHERE course_id = p_course_id
      AND status = 'Active';

    RETURN v_max_students - v_active_enrollments;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END;
/

SELECT
    course_code,
    course_name,
    fn_seats_left(course_id) AS seats_left
FROM courses
ORDER BY course_id;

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

SELECT
    student_id,
    fn_student_average(student_id) AS student_average
FROM students
WHERE student_id IN (1001, 1002, 1003);

CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id IN courses.course_id%TYPE
)
RETURN VARCHAR2
IS
    v_status students.status%TYPE;
    v_gpa students.gpa%TYPE;
    v_course_code courses.course_code%TYPE;
    v_count NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_count
    FROM students
    WHERE student_id = p_student_id;

    IF v_count = 0 THEN
        RETURN 'STUDENT NOT FOUND';
    END IF;

    SELECT status, gpa
    INTO v_status, v_gpa
    FROM students
    WHERE student_id = p_student_id;

    IF v_status <> 'Active' THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;

    SELECT COUNT(*)
    INTO v_count
    FROM courses
    WHERE course_id = p_course_id;

    IF v_count = 0 THEN
        RETURN 'COURSE NOT FOUND';
    END IF;

    SELECT course_code
    INTO v_course_code
    FROM courses
    WHERE course_id = p_course_id;

    SELECT COUNT(*)
    INTO v_count
    FROM enrollments
    WHERE student_id = p_student_id
      AND course_id = p_course_id;

    IF v_count > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    IF fn_seats_left(p_course_id) <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    IF SUBSTR(v_course_code, 3, 1) = '5'
       AND v_gpa < 3.0 THEN
        RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
END;
/

SELECT
    fn_can_enroll(1010, 103) AS test_1,
    fn_can_enroll(1001, 101) AS test_2,
    fn_can_enroll(1016, 110) AS test_3,
    fn_can_enroll(9999, 101) AS test_4,
    fn_can_enroll(1030, 999) AS test_5
FROM dual;








SELECT
    fn_letter_grade(92) AS grade_test,
    fn_student_name(1001) AS name_test,
    fn_seats_left(101) AS seats_test,
    fn_student_average(1001) AS average_test,
    fn_can_enroll(1010, 103) AS enrollment_test
FROM dual;

SELECT
    fn_can_enroll(1001, 101) AS already_enrolled,
    fn_can_enroll(1016, 110) AS low_gpa,
    fn_can_enroll(9999, 101) AS missing_student,
    fn_can_enroll(1030, 999) AS missing_course
FROM dual;
