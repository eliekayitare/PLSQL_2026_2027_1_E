SET SERVEROUTPUT ON;

-- ===========================================
-- PROCEDURE: pr_log_action (2.1)
-- Purpose : Inserts a structured audit log entry into REGISTRAR_LOG.
-- Rules   : R8 (Comprehensive Audit Logging)
-- Author  : Isano Manyovu Prince Julien | ID: 29762
-- ===========================================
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

-- ===========================================
-- PROCEDURE: pr_round_score (2.2)
-- Purpose : Rounds a score to the nearest 0.5
-- Rules   : R5
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
)
IS
BEGIN
    IF p_score IS NOT NULL THEN
        p_score := ROUND(p_score * 2) / 2;
    END IF;
END pr_round_score;
/

-- ===========================================
-- PROCEDURE: pr_enroll_student (2.3)
-- Purpose : Orchestrates student course registration.
-- Rules   : R1, R2, R3, R4, R8
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN NUMBER,
    p_course_id  IN NUMBER,
    p_message    OUT VARCHAR2
)
IS
    v_validation_result VARCHAR2(100);
    v_student_name      VARCHAR2(100);
    v_course_code       VARCHAR2(20);
BEGIN
    v_validation_result := fn_can_enroll(p_student_id, p_course_id);

    IF v_validation_result = 'OK' THEN
        SELECT first_name || ' ' || last_name 
          INTO v_student_name 
          FROM students 
         WHERE student_id = p_student_id;

        SELECT course_code 
          INTO v_course_code 
          FROM courses 
         WHERE course_id = p_course_id;

        -- Insert enrollment record using correct column 'enroll_date' (no grade column)
        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id,
            status,
            enroll_date,
            score
        ) VALUES (
            (SELECT NVL(MAX(enrollment_id), 0) + 1 FROM enrollments),
            p_student_id,
            p_course_id,
            'ACTIVE',
            SYSDATE,
            NULL
        );

        pr_log_action(
            p_action     => 'ENROLL',
            p_student_id => p_student_id,
            p_course_id  => p_course_id,
            p_details    => 'Successfully enrolled student in course ID ' || p_course_id
        );

        p_message := 'Enrolled: ' || v_student_name || ' in ' || v_course_code;
    ELSE
        pr_log_action(
            p_action     => 'ENROLL_REJECTED',
            p_student_id => p_student_id,
            p_course_id  => p_course_id,
            p_details    => 'Enrollment rejected due to: ' || v_validation_result
        );

        p_message := 'Rejected: ' || v_validation_result;
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        pr_log_action(
            p_action     => 'ENROLL_REJECTED',
            p_student_id => p_student_id,
            p_course_id  => p_course_id,
            p_details    => 'System error during enrollment: ' || SQLERRM
        );
        p_message := 'Rejected: System error - ' || SQLERRM;
        RAISE;
END pr_enroll_student;
/

-- ===========================================
-- PROCEDURE: pr_record_score (2.4)
-- Purpose : Validates, rounds, and records student exam scores (Rule R5, R6, R8).
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN NUMBER,
    p_score         IN NUMBER,
    p_message       OUT VARCHAR2
)
IS
    v_score      NUMBER := p_score;
    v_old_score  NUMBER;
    v_grade      VARCHAR2(5);
    v_student_id NUMBER;
    v_course_id  NUMBER;
BEGIN
    IF v_score < 0 OR v_score > 100 THEN
        pr_log_action(
            p_action     => 'SCORE_REJECTED',
            p_student_id => NULL,
            p_course_id  => NULL,
            p_details    => 'Score rejected: ' || p_score || ' is outside valid range [0-100].'
        );
        p_message := 'Rejected, score unchanged';
        RETURN;
    END IF;

    BEGIN
        SELECT student_id, course_id, score
          INTO v_student_id, v_course_id, v_old_score
          FROM enrollments
         WHERE enrollment_id = p_enrollment_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            pr_log_action(
                p_action     => 'SCORE_REJECTED',
                p_student_id => NULL,
                p_course_id  => NULL,
                p_details    => 'Score rejected: Enrollment ID ' || p_enrollment_id || ' does not exist.'
            );
            p_message := 'Rejected, enrollment not found';
            RETURN;
    END;

    pr_round_score(v_score);
    v_grade := fn_letter_grade(v_score);

    -- Update only score and status (grades are derived via fn_letter_grade)
    UPDATE enrollments
       SET score = v_score,
           status = 'COMPLETED'
     WHERE enrollment_id = p_enrollment_id;

    pr_log_action(
        p_action     => 'SCORE',
        p_student_id => v_student_id,
        p_course_id  => v_course_id,
        p_details    => 'Score recorded. Old score: ' || NVL(TO_CHAR(v_old_score), 'None') || ', New score: ' || v_score || ', Grade: ' || v_grade
    );

    p_message := 'Score saved: ' || v_score || ' (' || v_grade || ')';

EXCEPTION
    WHEN OTHERS THEN
        pr_log_action(
            p_action     => 'SCORE_REJECTED',
            p_student_id => v_student_id,
            p_course_id  => v_course_id,
            p_details    => 'System error during score recording: ' || SQLERRM
        );
        p_message := 'Rejected: System error - ' || SQLERRM;
        RAISE;
END pr_record_score;
/

-- ===========================================
-- PROCEDURE: pr_recalculate_gpa (2.5)
-- Purpose : Recalculates student GPA using average scores (Rule R7).
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN NUMBER,
    p_old_gpa    OUT NUMBER,
    p_new_gpa    OUT NUMBER
)
IS
    v_avg_score NUMBER;
BEGIN
    SELECT NVL(gpa, 0.00)
      INTO p_old_gpa
      FROM students
     WHERE student_id = p_student_id;

    v_avg_score := fn_student_average(p_student_id);

    IF v_avg_score IS NULL THEN
        p_new_gpa := p_old_gpa;
        RETURN;
    END IF;

    -- R7: GPA = average score / 25, rounded to 2 decimal places, max 4.00
    p_new_gpa := LEAST(ROUND(v_avg_score / 25, 2), 4.00);

    IF NVL(p_old_gpa, -1) <> NVL(p_new_gpa, -1) THEN
        UPDATE students
           SET gpa = p_new_gpa
         WHERE student_id = p_student_id;

        pr_log_action(
            p_action     => 'GPA_UPDATE',
            p_student_id => p_student_id,
            p_course_id  => NULL,
            p_details    => 'GPA recalculated. Old GPA: ' || TO_CHAR(p_old_gpa, 'FM999.00') || ', New GPA: ' || TO_CHAR(p_new_gpa, 'FM999.00')
        );
    ELSE
        p_new_gpa := p_old_gpa;
    END IF;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        p_old_gpa := NULL;
        p_new_gpa := NULL;
    WHEN OTHERS THEN
        RAISE;
END pr_recalculate_gpa;
/