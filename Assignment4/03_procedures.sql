
-- PHASE 2: core procedures
SET SERVEROUTPUT ON;

-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose : writes one audit row to REGISTRAR_LOG
-- Params  : p_action IN VARCHAR2,
--           p_student_id IN NUMBER,
--           p_course_id IN NUMBER DEFAULT NULL,
--           p_details IN VARCHAR2 DEFAULT NULL
-- Returns : none
-- Rules   : R8; deliberately has no COMMIT/ROLLBACK
-- Author  : [Muhirwa Cyusa Brillant] | ID: [29609]
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action     IN registrar_log.action%TYPE,
    p_student_id IN registrar_log.student_id%TYPE,
    p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
    p_details    IN registrar_log.details%TYPE DEFAULT NULL
)
IS
BEGIN
    INSERT INTO registrar_log
        (log_id, action, student_id, course_id, details, logged_by, logged_at)
    VALUES
        (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
         p_details, USER, SYSDATE);
END;
/

-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose : rounds a score to the nearest 0.5
-- Params  : p_score IN OUT NUMBER
-- Returns : rounded score in p_score
-- Rules   : R5
-- Author  : [Muhirwa Cyusa Brillant] | ID: [29609]
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
)
IS
BEGIN
    p_score := ROUND(p_score * 2) / 2;
END;
/

-- Short test
DECLARE
    v_score NUMBER := 87.3;
BEGIN
    pr_round_score(v_score);
    DBMS_OUTPUT.PUT_LINE('Rounded score = ' || TO_CHAR(v_score));
END;
/

-- ===========================================
-- PROCEDURE: pr_enroll_student
-- Purpose : validates and creates an enrollment
-- Params  : p_student_id IN students.student_id%TYPE,
--           p_course_id IN courses.course_id%TYPE,
--           p_message OUT VARCHAR2
-- Returns : message through p_message
-- Rules   : R1, R2, R3, R4, R8
-- Author  : [Muhirwa CCyusa Brillant] | ID: [29609]
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE,
    p_message    OUT VARCHAR2
)
IS
    v_reason VARCHAR2(100);
    v_name students.first_name%TYPE;
    v_course_code courses.course_code%TYPE;
BEGIN
    v_reason := fn_can_enroll(p_student_id, p_course_id);

    IF v_reason = 'OK' THEN
        INSERT INTO enrollments
            (enrollment_id, student_id, course_id, enrollment_date, status, score, grade)
        VALUES
            (enrollment_seq.NEXTVAL, p_student_id, p_course_id,
             SYSDATE, 'Active', NULL, NULL);

        SELECT course_code
          INTO v_course_code
          FROM courses
         WHERE course_id = p_course_id;

        p_message := 'Enrolled: ' || fn_student_name(p_student_id)
                     || ' in ' || v_course_code;

        pr_log_action('ENROLL', p_student_id, p_course_id, p_message);
    ELSE
        p_message := 'Rejected: ' || v_reason;
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_reason);
    END IF;
EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
        p_message := 'Rejected: ALREADY ENROLLED';
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id,
                      'ALREADY ENROLLED (duplicate key)');
END;
/

-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose : validates, rounds and records an enrollment score
-- Params  : p_enrollment_id IN enrollments.enrollment_id%TYPE,
--           p_score IN NUMBER,
--           p_message OUT VARCHAR2
-- Returns : message through p_message
-- Rules   : R5, R6, R8
-- Author  : [Muhirwa Cyusa Brillant] | ID: [29609]
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN NUMBER,
    p_score         IN NUMBER,
    p_message       OUT VARCHAR2
)
IS
    v_student_id NUMBER;
    v_course_id  NUMBER;
    v_old_score  NUMBER;
    v_score      NUMBER := p_score;
    v_grade      VARCHAR2(2);
BEGIN
    -- Resolve the enrollment first.
    BEGIN
        SELECT student_id, course_id, score
          INTO v_student_id, v_course_id, v_old_score
          FROM enrollments
         WHERE enrollment_id = p_enrollment_id;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            p_message := 'Rejected: enrollment not found';

            pr_log_action(
                'SCORE_REJECTED',
                NULL,
                NULL,
                'Enrollment ' || p_enrollment_id || ' not found'
            );
            RETURN;
    END;

    -- Reject scores outside the valid range.
    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
        p_message := 'Rejected, score unchanged: invalid score';

        pr_log_action(
            'SCORE_REJECTED',
            v_student_id,
            v_course_id,
            'Enrollment ' || p_enrollment_id ||
            '; old score=' || NVL(TO_CHAR(v_old_score), 'NULL') ||
            '; rejected score=' || NVL(TO_CHAR(p_score), 'NULL')
        );
        RETURN;
    END IF;

    -- Round the score to the nearest 0.5.
    pr_round_score(v_score);

    -- Calculate the letter grade.
    v_grade := fn_letter_grade(v_score);

    -- Save the score and grade.
    UPDATE enrollments
       SET score = v_score,
           grade = v_grade
     WHERE enrollment_id = p_enrollment_id;

    IF SQL%ROWCOUNT = 0 THEN
        p_message := 'Rejected: enrollment not found';

        pr_log_action(
            'SCORE_REJECTED',
            v_student_id,
            v_course_id,
            'Enrollment ' || p_enrollment_id ||
            ' not found during update'
        );
        RETURN;
    END IF;

    -- Return success and log the change.
    p_message := 'Score saved: ' || TO_CHAR(v_score) ||
                 ' (' || v_grade || ')';

    pr_log_action(
        'SCORE',
        v_student_id,
        v_course_id,
        'Enrollment ' || p_enrollment_id ||
        '; old score=' || NVL(TO_CHAR(v_old_score), 'NULL') ||
        '; new score=' || TO_CHAR(v_score) ||
        '; grade=' || v_grade
    );
END;
/
-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose : recalculates one student's GPA from graded scores
-- Params  : p_student_id IN students.student_id%TYPE,
--           p_old_gpa OUT NUMBER, p_new_gpa OUT NUMBER
-- Returns : old and new GPA through OUT parameters
-- Rules   : R7, R8
-- Author  : [Muhirwa Cyusa Brillant] | ID: [29609]
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN students.student_id%TYPE,
    p_old_gpa    OUT NUMBER,
    p_new_gpa    OUT NUMBER
)
IS
    v_average NUMBER;
BEGIN
    SELECT gpa
      INTO p_old_gpa
      FROM students
     WHERE student_id = p_student_id;

    p_new_gpa := p_old_gpa;
    v_average := fn_student_average(p_student_id);

    IF v_average IS NULL THEN
        RETURN;
    END IF;

    p_new_gpa := LEAST(4.00, ROUND(v_average / 25, 2));

    IF NVL(p_old_gpa, -1) <> NVL(p_new_gpa, -1) THEN
        UPDATE students
           SET gpa = p_new_gpa
         WHERE student_id = p_student_id;

        pr_log_action('GPA_UPDATE', p_student_id, NULL,
                      'GPA ' || NVL(TO_CHAR(p_old_gpa), 'NULL') ||
                      ' -> ' || TO_CHAR(p_new_gpa));
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        p_old_gpa := NULL;
        p_new_gpa := NULL;
END;
/
