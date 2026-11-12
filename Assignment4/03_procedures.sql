
-- ============================================================
-- AUCA REGISTRAR MODULE - PHASE 2
-- FILE: 03_procedures.sql
-- AUTHOR: Isaro Roxane
-- STUDENT ID: 28762
-- ============================================================

SET SERVEROUTPUT ON;

-- ============================================================
-- PROCEDURE 1: PR_LOG_ACTION
-- Purpose: Records registrar actions in REGISTRAR_LOG.
-- Parameters:
--   p_action     IN VARCHAR2
--   p_student_id IN NUMBER
--   p_course_id  IN NUMBER DEFAULT NULL
--   p_details    IN VARCHAR2 DEFAULT NULL
-- Returns: None.
-- Rules: R8, R9.
-- ============================================================

CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action     IN VARCHAR2,
    p_student_id IN NUMBER,
    p_course_id  IN NUMBER DEFAULT NULL,
    p_details    IN VARCHAR2 DEFAULT NULL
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
END;
/

-- ============================================================
-- PROCEDURE 2: PR_ROUND_SCORE
-- Purpose: Rounds a score to the nearest 0.5.
-- Parameters:
--   p_score IN OUT NUMBER
-- Returns: Updated score through p_score.
-- Rules: R5, R9.
-- ============================================================

CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
)
IS
BEGIN
    p_score := ROUND(p_score * 2) / 2;
END;
/

-- ============================================================
-- PROCEDURE 3: PR_ENROLL_STUDENT
-- Purpose: Enrolls a student in a course when eligible.
-- Parameters:
--   p_student_id IN students.student_id%TYPE
--   p_course_id  IN courses.course_id%TYPE
--   p_message    OUT VARCHAR2
-- Returns: Enrollment result through p_message.
-- Rules: R1, R2, R3, R4, R8, R9.
-- ============================================================

CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE,
    p_message    OUT VARCHAR2
)
IS
    v_result     VARCHAR2(100);
    v_name       VARCHAR2(150);
    v_course_code courses.course_code%TYPE;
BEGIN
    -- Check whether the student can enroll.
    v_result := fn_can_enroll(p_student_id, p_course_id);

    IF v_result = 'OK' THEN

        -- Get student name.
        v_name := fn_student_name(p_student_id);

        -- Get course code.
        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;

        -- Create enrollment.
        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id,
            enrollment_date,
            grade,
            score,
            status
        )
        VALUES (
            enrollment_seq.NEXTVAL,
            p_student_id,
            p_course_id,
            SYSDATE,
            NULL,
            NULL,
            'Active'
        );

        -- Record successful enrollment.
        pr_log_action(
            'ENROLL',
            p_student_id,
            p_course_id,
            'Student enrolled in ' || v_course_code
        );

        p_message := 'Enrolled: ' || v_name ||
                     ' in ' || v_course_code;

    ELSE

        -- Record rejected enrollment.
        pr_log_action(
            'ENROLL_REJECTED',
            p_student_id,
            p_course_id,
            v_result
        );

        p_message := 'Rejected: ' || v_result;

    END IF;
END;
/

-- ============================================================
-- PROCEDURE 4: PR_RECORD_SCORE
-- Purpose: Records and validates a student's course score.
-- Parameters:
--   p_enrollment_id IN enrollments.enrollment_id%TYPE
--   p_score         IN NUMBER
--   p_message       OUT VARCHAR2
-- Returns: Score result through p_message.
-- Rules: R5, R6, R8, R9.
-- ============================================================

CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN enrollments.enrollment_id%TYPE,
    p_score         IN NUMBER,
    p_message       OUT VARCHAR2
)
IS
    v_student_id enrollments.student_id%TYPE;
    v_course_id  enrollments.course_id%TYPE;
    v_old_score  enrollments.score%TYPE;
    v_new_score  NUMBER;
    v_grade      enrollments.grade%TYPE;
BEGIN

    -- Find the enrollment.
    BEGIN
        SELECT student_id, course_id, score
        INTO v_student_id, v_course_id, v_old_score
        FROM enrollments
        WHERE enrollment_id = p_enrollment_id;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN

            pr_log_action(
                'SCORE_REJECTED',
                NULL,
                NULL,
                'Enrollment not found: ' || p_enrollment_id
            );

            p_message := 'Rejected: Enrollment not found';
            RETURN;
    END;

    -- Validate score.
    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN

        pr_log_action(
            'SCORE_REJECTED',
            v_student_id,
            v_course_id,
            'Invalid score: ' || NVL(TO_CHAR(p_score), 'NULL')
        );

        p_message := 'Rejected: Score must be between 0 and 100';
        RETURN;

    END IF;

    -- Round score to nearest 0.5.
    v_new_score := p_score;
    pr_round_score(v_new_score);

    -- Calculate letter grade.
    v_grade := fn_letter_grade(v_new_score);

    -- Update enrollment.
    UPDATE enrollments
    SET score = v_new_score,
        grade = v_grade
    WHERE enrollment_id = p_enrollment_id;

    -- Record successful score update.
    pr_log_action(
        'SCORE',
        v_student_id,
        v_course_id,
        'Old score: ' || NVL(TO_CHAR(v_old_score), 'NULL') ||
        ', New score: ' || TO_CHAR(v_new_score) ||
        ', Grade: ' || v_grade
    );

    p_message := 'Score saved: ' ||
                 TO_CHAR(v_new_score) ||
                 ' (' || v_grade || ')';

END;
/

-- ============================================================
-- PROCEDURE 5: PR_RECALCULATE_GPA
-- Purpose: Recalculates and updates a student's GPA.
-- Parameters:
--   p_student_id IN students.student_id%TYPE
--   p_old_gpa    OUT NUMBER
--   p_new_gpa    OUT NUMBER
-- Returns: Previous and updated GPA through OUT parameters.
-- Rules: R7, R8, R9.
-- ============================================================

CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN students.student_id%TYPE,
    p_old_gpa    OUT NUMBER,
    p_new_gpa    OUT NUMBER
)
IS
    v_average NUMBER;
BEGIN

    -- Get current GPA.
    SELECT gpa
    INTO p_old_gpa
    FROM students
    WHERE student_id = p_student_id;

    -- Calculate average graded score.
    v_average := fn_student_average(p_student_id);

    -- If there are no graded courses, keep the old GPA.
    IF v_average IS NULL THEN
        p_new_gpa := p_old_gpa;
        RETURN;
    END IF;

    -- Calculate new GPA.
    p_new_gpa := ROUND(LEAST(v_average / 25, 4), 2);

    -- Update only if GPA has changed.
    IF NVL(p_old_gpa, -1) <> p_new_gpa THEN

        UPDATE students
        SET gpa = p_new_gpa
        WHERE student_id = p_student_id;

        -- Record GPA change.
        pr_log_action(
            p_action     => 'GPA_UPDATE',
            p_student_id => p_student_id,
            p_course_id  => NULL,
            p_details    => 'Old GPA: ' ||
                            NVL(TO_CHAR(p_old_gpa), 'NULL') ||
                            ', New GPA: ' || TO_CHAR(p_new_gpa)
        );

    END IF;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        p_old_gpa := NULL;
        p_new_gpa := NULL;
END;
/

-- ============================================================
-- PHASE 2 TESTS
-- Run each test section once.
-- ============================================================


-- ------------------------------------------------------------
-- TEST 1: PR_LOG_ACTION
-- ------------------------------------------------------------

BEGIN
    pr_log_action(
        'ENROLL',
        1001,
        101,
        'Phase 2 PR_LOG_ACTION test'
    );

    pr_log_action(
        'SCORE',
        1001
    );
END;
/

SELECT log_id, action, student_id, course_id, details
FROM registrar_log
WHERE details = 'Phase 2 PR_LOG_ACTION test'
   OR (action = 'SCORE' AND student_id = 1001
       AND course_id IS NULL)
ORDER BY log_id;


-- ------------------------------------------------------------
-- TEST 2: PR_ROUND_SCORE
-- Expected: 87.3 becomes 87.5.
-- ------------------------------------------------------------

DECLARE
    v_score NUMBER := 87.3;
BEGIN
    pr_round_score(v_score);

    DBMS_OUTPUT.PUT_LINE('Original score: 87.3');
    DBMS_OUTPUT.PUT_LINE('Rounded score: ' || v_score);
END;
/


-- ------------------------------------------------------------
-- TEST 3: PR_ENROLL_STUDENT
-- Test successful enrollment.
-- Expected: Enrolled: Jack Anderson in CS202.
-- ------------------------------------------------------------

DECLARE
    v_message VARCHAR2(200);
BEGIN
    pr_enroll_student(1010, 103, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

-- Test rejected enrollment.
-- Expected: Rejected: ALREADY ENROLLED.

DECLARE
    v_message VARCHAR2(200);
BEGIN
    pr_enroll_student(1001, 101, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

-- Check the new enrollment.
SELECT enrollment_id, student_id, course_id,
       enrollment_date, grade, score, status
FROM enrollments
WHERE student_id = 1010
  AND course_id = 103
ORDER BY enrollment_id DESC;


-- ------------------------------------------------------------
-- TEST 4: PR_RECORD_SCORE
-- ------------------------------------------------------------

-- Test score 87.3 for enrollment 76.
-- Expected: Score saved: 87.5 (B).

DECLARE
    v_message VARCHAR2(200);
BEGIN
    pr_record_score(76, 87.3, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

-- Test score 91.2 for enrollment 3.
-- Expected: Score saved: 91 (A).

DECLARE
    v_message VARCHAR2(200);
BEGIN
    pr_record_score(3, 91.2, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

-- Test invalid score 105 for enrollment 5.
-- Expected: Rejected: Score must be between 0 and 100.

DECLARE
    v_message VARCHAR2(200);
BEGIN
    pr_record_score(5, 105, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

-- Test nonexistent enrollment 9999.
-- Expected: Rejected: Enrollment not found.

DECLARE
    v_message VARCHAR2(200);
BEGIN
    pr_record_score(9999, 80, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

-- Check enrollment scores.
SELECT enrollment_id, student_id, course_id,
       score, grade, status
FROM enrollments
WHERE enrollment_id IN (3, 5, 76)
ORDER BY enrollment_id;

-- Check score logs.
SELECT log_id, action, student_id, course_id, details
FROM registrar_log
WHERE action IN ('SCORE', 'SCORE_REJECTED')
ORDER BY log_id;


-- ------------------------------------------------------------
-- TEST 5: PR_RECALCULATE_GPA
-- ------------------------------------------------------------

-- Test student 1001.
DECLARE
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);

    DBMS_OUTPUT.PUT_LINE('Student ID: 1001');
    DBMS_OUTPUT.PUT_LINE('Old GPA: ' || v_old_gpa);
    DBMS_OUTPUT.PUT_LINE('New GPA: ' || v_new_gpa);
END;
/

-- Test student 1010.
DECLARE
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);

    DBMS_OUTPUT.PUT_LINE('Student ID: 1010');
    DBMS_OUTPUT.PUT_LINE('Old GPA: ' || v_old_gpa);
    DBMS_OUTPUT.PUT_LINE('New GPA: ' || v_new_gpa);
END;
/

-- Check updated GPAs.
SELECT student_id, first_name, last_name, gpa
FROM students
WHERE student_id IN (1001, 1010)
ORDER BY student_id;

-- Check GPA update logs.
SELECT log_id, action, student_id, details,
       logged_by, logged_at
FROM registrar_log
WHERE action = 'GPA_UPDATE'
AND student_id IN (1001, 1010)
ORDER BY log_id DESC;


-- ------------------------------------------------------------
-- FINAL PHASE 2 CHECK: ALL FIVE PROCEDURES
-- Expected: All five are VALID.
-- ------------------------------------------------------------

SELECT object_name, status
FROM user_objects
WHERE object_type = 'PROCEDURE'
AND object_name IN (
    'PR_LOG_ACTION',
    'PR_ROUND_SCORE',
    'PR_ENROLL_STUDENT',
    'PR_RECORD_SCORE',
    'PR_RECALCULATE_GPA'
)
ORDER BY object_name;

-- ============================================================
-- END OF PHASE 2
-- ============================================================
