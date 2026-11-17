-- =========================================================================
-- AUCA Registrar Module 
-- Student ID: 29677
-- =========================================================================
--Phase 2: Core procedures.
--Phase 2.1: pr_log_action.
-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose : Writes an action to REGISTRAR_LOG
-- Rules   : R8
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_log_action
(
    p_action      IN registrar_log.action%TYPE,
    p_student_id  IN registrar_log.student_id%TYPE,
    p_course_id   IN registrar_log.course_id%TYPE DEFAULT NULL,
    p_details     IN registrar_log.details%TYPE DEFAULT NULL
)
IS
BEGIN
    INSERT INTO registrar_log
    (log_id,action,student_id,course_id,details,logged_by,logged_at )
    VALUES
    ( registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,p_details,
        USER,
        SYSDATE
    );
END;
/

--procedure 2.2: pr_round_score.
-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose : Rounds score to nearest 0.5
-- Rules   : R5
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_round_score
(
    p_score IN OUT NUMBER
)
IS
BEGIN
    p_score := ROUND(p_score * 2) / 2;
END;
/
--Calling the procedure
DECLARE
    v_score NUMBER := 87.3;
BEGIN
    DBMS_OUTPUT.PUT_LINE('Before: ' || v_score);
    pr_round_score(v_score);
    DBMS_OUTPUT.PUT_LINE('After : ' || v_score);
END;
/
--Procedure 2.3: pr_enroll_student.
CREATE OR REPLACE PROCEDURE pr_enroll_student
(
p_student_id IN students.student_id%TYPE,
p_course_id IN courses.course_id%TYPE,
p_message OUT VARCHAR2
)
IS 
v_result VARCHAR2(50);
v_student VARCHAR2(100);
v_course_code VARCHAR2(20);
BEGIN
v_result := fn_can_enroll
( p_student_id, p_course_id );
IF v_result = 'OK' THEN
INSERT INTO enrollments
(enrollment_id, student_id, course_id, enrollment_date,status, score,grade)
VALUES(
enrollment_seq.NEXTVAL,
p_student_id,
p_course_id,
SYSDATE,
'Active',
NULL,
NULL
);
v_student := fn_student_name(p_student_id);
SELECT course_code INTO v_course_code FROM courses 
WHERE course_id = p_course_id;
pr_log_action(
'ENROLL',
p_student_id,
p_course_id,
'Enrollment successful'
);
p_message := 'Enrolled: ' || v_student || ' in ' || v_course_code;
ELSE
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

--Procedure 2.4: pr_record_score.
CREATE OR REPLACE PROCEDURE pr_record_score
(
    p_enrollment_id IN enrollments.enrollment_id%TYPE,
    p_score         IN NUMBER,
    p_message       OUT VARCHAR2
)
IS
    v_score NUMBER := p_score;
    v_grade VARCHAR2(2);
    v_old_score NUMBER;

BEGIN
    IF p_score < 0 OR p_score > 100 THEN
        pr_log_action(
            'SCORE_REJECTED',
            NULL,
            NULL,
            'Invalid score: ' || p_score
        );
        p_message := 'Rejected, score unchanged';
        RETURN;
    END IF;
    BEGIN
        SELECT score INTO v_old_score FROM enrollments
        WHERE enrollment_id = p_enrollment_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            pr_log_action(
                'SCORE_REJECTED',
                NULL,
                NULL,
                'Enrollment not found'
            );
            p_message := 'Rejected, enrollment not found';
            RETURN;
    END;
    pr_round_score(v_score);
    v_grade := fn_letter_grade(v_score);
    UPDATE enrollments
    SET score = v_score,
        grade = v_grade
    WHERE enrollment_id = p_enrollment_id;
    IF SQL%ROWCOUNT = 0 THEN
        p_message := 'Rejected, enrollment not found';
        RETURN;
    END IF;
    pr_log_action(
        'SCORE',
        NULL,
        NULL,
        'Old score=' ||
        NVL(TO_CHAR(v_old_score),'NULL')
        || ', New score=' ||
        TO_CHAR(v_score)
    );
    p_message := 'Score saved: ' || v_score || ' (' || v_grade || ')';
END;
/

--Procedure 2.5: pr_recalculate_gpa.
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa
(
    p_student_id IN students.student_id%TYPE,
    p_old_gpa    OUT NUMBER,
    p_new_gpa    OUT NUMBER
)
IS
    v_avg NUMBER;
BEGIN
    SELECT gpa INTO p_old_gpa FROM students
    WHERE student_id = p_student_id;
    v_avg := fn_student_average(p_student_id);
    IF v_avg IS NULL THEN
        p_new_gpa := p_old_gpa;
        RETURN;
    END IF;
    p_new_gpa := LEAST( ROUND(v_avg / 25,2), 4 );
    IF p_old_gpa <> p_new_gpa THEN
        UPDATE students
        SET gpa = p_new_gpa
        WHERE student_id = p_student_id;
        pr_log_action(
            'GPA_UPDATE',
            p_student_id,
            NULL,
            'Old GPA=' ||
            p_old_gpa ||
            ', New GPA=' ||
            p_new_gpa
        );
    END IF;
END;
/

--Calling procedure
DECLARE
    v_old NUMBER;
    v_new NUMBER;
BEGIN
    pr_recalculate_gpa( 1001, v_old, v_new );
    DBMS_OUTPUT.PUT_LINE( 'Old GPA: ' || v_old );
    DBMS_OUTPUT.PUT_LINE('New GPA: ' || v_new );
END;
/
