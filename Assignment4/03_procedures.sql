-- Q2.1: PR_LOG_ACTION
-- Purpose: Records registrar actions in the REGISTRAR_LOG table.
-- Parameters:
--   p_action     IN: Action being recorded.
--   p_student_id IN: ID of the student involved.
--   p_course_id  IN: ID of the course involved (optional).
--   p_details    IN: Additional information (optional).
-- Rules: Supports R8 and R9.

CREATE OR REPLACE PROCEDURE pr_log_action(
    p_action IN VARCHAR2,
    p_student_id IN students.student_id%TYPE,
    p_course_id IN courses.course_id%TYPE DEFAULT NULL,
    p_details IN VARCHAR2 DEFAULT NULL
)
IS
BEGIN
    INSERT INTO registrar_log (
        log_id,
        action,
        student_id,
        course_id,
        details,
        logged_by,
        logged_at
    )
    VALUES (
        registrar_log_seq.NEXTVAL,
        p_action,
        p_student_id,
        p_course_id,
        p_details,
        USER,
        SYSDATE
    );
END pr_log_action;
/
-- Q2.2: PR_ROUND_SCORE
-- Purpose: Rounds a score to the nearest 0.5.
-- Parameters:
--   p_score IN OUT: Score to be rounded.
-- Rules: Supports R5.

CREATE OR REPLACE PROCEDURE pr_round_score(
    p_score IN OUT NUMBER
)
IS
BEGIN
    p_score := ROUND(p_score * 2) / 2;
END pr_round_score;
/
-- Q2.3: PR_ENROLL_STUDENT
-- Purpose: Enrolls a student in a course when all enrollment rules are satisfied.
-- Parameters:
--   p_student_id IN: ID of the student.
--   p_course_id  IN: ID of the course.
--   p_message    OUT: Returns the enrollment result.
-- Rules: Supports R1, R2, R3, R4, R8 and R9.

CREATE OR REPLACE PROCEDURE pr_enroll_student(
    p_student_id IN students.student_id%TYPE,
    p_course_id IN courses.course_id%TYPE,
    p_message OUT VARCHAR2
)
IS
    v_result VARCHAR2(4000);
    v_student_name VARCHAR2(200);
    v_course_code courses.course_code%TYPE;
BEGIN
    v_result := fn_can_enroll(p_student_id, p_course_id);

    IF v_result = 'OK' THEN

        v_student_name := fn_student_name(p_student_id);

        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;

        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id,
            enrollment_date,
            grade,
            status,
            score
        )
        VALUES (
            enrollment_seq.NEXTVAL,
            p_student_id,
            p_course_id,
            SYSDATE,
            NULL,
            'Active',
            NULL
        );

        pr_log_action(
            p_action => 'ENROLL',
            p_student_id => p_student_id,
            p_course_id => p_course_id,
            p_details => 'Student enrolled successfully'
        );

        p_message := 'Enrolled: ' || v_student_name ||
                     ' in ' || v_course_code;

    ELSE

        pr_log_action(
            p_action => 'ENROLL_REJECTED',
            p_student_id => p_student_id,
            p_course_id => p_course_id,
            p_details => v_result
        );

        p_message := 'Rejected: ' || v_result;

    END IF;
END pr_enroll_student;
/
-- Q2.4: PR_RECORD_SCORE
-- Purpose: Validates, rounds and records a student's course score.
-- Parameters:
--   p_enrollment_id IN: ID of the enrollment.
--   p_score         IN: Score to be recorded.
--   p_message       OUT: Returns the result of the operation.
-- Rules: Supports R5, R6, R8 and R9.

CREATE OR REPLACE PROCEDURE pr_record_score(
    p_enrollment_id IN enrollments.enrollment_id%TYPE,
    p_score IN enrollments.score%TYPE,
    p_message OUT VARCHAR2
)
IS
    v_student_id enrollments.student_id%TYPE;
    v_course_id enrollments.course_id%TYPE;
    v_old_score enrollments.score%TYPE;
    v_new_score enrollments.score%TYPE;
    v_grade enrollments.grade%TYPE;
BEGIN

    -- Find the enrollment and its current details.
    BEGIN
        SELECT student_id, course_id, score
        INTO v_student_id, v_course_id, v_old_score
        FROM enrollments
        WHERE enrollment_id = p_enrollment_id;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN

            pr_log_action(
                p_action => 'SCORE_REJECTED',
                p_student_id => NULL,
                p_course_id => NULL,
                p_details => 'Enrollment not found: ' ||
                             p_enrollment_id
            );

            p_message := 'Rejected: Enrollment not found';
            RETURN;
    END;

    -- Check whether the score is valid.
    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN

        pr_log_action(
            p_action => 'SCORE_REJECTED',
            p_student_id => v_student_id,
            p_course_id => v_course_id,
            p_details => 'Invalid score: ' ||
                         NVL(TO_CHAR(p_score), 'NULL')
        );

        p_message := 'Rejected: Score must be between 0 and 100';

    ELSE

        -- Round the score to the nearest 0.5.
        v_new_score := p_score;

        pr_round_score(v_new_score);

        -- Determine the letter grade.
        v_grade := fn_letter_grade(v_new_score);

        -- Update the enrollment.
        UPDATE enrollments
        SET score = v_new_score,
            grade = v_grade
        WHERE enrollment_id = p_enrollment_id;

        -- Check whether the update affected a row.
        IF SQL%ROWCOUNT = 0 THEN

            pr_log_action(
                p_action => 'SCORE_REJECTED',
                p_student_id => v_student_id,
                p_course_id => v_course_id,
                p_details => 'Enrollment not found: ' ||
                             p_enrollment_id
            );

            p_message := 'Rejected: Enrollment not found';

        ELSE

            pr_log_action(
                p_action => 'SCORE',
                p_student_id => v_student_id,
                p_course_id => v_course_id,
                p_details => 'Old score: ' ||
                             NVL(TO_CHAR(v_old_score), 'NULL') ||
                             ', New score: ' ||
                             TO_CHAR(v_new_score)
            );

            p_message := 'Score saved: ' ||
                         TO_CHAR(v_new_score) ||
                         ' (' || v_grade || ')';

        END IF;

    END IF;

END pr_record_score;
/
-- Q2.5: PR_RECALCULATE_GPA
-- Purpose: Recalculates and updates a student's GPA.
-- Parameters:
--   p_student_id IN: ID of the student.
--   p_old_gpa    OUT: Student's previous GPA.
--   p_new_gpa    OUT: Student's recalculated GPA.
-- Rules: Supports R7, R8 and R9.

CREATE OR REPLACE PROCEDURE pr_recalculate_gpa(
    p_student_id IN students.student_id%TYPE,
    p_old_gpa OUT students.gpa%TYPE,
    p_new_gpa OUT students.gpa%TYPE
)
IS
    v_average NUMBER;
BEGIN

    -- Get the student's current GPA.
    SELECT gpa
    INTO p_old_gpa
    FROM students
    WHERE student_id = p_student_id;

    -- Calculate the average of graded courses.
    v_average := fn_student_average(p_student_id);

    -- If the student has no graded courses, keep the current GPA.
    IF v_average IS NULL THEN

        p_new_gpa := p_old_gpa;

    ELSE

        -- GPA = average score divided by 25.
        -- Round to 2 decimal places and do not exceed 4.00.
        p_new_gpa := LEAST(ROUND(v_average / 25, 2), 4);

        -- Update only when the GPA has changed.
        IF NVL(p_new_gpa, -1) <> NVL(p_old_gpa, -1) THEN

            UPDATE students
            SET gpa = p_new_gpa
            WHERE student_id = p_student_id;

            pr_log_action(
                p_action => 'GPA_UPDATE',
                p_student_id => p_student_id,
                p_details => 'Old GPA: ' ||
                             NVL(TO_CHAR(p_old_gpa), 'NULL') ||
                             ', New GPA: ' ||
                             TO_CHAR(p_new_gpa)
            );

        END IF;

    END IF;

END pr_recalculate_gpa;
/
-- ==========================================
-- TEST Q2.1: PR_LOG_ACTION
-- ==========================================

SAVEPOINT before_q21_test;
SET SERVEROUTPUT ON;

BEGIN
    -- Test with all parameters.
    pr_log_action(
        p_action => 'TEST_FULL',
        p_student_id => 1001,
        p_course_id => 101,
        p_details => 'Testing all parameters'
    );

    -- Test with optional parameters omitted.
    pr_log_action(
        p_action => 'TEST_OPTIONAL',
        p_student_id => 1001
    );

    DBMS_OUTPUT.PUT_LINE('Q2.1: Both logging tests completed.');
END;
/

SELECT log_id, action, student_id, course_id,
       details, logged_by, logged_at
FROM registrar_log
WHERE action IN ('TEST_FULL', 'TEST_OPTIONAL')
ORDER BY log_id DESC;

ROLLBACK TO before_q21_test;
-- ==========================================
-- TEST Q2.2: PR_ROUND_SCORE
-- ==========================================

SET SERVEROUTPUT ON;

DECLARE
    v_score NUMBER;
BEGIN
    v_score := 87.3;
    pr_round_score(v_score);
    DBMS_OUTPUT.PUT_LINE('TEST 1: 87.3 becomes ' || v_score);

    v_score := 91.2;
    pr_round_score(v_score);
    DBMS_OUTPUT.PUT_LINE('TEST 2: 91.2 becomes ' || v_score);

    v_score := 80.8;
    pr_round_score(v_score);
    DBMS_OUTPUT.PUT_LINE('TEST 3: 80.8 becomes ' || v_score);
END;
/
-- ==========================================
-- TEST Q2.3: PR_ENROLL_STUDENT
-- ==========================================
SET SERVEROUTPUT ON;
SAVEPOINT before_q23_test;

DECLARE
    v_message VARCHAR2(4000);
BEGIN
    -- Test 1: Successful enrollment.
    pr_enroll_student(
        p_student_id => 1010,
        p_course_id => 103,
        p_message => v_message
    );

    DBMS_OUTPUT.PUT_LINE('TEST 1: ' || v_message);

    -- Test 2: Rejected enrollment.
    pr_enroll_student(
        p_student_id => 1001,
        p_course_id => 101,
        p_message => v_message
    );

    DBMS_OUTPUT.PUT_LINE('TEST 2: ' || v_message);
END;
/

SELECT enrollment_id, student_id, course_id, status
FROM enrollments
WHERE student_id = 1010
  AND course_id = 103
ORDER BY enrollment_id DESC;

SELECT action, student_id, course_id, details
FROM registrar_log
WHERE action IN ('ENROLL', 'ENROLL_REJECTED')
ORDER BY log_id DESC
FETCH FIRST 5 ROWS ONLY;

ROLLBACK TO before_q23_test;
-- ==========================================
-- TEST Q2.4: PR_RECORD_SCORE
-- ==========================================
SET SERVEROUTPUT ON;
SAVEPOINT before_q24_test;

DECLARE
    v_message VARCHAR2(4000);
BEGIN
    -- Test 1: Valid score.
    pr_record_score(
        p_enrollment_id => 81,
        p_score => 87.3,
        p_message => v_message
    );

    DBMS_OUTPUT.PUT_LINE('TEST 1: ' || v_message);

    -- Test 2: Invalid score.
    pr_record_score(
        p_enrollment_id => 82,
        p_score => 105,
        p_message => v_message
    );

    DBMS_OUTPUT.PUT_LINE('TEST 2: ' || v_message);

    -- Test 3: Enrollment does not exist.
    pr_record_score(
        p_enrollment_id => 9999,
        p_score => 80,
        p_message => v_message
    );

    DBMS_OUTPUT.PUT_LINE('TEST 3: ' || v_message);
END;
/

SELECT enrollment_id, student_id, course_id, score, grade
FROM enrollments
WHERE enrollment_id IN (81, 82)
ORDER BY enrollment_id;

SELECT action, student_id, course_id, details
FROM registrar_log
WHERE action IN ('SCORE', 'SCORE_REJECTED')
ORDER BY log_id DESC
FETCH FIRST 5 ROWS ONLY;

ROLLBACK TO before_q24_test;
-- ==========================================
-- TEST Q2.5: PR_RECALCULATE_GPA
-- ==========================================

SAVEPOINT before_q25_test;
SET SERVEROUTPUT ON;

DECLARE
    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;
BEGIN
    pr_recalculate_gpa(
        p_student_id => 1001,
        p_old_gpa => v_old_gpa,
        p_new_gpa => v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE('TEST 1: GPA RECALCULATION');
    DBMS_OUTPUT.PUT_LINE('Old GPA: ' || v_old_gpa);
    DBMS_OUTPUT.PUT_LINE('New GPA: ' || v_new_gpa);
END;
/

SELECT student_id, gpa
FROM students
WHERE student_id = 1001;

SELECT action, student_id, details
FROM registrar_log
WHERE action = 'GPA_UPDATE'
ORDER BY log_id DESC
FETCH FIRST 3 ROWS ONLY;

ROLLBACK TO before_q25_test;