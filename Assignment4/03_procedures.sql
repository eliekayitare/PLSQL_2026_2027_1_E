
-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose : Records registrar actions in the log
-- Params  : p_action IN VARCHAR2
--           p_student_id IN students.student_id%TYPE
--           p_course_id IN courses.course_id%TYPE DEFAULT NULL
--           p_details IN VARCHAR2 DEFAULT NULL
-- Returns : None
-- Rules   : R8, R9
-- Names  : Ghislaine Isimbi Kabera | ID: 28036
-- ===========================================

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
        details
    )
    VALUES (
        registrar_log_seq.NEXTVAL,
        p_action,
        p_student_id,
        p_course_id,
        p_details
    );
END pr_log_action;
/


-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose : Rounds a score to the nearest 0.5
-- Params  : p_score IN OUT NUMBER
-- Returns : Rounded score through p_score
-- Rules   : R5, R9
-- Names  : Ghislaine Isimbi Kabera | ID: 28036
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_round_score(
    p_score IN OUT NUMBER
)
IS
BEGIN
    p_score := ROUND(p_score * 2) / 2;
END pr_round_score;
/


-- Test: IN OUT parameter
SET SERVEROUTPUT ON;

DECLARE
    v_score NUMBER := 87.3;
BEGIN
    DBMS_OUTPUT.PUT_LINE('Before rounding: ' || v_score);

    pr_round_score(v_score);

    DBMS_OUTPUT.PUT_LINE('After rounding: ' || v_score);
END;
/


-- ===========================================
-- PROCEDURE: pr_enroll_student
-- Purpose : Enrolls eligible students in courses
-- Params  : p_student_id IN students.student_id%TYPE
--           p_course_id IN courses.course_id%TYPE
--           p_message OUT VARCHAR2
-- Returns : Enrollment or rejection message
-- Rules   : R1, R2, R3, R4, R8, R9
-- Names  : Ghislaine Isimbi Kabera | ID: 28036
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_enroll_student(
    p_student_id IN students.student_id%TYPE,
    p_course_id IN courses.course_id%TYPE,
    p_message OUT VARCHAR2
)
IS
    v_result VARCHAR2(30);
    v_course_code courses.course_code%TYPE;
BEGIN
    -- Check enrollment eligibility
    v_result := fn_can_enroll(p_student_id, p_course_id);

    IF v_result = 'OK' THEN

        -- Get the course code
        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;

        -- Insert the new enrollment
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

        -- Record successful enrollment
        pr_log_action(
            'ENROLL',
            p_student_id,
            p_course_id,
            'Student enrolled successfully'
        );

        p_message := 'Enrolled: ' ||
                     fn_student_name(p_student_id) ||
                     ' in ' || v_course_code;

    ELSE
        -- Record rejected enrollment
        pr_log_action(
            'ENROLL_REJECTED',
            p_student_id,
            p_course_id,
            v_result
        );

        p_message := 'Rejected: ' || v_result;
    END IF;
END pr_enroll_student;
/

-- ===========================================
-- PROCEDURE: pr_enroll_student
-- Purpose : Enrolls eligible students in courses
-- Params  : p_student_id IN students.student_id%TYPE
--           p_course_id IN courses.course_id%TYPE
--           p_message OUT VARCHAR2
-- Returns : Enrollment or rejection message
-- Rules   : R1, R2, R3, R4, R8, R9
-- Names  : Ghislaine Isimbi Kabera | ID: 28036
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_enroll_student(
    p_student_id IN students.student_id%TYPE,
    p_course_id IN courses.course_id%TYPE,
    p_message OUT VARCHAR2
)
IS
    v_result VARCHAR2(30);
    v_course_code courses.course_code%TYPE;
BEGIN
    -- Check enrollment eligibility
    v_result := fn_can_enroll(p_student_id, p_course_id);

    IF v_result = 'OK' THEN

        -- Get the course code
        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;

        -- Insert the new enrollment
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

        -- Record successful enrollment
        pr_log_action(
            'ENROLL',
            p_student_id,
            p_course_id,
            'Student enrolled successfully'
        );

        p_message := 'Enrolled: ' ||
                     fn_student_name(p_student_id) ||
                     ' in ' || v_course_code;

    ELSE
        -- Record rejected enrollment
        pr_log_action(
            'ENROLL_REJECTED',
            p_student_id,
            p_course_id,
            v_result
        );

        p_message := 'Rejected: ' || v_result;
    END IF;
END pr_enroll_student;
/


-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose : Records a student's score and grade
-- Params  : p_enrollment_id IN NUMBER
--           p_score IN NUMBER
--           p_message OUT VARCHAR2
-- Returns : Success or rejection message
-- Rules   : R5, R6, R8, R9
-- Names  : Ghislaine Isimbi Kabera | ID: 28036
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_record_score(
    p_enrollment_id IN enrollments.enrollment_id%TYPE,
    p_score IN NUMBER,
    p_message OUT VARCHAR2
)
IS
    v_student_id enrollments.student_id%TYPE;
    v_course_id enrollments.course_id%TYPE;
    v_score NUMBER;
    v_grade VARCHAR2(1);
BEGIN
    -- Check if enrollment exists
    BEGIN
        SELECT student_id, course_id
        INTO v_student_id, v_course_id
        FROM enrollments
        WHERE enrollment_id = p_enrollment_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            p_message := 'Rejected: ENROLLMENT NOT FOUND';
            RETURN;
    END;

    -- Validate score range
    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
        pr_log_action(
            'SCORE_REJECTED',
            v_student_id,
            v_course_id,
            'INVALID SCORE'
        );

        p_message := 'Rejected: INVALID SCORE';
        RETURN;
    END IF;

    -- Round score using the helper procedure
    v_score := p_score;
    pr_round_score(v_score);

    -- Calculate letter grade
    v_grade := fn_letter_grade(v_score);

    -- Update enrollment
    UPDATE enrollments
    SET score = v_score,
        grade = v_grade
    WHERE enrollment_id = p_enrollment_id;

    -- Log successful score update
    pr_log_action(
        'SCORE',
        v_student_id,
        v_course_id,
        'Score recorded: ' || v_score ||
        ', Grade: ' || v_grade
    );

    p_message := 'Score recorded successfully';
END pr_record_score;
/


-- ==========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose: Calculate and update student GPA
-- Parameters: Student ID and output message
-- Rules: R7, R8, R9
-- ==========================================

CREATE OR REPLACE PROCEDURE pr_recalculate_gpa(
    p_student_id IN NUMBER,
    p_message OUT VARCHAR2
)
IS
    v_average NUMBER;
    v_gpa NUMBER;
    v_count NUMBER;
BEGIN
    -- Check if student exists
    SELECT COUNT(*) INTO v_count
    FROM students
    WHERE student_id = p_student_id;

    IF v_count = 0 THEN
        p_message := 'Rejected: STUDENT NOT FOUND';
        RETURN;
    END IF;

    -- Get average score
    v_average := fn_student_average(p_student_id);

    IF v_average IS NULL THEN
        p_message := 'No graded courses';
        RETURN;
    END IF;

    -- Calculate GPA
    v_gpa := LEAST(4, ROUND(v_average / 25, 2));

    -- Update GPA
    UPDATE students
    SET gpa = v_gpa
    WHERE student_id = p_student_id;

    -- Save action in log
    pr_log_action(
        'GPA_UPDATE',
        p_student_id,
        NULL,
        'GPA updated to ' || v_gpa
    );

    p_message := 'GPA updated to ' || v_gpa;
END;
/
