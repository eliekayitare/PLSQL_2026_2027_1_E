-- =====================================================
-- 1. PROCEDURE: pr_log_action
-- Purpose : Records an action in REGISTRAR_LOG.
-- Params  :
--   p_action     IN VARCHAR2
--   p_student_id IN NUMBER
--   p_course_id  IN NUMBER DEFAULT NULL
--   p_details    IN VARCHAR2 DEFAULT NULL
-- Returns : None
-- Rules   : R8, R9
-- Author  : Timee Niwe | ID: 20251SEN047
-- =====================================================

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
END pr_log_action;
/
-- =====================================================
-- 2. PROCEDURE: pr_round_score
-- Purpose : Rounds a score to the nearest 0.5.
-- Params  : p_score IN OUT NUMBER
-- Returns : Updated score through p_score.
-- Rules   : R5, R9
-- Author  : Timee Niwe | ID: 20251SEN047
-- =====================================================

CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
)
IS
BEGIN
    p_score := ROUND(p_score * 2) / 2;
END pr_round_score;
/
-- =====================================================
-- 3. PROCEDURE: pr_enroll_student
-- Purpose : Enrolls a student in a course.
-- Params  :
--   p_student_id IN NUMBER
--   p_course_id  IN NUMBER
--   p_message    OUT VARCHAR2
-- Returns : Enrollment result through p_message.
-- Rules   : R1, R2, R3, R4, R8, R9
-- Author  : Timee Niwe | ID: 20251SEN047
-- =====================================================

CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE,
    p_message    OUT VARCHAR2
)
IS
    v_result     VARCHAR2(50);
    v_student_name VARCHAR2(100);
    v_course_code courses.course_code%TYPE;
BEGIN
    v_result := fn_can_enroll(p_student_id, p_course_id);

    IF v_result = 'OK' THEN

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

        v_student_name := fn_student_name(p_student_id);

        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;

        pr_log_action(
            'ENROLL',
            p_student_id,
            p_course_id,
            'Student enrolled successfully'
        );

        p_message := 'Enrolled: ' || v_student_name ||
                     ' in ' || v_course_code;

    ELSE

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
-- =====================================================
-- 4. PROCEDURE: pr_record_score
-- Purpose : Records and validates a student's score.
-- Params  :
--   p_enrollment_id IN NUMBER
--   p_score         IN NUMBER
--   p_message       OUT VARCHAR2
-- Returns : Score result through p_message.
-- Rules   : R5, R6, R8, R9
-- Author  : Timee Niwe | ID: 20251SEN047
-- =====================================================

CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN enrollments.enrollment_id%TYPE,
    p_score         IN NUMBER,
    p_message       OUT VARCHAR2
)
IS
    v_score       NUMBER := p_score;
    v_old_score   enrollments.score%TYPE;
    v_student_id  enrollments.student_id%TYPE;
    v_course_id   enrollments.course_id%TYPE;
    v_grade       enrollments.grade%TYPE;
BEGIN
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

    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN

        pr_log_action(
            'SCORE_REJECTED',
            v_student_id,
            v_course_id,
            'Invalid score: ' || p_score
        );

        p_message := 'Rejected: Score must be between 0 and 100';

    ELSE

        pr_round_score(v_score);
        v_grade := fn_letter_grade(v_score);

        UPDATE enrollments
        SET score = v_score,
            grade = v_grade
        WHERE enrollment_id = p_enrollment_id;

        pr_log_action(
            'SCORE',
            v_student_id,
            v_course_id,
            'Old score: ' || NVL(TO_CHAR(v_old_score), 'NULL') ||
            ', New score: ' || v_score
        );

        p_message := 'Score saved: ' || v_score ||
                     ' (' || v_grade || ')';

    END IF;
END pr_record_score;
/
-- =====================================================
-- 5. PROCEDURE: pr_recalculate_gpa
-- Purpose : Recalculates and updates a student's GPA.
-- Params  :
--   p_student_id IN NUMBER
--   p_old_gpa    OUT NUMBER
--   p_new_gpa    OUT NUMBER
-- Returns : Old and new GPA through OUT parameters.
-- Rules   : R7, R8, R9
-- Author  : Timee Niwe | ID: 20251SEN047
-- =====================================================

CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN students.student_id%TYPE,
    p_old_gpa    OUT students.gpa%TYPE,
    p_new_gpa    OUT students.gpa%TYPE
)
IS
    v_average NUMBER;
BEGIN
    SELECT gpa
    INTO p_old_gpa
    FROM students
    WHERE student_id = p_student_id;

    v_average := fn_student_average(p_student_id);

    IF v_average IS NULL THEN
        p_new_gpa := p_old_gpa;
        RETURN;
    END IF;

    p_new_gpa := ROUND(LEAST(v_average / 25, 4.00), 2);

    IF p_new_gpa <> p_old_gpa THEN

        UPDATE students
        SET gpa = p_new_gpa
        WHERE student_id = p_student_id;

        pr_log_action(
            'GPA_UPDATE',
            p_student_id,
            NULL,
            'Old GPA: ' || p_old_gpa ||
            ', New GPA: ' || p_new_gpa
        );

    END IF;
END pr_recalculate_gpa;
/
