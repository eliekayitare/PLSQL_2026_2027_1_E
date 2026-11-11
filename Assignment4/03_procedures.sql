
-- ============================================================
-- ASSIGNMENT 4: THE AUCA REGISTRAR MODULE
-- FILE: 03_PROCEDURES.SQL
-- AUTHOR: ISARO RUBAGUMYA ROXANE
-- STUDENT ID: 28762
-- ============================================================

SET SERVEROUTPUT ON;

-- ============================================================
-- Q2.1: PR_LOG_ACTION
-- PURPOSE: RECORDS REGISTRAR ACTIONS IN REGISTRAR_LOG.
-- PARAMETERS:
--   P_ACTION     IN: ACTION BEING RECORDED.
--   P_STUDENT_ID IN: ID OF THE STUDENT INVOLVED.
--   P_COURSE_ID  IN: ID OF THE COURSE INVOLVED (OPTIONAL).
--   P_DETAILS    IN: ADDITIONAL INFORMATION (OPTIONAL).
-- RULES: SUPPORTS R8 AND R9.
-- AUTHOR: ISARO RUBAGUMYA ROXANE
-- STUDENT ID: 28762
-- ============================================================

CREATE OR REPLACE PROCEDURE pr_log_action(
    p_action IN registrar_log.action%TYPE,
    p_student_id IN students.student_id%TYPE,
    p_course_id IN courses.course_id%TYPE DEFAULT NULL,
    p_details IN registrar_log.details%TYPE DEFAULT NULL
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

-- ============================================================
-- Q2.2: PR_ROUND_SCORE
-- PURPOSE: ROUNDS A SCORE TO THE NEAREST 0.5.
-- PARAMETERS:
--   P_SCORE IN OUT: SCORE TO BE ROUNDED.
-- RULES: SUPPORTS R5.
-- AUTHOR: ISARO RUBAGUMYA ROXANE
-- STUDENT ID: 28762
-- ============================================================

CREATE OR REPLACE PROCEDURE pr_round_score(
    p_score IN OUT enrollments.score%TYPE
)
IS
BEGIN
    p_score := ROUND(p_score * 2) / 2;
END pr_round_score;
/

-- ============================================================
-- Q2.3: PR_ENROLL_STUDENT
-- PURPOSE: ENROLLS A STUDENT WHEN ALL ENROLLMENT RULES
--          ARE SATISFIED.
-- PARAMETERS:
--   P_STUDENT_ID IN: ID OF THE STUDENT.
--   P_COURSE_ID  IN: ID OF THE COURSE.
--   P_MESSAGE    OUT: RETURNS THE ENROLLMENT RESULT.
-- RULES: SUPPORTS R1, R2, R3, R4, R8 AND R9.
-- AUTHOR: ISARO RUBAGUMYA ROXANE
-- STUDENT ID: 28762
-- ============================================================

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
    -- CHECK WHETHER THE STUDENT CAN ENROLL.
    v_result := fn_can_enroll(p_student_id, p_course_id);

    IF v_result = 'OK' THEN

        -- GET THE STUDENT NAME.
        v_student_name := fn_student_name(p_student_id);

        -- GET THE COURSE CODE.
        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;

        -- INSERT THE NEW ENROLLMENT.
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

        -- RECORD THE SUCCESSFUL ENROLLMENT.
        pr_log_action(
            p_action => 'ENROLL',
            p_student_id => p_student_id,
            p_course_id => p_course_id,
            p_details => 'Student enrolled successfully'
        );

        -- RETURN THE SUCCESS MESSAGE.
        p_message := 'Enrolled: ' || v_student_name ||
                     ' in ' || v_course_code;

    ELSE

        -- RECORD THE REJECTED ENROLLMENT.
        pr_log_action(
            p_action => 'ENROLL_REJECTED',
            p_student_id => p_student_id,
            p_course_id => p_course_id,
            p_details => v_result
        );

        -- RETURN THE REJECTION MESSAGE.
        p_message := 'Rejected: ' || v_result;

    END IF;
END pr_enroll_student;
/

-- ============================================================
-- Q2.4: PR_RECORD_SCORE
-- PURPOSE: VALIDATES, ROUNDS AND RECORDS A STUDENT'S SCORE.
-- PARAMETERS:
--   P_ENROLLMENT_ID IN: ID OF THE ENROLLMENT.
--   P_SCORE         IN: SCORE TO BE RECORDED.
--   P_MESSAGE       OUT: RETURNS THE RESULT.
-- RULES: SUPPORTS R5, R6, R8 AND R9.
-- AUTHOR: ISARO RUBAGUMYA ROXANE
-- STUDENT ID: 28762
-- ============================================================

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

    -- FIND THE ENROLLMENT AND ITS CURRENT DETAILS.
    BEGIN
        SELECT student_id, course_id, score
        INTO v_student_id, v_course_id, v_old_score
        FROM enrollments
        WHERE enrollment_id = p_enrollment_id;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN

            -- LOG THE REJECTED SCORE ATTEMPT.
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

    -- CHECK WHETHER THE SCORE IS VALID.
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

        -- ROUND THE SCORE TO THE NEAREST 0.5.
        v_new_score := p_score;

        pr_round_score(v_new_score);

        -- DETERMINE THE LETTER GRADE.
        v_grade := fn_letter_grade(v_new_score);

        -- UPDATE THE ENROLLMENT.
        UPDATE enrollments
        SET score = v_new_score,
            grade = v_grade
        WHERE enrollment_id = p_enrollment_id;

        -- CHECK WHETHER THE UPDATE AFFECTED A ROW.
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

            -- LOG THE OLD AND NEW SCORES.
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

-- ============================================================
-- Q2.5: PR_RECALCULATE_GPA
-- PURPOSE: RECALCULATES AND UPDATES A STUDENT'S GPA.
-- PARAMETERS:
--   P_STUDENT_ID IN: ID OF THE STUDENT.
--   P_OLD_GPA    OUT: STUDENT'S PREVIOUS GPA.
--   P_NEW_GPA    OUT: STUDENT'S RECALCULATED GPA.
-- RULES: SUPPORTS R7, R8 AND R9.
-- AUTHOR: ISARO RUBAGUMYA ROXANE
-- STUDENT ID: 28762
-- ============================================================

CREATE OR REPLACE PROCEDURE pr_recalculate_gpa(
    p_student_id IN students.student_id%TYPE,
    p_old_gpa OUT students.gpa%TYPE,
    p_new_gpa OUT students.gpa%TYPE
)
IS
    v_average NUMBER;
BEGIN

    -- GET THE STUDENT'S CURRENT GPA.
    SELECT gpa
    INTO p_old_gpa
    FROM students
    WHERE student_id = p_student_id;

    -- CALCULATE THE AVERAGE OF GRADED COURSES.
    v_average := fn_student_average(p_student_id);

    -- IF THE STUDENT HAS NO GRADED COURSES,
    -- KEEP THE CURRENT GPA.
    IF v_average IS NULL THEN

        p_new_gpa := p_old_gpa;

    ELSE

        -- GPA = AVERAGE SCORE DIVIDED BY 25.
        -- ROUND TO 2 DECIMAL PLACES AND DO NOT EXCEED 4.00.
        p_new_gpa := LEAST(ROUND(v_average / 25, 2), 4);

        -- UPDATE ONLY WHEN THE GPA HAS CHANGED.
        IF NVL(p_new_gpa, -1) <> NVL(p_old_gpa, -1) THEN

            UPDATE students
            SET gpa = p_new_gpa
            WHERE student_id = p_student_id;

            -- RECORD THE GPA CHANGE.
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

-- ============================================================
-- TEST Q2.1: PR_LOG_ACTION
-- ============================================================

SAVEPOINT before_q21_test;

BEGIN
    -- TEST WITH ALL PARAMETERS.
    pr_log_action(
        p_action => 'ENROLL',
        p_student_id => 1001,
        p_course_id => 101,
        p_details => 'Testing all parameters'
    );

    -- TEST WITH OPTIONAL PARAMETERS OMITTED.
    pr_log_action(
        p_action => 'ENROLL_REJECTED',
        p_student_id => 1001
    );

    DBMS_OUTPUT.PUT_LINE(
        'Q2.1: BOTH LOGGING TESTS COMPLETED.'
    );
END;
/

SELECT log_id, action, student_id, course_id,
       details, logged_by, logged_at
FROM registrar_log
WHERE details = 'Testing all parameters'
   OR (
       action = 'ENROLL_REJECTED'
       AND student_id = 1001
       AND course_id IS NULL
   )
ORDER BY log_id DESC;

ROLLBACK TO before_q21_test;

-- ============================================================
-- TEST Q2.2: PR_ROUND_SCORE
-- ============================================================

DECLARE
    v_score enrollments.score%TYPE;
BEGIN
    v_score := 87.3;
    pr_round_score(v_score);
    DBMS_OUTPUT.PUT_LINE(
        'TEST 1: 87.3 BECOMES ' || v_score
    );

    v_score := 91.2;
    pr_round_score(v_score);
    DBMS_OUTPUT.PUT_LINE(
        'TEST 2: 91.2 BECOMES ' || v_score
    );

    v_score := 80.8;
    pr_round_score(v_score);
    DBMS_OUTPUT.PUT_LINE(
        'TEST 3: 80.8 BECOMES ' || v_score
    );
END;
/

-- ============================================================
-- TEST Q2.3: PR_ENROLL_STUDENT
-- ============================================================

SAVEPOINT before_q23_test;

DECLARE
    v_message VARCHAR2(4000);
BEGIN
    -- TEST 1: SUCCESSFUL ENROLLMENT.
    pr_enroll_student(
        p_student_id => 1002,
        p_course_id => 102,
        p_message => v_message
    );

    DBMS_OUTPUT.PUT_LINE('TEST 1: ' || v_message);

    -- TEST 2: REJECTED ENROLLMENT.
    -- STUDENT 1001 IS ALREADY ENROLLED IN COURSE 101.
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
WHERE student_id = 1002
  AND course_id = 102
ORDER BY enrollment_id DESC;

SELECT action, student_id, course_id, details
FROM registrar_log
WHERE action IN ('ENROLL', 'ENROLL_REJECTED')
ORDER BY log_id DESC
FETCH FIRST 5 ROWS ONLY;
ROLLBACK TO before_q23_test;

-- ============================================================
-- TEST Q2.4: PR_RECORD_SCORE
-- ============================================================

SAVEPOINT before_q24_test;

DECLARE
    v_message VARCHAR2(4000);
BEGIN
    -- TEST 1: VALID SCORE.
    -- ENROLLMENT 81 EXISTS.
    pr_record_score(
        p_enrollment_id => 81,
        p_score => 87.3,
        p_message => v_message
    );

    DBMS_OUTPUT.PUT_LINE('TEST 1: ' || v_message);

    -- TEST 2: INVALID SCORE.
    -- ENROLLMENT 82 EXISTS, BUT 105 IS OUT OF RANGE.
    pr_record_score(
        p_enrollment_id => 82,
        p_score => 105,
        p_message => v_message
    );

    DBMS_OUTPUT.PUT_LINE('TEST 2: ' || v_message);

    -- TEST 3: ENROLLMENT DOES NOT EXIST.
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

-- ============================================================
-- TEST Q2.5: PR_RECALCULATE_GPA
-- ============================================================

SAVEPOINT before_q25_test;

DECLARE
    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;
    v_second_old_gpa students.gpa%TYPE;
    v_second_new_gpa students.gpa%TYPE;
BEGIN
    -- TEST 1: RECALCULATE STUDENT 1001 GPA.
    pr_recalculate_gpa(
        p_student_id => 1001,
        p_old_gpa => v_old_gpa,
        p_new_gpa => v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE('TEST 1: GPA RECALCULATION');
    DBMS_OUTPUT.PUT_LINE('Old GPA: ' || v_old_gpa);
    DBMS_OUTPUT.PUT_LINE('New GPA: ' || v_new_gpa);

    -- TEST 2: RECALCULATE THE SAME STUDENT AGAIN.
    -- THE SECOND CALL SHOULD NOT CHANGE THE GPA.
    pr_recalculate_gpa(
        p_student_id => 1001,
        p_old_gpa => v_second_old_gpa,
        p_new_gpa => v_second_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE('TEST 2: UNCHANGED GPA');
    DBMS_OUTPUT.PUT_LINE(
        'Old GPA: ' || v_second_old_gpa
    );
    DBMS_OUTPUT.PUT_LINE(
        'New GPA: ' || v_second_new_gpa
    );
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

-- ============================================================
-- END OF PHASE 2 PROCEDURE DEFINITIONS AND TESTS
-- ============================================================
