-- ============================================================================
-- Assignment 4 - Phase 2: Core Procedures
-- Author : Bintou Adam Abakar  ID: 28878
-- ============================================================================

-- 2.1 pr_log_action
/*
PROCEDURE: pr_log_action
Purpose: inserts one audit row into REGISTRAR_LOG using REGISTRAR_LOG_SEQ
Params p_action IN registrar_log.action%TYPE,
       p_student_id IN registrar_log.student_id%TYPE,
       p_course_id IN registrar_log.course_id%TYPE DEFAULT NULL,
       p_details IN registrar_log.details%TYPE DEFAULT NULL
Rules : R8, R9
Author
==
Bintou Adam Abakar  ID: 28878
==
*/
CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action     IN registrar_log.action%TYPE,
    p_student_id IN registrar_log.student_id%TYPE,
    p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
    p_details    IN registrar_log.details%TYPE DEFAULT NULL
) IS
BEGIN
    INSERT INTO registrar_log (
        log_id,
        action,
        student_id,
        course_id,
        details,
        logged_by,
        logged_at
    ) VALUES (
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

-- 2.2 pr_round_score
/*
PROCEDURE: pr_round_score
Purpose: rounds an IN OUT score to the nearest 0.5
Params p_score IN OUT NUMBER
Rules : R5, R9
Author
==
Bintou Adam Abakar  ID: 28878
==
*/
CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
) IS
BEGIN
    IF p_score IS NOT NULL THEN
        p_score := ROUND(p_score * 2) / 2;
    END IF;
END pr_round_score;
/

-- Short test block for pr_round_score (87.3 -> 87.5)
SET SERVEROUTPUT ON
DECLARE
    v_test_score NUMBER := 87.3;
BEGIN
    pr_round_score(v_test_score);
    DBMS_OUTPUT.PUT_LINE('Rounded 87.3 -> ' || TO_CHAR(v_test_score));
END;
/

-- 2.3 pr_enroll_student
/*
PROCEDURE: pr_enroll_student
Purpose: enrolls a student in a course if fn_can_enroll returns 'OK', or logs rejection
Params p_student_id IN enrollments.student_id%TYPE,
       p_course_id IN enrollments.course_id%TYPE,
       p_message OUT VARCHAR2
Rules : R1, R2, R3, R4, R8, R9
Author
==
Bintou Adam Abakar  ID: 28878
==
*/
CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN  enrollments.student_id%TYPE,
    p_course_id  IN  enrollments.course_id%TYPE,
    p_message    OUT VARCHAR2
) IS
    v_check        VARCHAR2(50);
    v_student_name VARCHAR2(200);
    v_course_code  courses.course_code%TYPE;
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
        ) VALUES (
            enrollment_seq.NEXTVAL,
            p_student_id,
            p_course_id,
            SYSDATE,
            'Active',
            NULL,
            NULL
        );

        v_student_name := fn_student_name(p_student_id);

        SELECT course_code
          INTO v_course_code
          FROM courses
         WHERE course_id = p_course_id;

        p_message := 'Enrolled: ' || v_student_name || ' in ' || v_course_code;
        pr_log_action(
            p_action     => 'ENROLL',
            p_student_id => p_student_id,
            p_course_id  => p_course_id,
            p_details    => p_message
        );
    ELSE
        p_message := 'Rejected: ' || v_check;
        pr_log_action(
            p_action     => 'ENROLL_REJECTED',
            p_student_id => p_student_id,
            p_course_id  => p_course_id,
            p_details    => v_check
        );
    END IF;
END pr_enroll_student;
/

-- 2.4 pr_record_score
/*
PROCEDURE: pr_record_score
Purpose: validates, rounds, and records a score and letter grade for an enrollment
Params p_enrollment_id IN enrollments.enrollment_id%TYPE,
       p_score IN enrollments.score%TYPE,
       p_message OUT VARCHAR2
Rules : R5, R6, R8, R9
Author
==
Bintou Adam Abakar  ID: 28878
==
*/
CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN  enrollments.enrollment_id%TYPE,
    p_score         IN  enrollments.score%TYPE,
    p_message       OUT VARCHAR2
) IS
    v_student_id enrollments.student_id%TYPE;
    v_course_id  enrollments.course_id%TYPE;
    v_old_score  enrollments.score%TYPE;
    v_rounded    enrollments.score%TYPE;
    v_grade      enrollments.grade%TYPE;
BEGIN
    -- Retrieve student_id and course_id if enrollment exists
    BEGIN
        SELECT student_id, course_id, score
          INTO v_student_id, v_course_id, v_old_score
          FROM enrollments
         WHERE enrollment_id = p_enrollment_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            v_student_id := NULL;
            v_course_id  := NULL;
            v_old_score  := NULL;
    END;

    -- Validate score range 0..100 (R5)
    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
        p_message := 'Rejected: score out of range (0-100)';
        pr_log_action(
            p_action     => 'SCORE_REJECTED',
            p_student_id => v_student_id,
            p_course_id  => v_course_id,
            p_details    => 'Enrollment ' || NVL(TO_CHAR(p_enrollment_id), 'NULL') ||
                            ' invalid score ' || NVL(TO_CHAR(p_score), 'NULL')
        );
        RETURN;
    END IF;

    v_rounded := p_score;
    pr_round_score(v_rounded);
    v_grade := fn_letter_grade(v_rounded);

    UPDATE enrollments
       SET score = v_rounded,
           grade = v_grade
     WHERE enrollment_id = p_enrollment_id;

    IF SQL%ROWCOUNT = 0 THEN
        p_message := 'Rejected: enrollment not found';
        pr_log_action(
            p_action     => 'SCORE_REJECTED',
            p_student_id => NULL,
            p_course_id  => NULL,
            p_details    => 'Enrollment ' || TO_CHAR(p_enrollment_id) || ' not found'
        );
    ELSE
        p_message := 'Score saved: ' || TO_CHAR(v_rounded) || ' (' || v_grade || ')';
        pr_log_action(
            p_action     => 'SCORE',
            p_student_id => v_student_id,
            p_course_id  => v_course_id,
            p_details    => 'Enrollment ' || TO_CHAR(p_enrollment_id) ||
                            ' old score: ' || NVL(TO_CHAR(v_old_score), 'NULL') ||
                            ', new score: ' || TO_CHAR(v_rounded)
        );
    END IF;
END pr_record_score;
/

-- 2.5 pr_recalculate_gpa
/*
PROCEDURE: pr_recalculate_gpa
Purpose: recalculates and updates a student's GPA according to R7 using fn_student_average
Params p_student_id IN students.student_id%TYPE,
       p_old_gpa OUT students.gpa%TYPE,
       p_new_gpa OUT students.gpa%TYPE
Rules : R7, R8, R9
Author
==
Bintou Adam Abakar  ID: 28878
==
*/
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN  students.student_id%TYPE,
    p_old_gpa    OUT students.gpa%TYPE,
    p_new_gpa    OUT students.gpa%TYPE
) IS
    v_avg NUMBER;
BEGIN
    SELECT gpa
      INTO p_old_gpa
      FROM students
     WHERE student_id = p_student_id;

    v_avg := fn_student_average(p_student_id);

    IF v_avg IS NULL THEN
        p_new_gpa := p_old_gpa;
        RETURN;
    END IF;

    p_new_gpa := ROUND(LEAST(v_avg / 25, 4.00), 2);

    IF NVL(p_old_gpa, -1) <> p_new_gpa THEN
        UPDATE students
           SET gpa = p_new_gpa
         WHERE student_id = p_student_id;

        pr_log_action(
            p_action     => 'GPA_UPDATE',
            p_student_id => p_student_id,
            p_course_id  => NULL,
            p_details    => 'GPA changed from ' || NVL(TO_CHAR(p_old_gpa), 'NULL') ||
                            ' to ' || TO_CHAR(p_new_gpa)
        );
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        p_old_gpa := NULL;
        p_new_gpa := NULL;
END pr_recalculate_gpa;
/