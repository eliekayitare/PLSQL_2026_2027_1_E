-- ===========================================
-- PHASE 2: CORE PROCEDURES
-- Student : Umuhoza Chanisse
-- ID      : 27769
-- ===========================================





-- ===========================================
-- PHASE 2.1: LOG ACTION PROCEDURE
-- ===========================================

-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose   : Records registrar activities
-- Params    : p_action, p_student_id,
--             p_course_id, p_details
-- Returns   : No direct return value
-- Rules     : R8, R9
-- Author    : Umuhoza Chanisse | ID: 27769
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action     IN registrar_log.action%TYPE,
    p_student_id IN registrar_log.student_id%TYPE,
    p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
    p_details    IN registrar_log.details%TYPE DEFAULT NULL
)
IS
BEGIN
    INSERT INTO registrar_log (log_id,action,student_id,course_id,details,logged_by,logged_at
    )
    VALUES (
        registrar_log_seq.NEXTVAL,
        p_action,
        p_student_id,
        p_course_id,
        p_details,
        USER,
        SYSDATE);
END pr_log_action;
/






-- ===========================================
-- PHASE 2.2: SCORE ROUNDING PROCEDURE
-- ===========================================

-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose   : Rounds a score to the nearest 0.5
-- Params    : p_score IN OUT NUMBER
-- Returns   : Rounded score through p_score
-- Rules     : R5
-- Author    : Umuhoza Chanisse | ID: 27769
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
)
IS
BEGIN
    p_score := ROUND(p_score * 2) / 2;
END pr_round_score;
/


-- ===========================================
-- TEST: pr_round_score
-- Expected result: 87.5
-- ===========================================

DECLARE
    v_score NUMBER := 87.3;
BEGIN
    pr_round_score(v_score);
    DBMS_OUTPUT.PUT_LINE('Score after rounding: ' || v_score);
END;
/


-- ===========================================
-- TEST: pr_round_score
-- Expected result: 87.5
-- ===========================================

DECLARE
    v_score NUMBER := 87.3;
BEGIN
    pr_round_score(v_score);
    DBMS_OUTPUT.PUT_LINE('Score after rounding: ' || v_score);
END;
/






-- ===========================================
-- PHASE 2.3: STUDENT ENROLLMENT PROCEDURE
-- ===========================================

-- ===========================================
-- PROCEDURE: pr_enroll_student
-- Purpose   : Enrolls a student in a course
-- Params    : p_student_id IN,
--             p_course_id IN,
--             p_message OUT VARCHAR2
-- Returns   : Enrollment success or rejection message
-- Rules     : R1, R2, R3, R4, R8, R9
-- Author    : Umuhoza Chanisse | ID: 27769
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE,
    p_message    OUT VARCHAR2
)
IS
    v_reason       VARCHAR2(100);
    v_student_name VARCHAR2(200);
    v_course_code  courses.course_code%TYPE;
BEGIN
    -- Check enrollment eligibility
    v_reason := fn_can_enroll(p_student_id, p_course_id);

    IF v_reason = 'OK' THEN

        -- Get student name
        v_student_name := fn_student_name(p_student_id);

        -- Get course code
        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;

        -- Insert enrollment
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

        -- Log successful enrollment
        pr_log_action(
            'ENROLL',
            p_student_id,
            p_course_id,
            'Student enrolled successfully'
        );

        -- Return success message
        p_message := 'Enrolled: ' || v_student_name ||
                     ' in ' || v_course_code;

    ELSE

        -- Log rejected enrollment with reason
        pr_log_action(
            'ENROLL_REJECTED',
            p_student_id,
            p_course_id,
            v_reason
        );

        -- Return rejection message
        p_message := 'Rejected: ' || v_reason;

    END IF;
END pr_enroll_student;
/



Successful enrollment:

-- ===========================================
-- TEST: pr_enroll_student - SUCCESS
-- ===========================================

DECLARE
    v_message VARCHAR2(200);
BEGIN
    pr_enroll_student(1020, 103, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/


Rejected enrollment:

-- ===========================================
-- TEST: pr_enroll_student - REJECTED
-- ===========================================

DECLARE
    v_message VARCHAR2(200);
BEGIN
    pr_enroll_student(1020, 103, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/






-- ===========================================
-- PHASE 2.4: SCORE RECORDING PROCEDURE
-- ===========================================

-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose   : Records and grades a student's score
-- Params    : p_enrollment_id IN,
--             p_score IN,
--             p_message OUT VARCHAR2
-- Returns   : Score saved or rejection message
-- Rules     : R5, R6, R8, R9
-- Author    : Umuhoza Chanisse | ID: 27769
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN enrollments.enrollment_id%TYPE,
    p_score         IN enrollments.score%TYPE,
    p_message       OUT VARCHAR2
)
IS
    v_student_id  enrollments.student_id%TYPE;
    v_course_id   enrollments.course_id%TYPE;
    v_old_score   enrollments.score%TYPE;
    v_new_score   enrollments.score%TYPE;
    v_grade       enrollments.grade%TYPE;
BEGIN
    -- Get enrollment information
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

            p_message := 'Rejected: ENROLLMENT NOT FOUND';
            RETURN;
    END;

    -- Reject scores outside the allowed range
    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
        pr_log_action(
            'SCORE_REJECTED',
            v_student_id,
            v_course_id,
            'Invalid score: ' || p_score
        );

        p_message := 'Rejected: SCORE MUST BE BETWEEN 0 AND 100';

    ELSE
        v_new_score := p_score;
        pr_round_score(v_new_score);

        v_grade := fn_letter_grade(v_new_score);

        UPDATE enrollments
        SET score = v_new_score,
            grade = v_grade
        WHERE enrollment_id = p_enrollment_id;

        IF SQL%ROWCOUNT = 0 THEN
            pr_log_action(
                'SCORE_REJECTED',
                v_student_id,
                v_course_id,
                'Enrollment not found: ' || p_enrollment_id
            );

            p_message := 'Rejected: ENROLLMENT NOT FOUND';
        ELSE
            pr_log_action(
                'SCORE',
                v_student_id,
                v_course_id,
                'Old score: ' || NVL(TO_CHAR(v_old_score), 'NULL') ||
                ', New score: ' || TO_CHAR(v_new_score)
            );

            p_message := 'Score saved: ' || TO_CHAR(v_new_score) ||
                         ' (' || v_grade || ')';
        END IF;
    END IF;
END pr_record_score;
/



Test valid score:


-- ===========================================
-- TEST: pr_record_score - VALID SCORE
-- Input score : 87.3
-- Expected    : Score saved: 87.5 (B)
-- ===========================================

DECLARE
    v_message VARCHAR2(200);
BEGIN
    pr_record_score(3, 87.3, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/


Test invalid score:


-- ===========================================
-- TEST: pr_record_score - INVALID SCORE
-- Input score : 105
-- Expected    : Rejected: SCORE MUST BE BETWEEN 0 AND 100
-- ===========================================

DECLARE
    v_message VARCHAR2(200);
BEGIN
    pr_record_score(3, 105, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/


Test nonexistent enrollment:


-- ===========================================
-- TEST: pr_record_score - ENROLLMENT NOT FOUND
-- Input ID    : 99999
-- Expected    : Rejected: ENROLLMENT NOT FOUND
-- ===========================================

DECLARE
    v_message VARCHAR2(200);
BEGIN
    pr_record_score(99999, 87.3, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/







-- ===========================================
-- PHASE 2.5: GPA RECALCULATION PROCEDURE
-- ===========================================

-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose   : Recalculates and updates student GPA
-- Params    : p_student_id IN,
--             p_old_gpa OUT,
--             p_new_gpa OUT
-- Returns   : Previous and recalculated GPA
-- Rules     : R7, R8, R9
-- Author    : Umuhoza Chanisse | ID: 27769
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN students.student_id%TYPE,
    p_old_gpa    OUT students.gpa%TYPE,
    p_new_gpa    OUT students.gpa%TYPE
)
IS
    v_average NUMBER;
BEGIN
    -- Get the student's current GPA
    BEGIN
        SELECT gpa
        INTO p_old_gpa
        FROM students
        WHERE student_id = p_student_id;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            p_old_gpa := NULL;
            p_new_gpa := NULL;
            RETURN;
    END;

    -- Initially keep the current GPA
    p_new_gpa := p_old_gpa;

    -- Calculate the average of graded courses
    v_average := fn_student_average(p_student_id);

    -- If there are no graded courses, do nothing
    IF v_average IS NULL THEN
        RETURN;
    END IF;

    -- Calculate the new GPA using R7
    p_new_gpa := ROUND(LEAST(v_average / 25, 4), 2);

    -- Update and log only when the GPA changes
    IF p_old_gpa IS NULL OR p_old_gpa <> p_new_gpa THEN

        UPDATE students
        SET gpa = p_new_gpa
        WHERE student_id = p_student_id;

        pr_log_action(
            'GPA_UPDATE',
            p_student_id,
            NULL,
            'Old GPA: ' || NVL(TO_CHAR(p_old_gpa), 'NULL') ||
            ', New GPA: ' || TO_CHAR(p_new_gpa)
        );

    END IF;
END pr_recalculate_gpa;
/



Student with graded courses:


-- ===========================================
-- TEST: pr_recalculate_gpa - GRADED STUDENT
-- Student ID : 1019
-- Old GPA    : 3.80
-- New GPA    : 3.53
-- ===========================================

SAVEPOINT before_gpa_test;

DECLARE
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    pr_recalculate_gpa(
        1019,
        v_old_gpa,
        v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE('Old GPA: ' || v_old_gpa);
    DBMS_OUTPUT.PUT_LINE('New GPA: ' || v_new_gpa);
END;
/


Student with no graded courses:


-- ===========================================
-- TEST: pr_recalculate_gpa - NO GRADED COURSES
-- Student ID : 1028
-- Current GPA: 2.80
-- Expected   : Old GPA = 2.80, New GPA = 2.80
-- ===========================================

DECLARE
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    pr_recalculate_gpa(
        1028,
        v_old_gpa,
        v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE('Old GPA: ' || v_old_gpa);
    DBMS_OUTPUT.PUT_LINE('New GPA: ' || v_new_gpa);
END;
/

