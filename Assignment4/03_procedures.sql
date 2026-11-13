
-- INSY 8311
-- ASSIGNMENT 4
-- PHASE 2: PROCEDURES
-- Author: ISHIMWE Vanessa
-- Student ID: 27968

SET SERVEROUTPUT ON;

-- 1. PROCEDURE: pr_log_action
-- Purpose: Records registrar activities.
-- Parameters:
-- p_action IN, p_student_id IN, p_course_id IN DEFAULT NULL,
-- p_details IN DEFAULT NULL.
-- Rules: R8, R9.
-- Author: [Friend's Name] - [Friend's ID]

CREATE OR REPLACE PROCEDURE pr_log_action(
    p_action IN registrar_log.action%TYPE,
    p_student_id IN registrar_log.student_id%TYPE,
    p_course_id IN registrar_log.course_id%TYPE DEFAULT NULL,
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
END;
/

-- 2. PROCEDURE: pr_round_score
-- Purpose: Rounds a score to the nearest 0.5.
-- Parameter: p_score IN OUT NUMBER.
-- Rules: R5, R9.
-- Author: [Friend's Name] - [Friend's ID]

CREATE OR REPLACE PROCEDURE pr_round_score(
    p_score IN OUT NUMBER
)
IS
BEGIN
    IF p_score IS NOT NULL THEN
        p_score := ROUND(p_score * 2) / 2;
    END IF;
END;
/

-- 3. PROCEDURE: pr_enroll_student
-- Purpose: Enrolls a student in a course after checking eligibility.
-- Parameters: p_student_id IN, p_course_id IN, p_message OUT.
-- Rules: R1, R2, R3, R4, R8, R9.
-- Author: [Friend's Name] - [Friend's ID]

CREATE OR REPLACE PROCEDURE pr_enroll_student(
    p_student_id IN students.student_id%TYPE,
    p_course_id IN courses.course_id%TYPE,
    p_message OUT VARCHAR2
)
IS
    v_check VARCHAR2(50);
BEGIN
    v_check := fn_can_enroll(p_student_id, p_course_id);

    IF v_check = 'OK' THEN
        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id,
            enrollment_date,
            status,
            score,
            grade
        )
        VALUES (
            enrollment_seq.NEXTVAL,
            p_student_id,
            p_course_id,
            SYSDATE,
            'Active',
            NULL,
            NULL
        );

        pr_log_action(
            'ENROLL',
            p_student_id,
            p_course_id,
            'Student successfully enrolled'
        );

        p_message := 'Enrollment successful';

    ELSE
        pr_log_action(
            'ENROLL_REJECTED',
            p_student_id,
            p_course_id,
            v_check
        );

        p_message := 'Enrollment rejected: ' || v_check;
    END IF;
END;
/

-- 4. PROCEDURE: pr_record_score
-- Purpose: Validates, rounds and records a student's score.
-- Parameters: p_enrollment_id IN, p_score IN, p_message OUT.
-- Rules: R5, R6, R8, R9.
-- Author: [Friend's Name] - [Friend's ID]

CREATE OR REPLACE PROCEDURE pr_record_score(
    p_enrollment_id IN enrollments.enrollment_id%TYPE,
    p_score IN NUMBER,
    p_message OUT VARCHAR2
)
IS
    v_score NUMBER;
    v_old_score enrollments.score%TYPE;
    v_student_id enrollments.student_id%TYPE;
    v_course_id enrollments.course_id%TYPE;
BEGIN
    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
        pr_log_action(
            'SCORE_REJECTED',
            NULL,
            NULL,
            'Invalid score for enrollment ' || p_enrollment_id
        );

        p_message := 'Rejected: score must be between 0 and 100';
        RETURN;
    END IF;

    -- Read the existing enrollment details for logging.
    BEGIN
        SELECT score, student_id, course_id
        INTO v_old_score, v_student_id, v_course_id
        FROM enrollments
        WHERE enrollment_id = p_enrollment_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            v_old_score := NULL;
            v_student_id := NULL;
            v_course_id := NULL;
    END;

    v_score := p_score;
    pr_round_score(v_score);

    -- Update first, then use SQL%ROWCOUNT to detect a missing ID.
    UPDATE enrollments
    SET score = v_score,
        grade = fn_letter_grade(v_score)
    WHERE enrollment_id = p_enrollment_id;

    IF SQL%ROWCOUNT = 0 THEN
        pr_log_action(
            'SCORE_REJECTED',
            v_student_id,
            v_course_id,
            'Enrollment not found: ' || p_enrollment_id
        );

        p_message := 'Rejected: enrollment not found';
    ELSE
        pr_log_action(
            'SCORE',
            v_student_id,
            v_course_id,
            'Score changed from ' || NVL(TO_CHAR(v_old_score), 'NULL')
            || ' to ' || TO_CHAR(v_score)
        );

        p_message := 'Score saved: ' || TO_CHAR(v_score)
                     || ' (' || fn_letter_grade(v_score) || ')';
    END IF;
END;
/

-- 5. PROCEDURE: pr_recalculate_gpa
-- Purpose: Recalculates a student's GPA from graded enrollments.
-- Parameters: p_student_id IN, p_old_gpa OUT, p_new_gpa OUT.
-- Rules: R7, R8, R9.
-- Author: [Friend's Name] - [Friend's ID]

CREATE OR REPLACE PROCEDURE pr_recalculate_gpa(
    p_student_id IN students.student_id%TYPE,
    p_old_gpa OUT students.gpa%TYPE,
    p_new_gpa OUT students.gpa%TYPE
)
IS
    v_average NUMBER;
BEGIN
    SELECT gpa
    INTO p_old_gpa
    FROM students
    WHERE student_id = p_student_id;

    v_average := fn_student_average(p_student_id);

    -- Keep the current GPA if no graded enrollment exists.
    IF v_average IS NULL THEN
        p_new_gpa := p_old_gpa;
        RETURN;
    END IF;

    p_new_gpa := ROUND(v_average / 25, 2);

    IF p_new_gpa <> p_old_gpa THEN
        UPDATE students
        SET gpa = p_new_gpa
        WHERE student_id = p_student_id;

        pr_log_action(
            'GPA_UPDATE',
            p_student_id,
            NULL,
            'GPA changed from ' || TO_CHAR(p_old_gpa)
            || ' to ' || TO_CHAR(p_new_gpa)
        );
    END IF;
END;
/

-- 6. CHECK PROCEDURE COMPILATION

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

-- 7. CHECK COMPILATION ERRORS

SELECT name, type, line, position, text
FROM user_errors
WHERE name IN (
    'PR_LOG_ACTION',
    'PR_ROUND_SCORE',
    'PR_ENROLL_STUDENT',
    'PR_RECORD_SCORE',
    'PR_RECALCULATE_GPA'
)
ORDER BY name, sequence;

PROMPT PHASE 2 COMPLETED.
