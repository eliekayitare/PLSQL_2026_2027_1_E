-- ===========================================
-- FILE    : procedures.sql
-- Purpose : Phase 2 - core procedures (log, round, enroll,
--           score, GPA)

SET SERVEROUTPUT ON



CREATE OR REPLACE PROCEDURE pr_log_action(
    p_action     IN registrar_log.action%TYPE,
    p_student_id IN registrar_log.student_id%TYPE,
    p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
    p_details    IN registrar_log.details%TYPE   DEFAULT NULL)
IS
BEGIN
    INSERT INTO registrar_log (log_id, action, student_id, course_id, details)
    VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id,
            p_course_id, p_details);
END pr_log_action;
/


CREATE OR REPLACE PROCEDURE pr_round_score(p_score IN OUT NUMBER)
IS
BEGIN
    -- 87.3 * 2 = 174.6 -> ROUND = 175 -> / 2 = 87.5
    p_score := ROUND(p_score * 2) / 2;
END pr_round_score;
/

-- Short test for pr_round_score (IN OUT: same variable goes in and out)
DECLARE
    v_score NUMBER := 87.3;
BEGIN
    DBMS_OUTPUT.PUT_LINE('Before pr_round_score: ' || v_score);
    pr_round_score(v_score);
    DBMS_OUTPUT.PUT_LINE('After  pr_round_score: ' || v_score);
END;
/


CREATE OR REPLACE PROCEDURE pr_enroll_student(
    p_student_id IN  students.student_id%TYPE,
    p_course_id  IN  courses.course_id%TYPE,
    p_message    OUT VARCHAR2)
IS
    v_result VARCHAR2(30);
    v_code   courses.course_code%TYPE;
BEGIN
    v_result := fn_can_enroll(p_student_id, p_course_id);

    IF v_result = 'OK' THEN
        SELECT course_code INTO v_code
        FROM   courses
        WHERE  course_id = p_course_id;

        INSERT INTO enrollments (enrollment_id, student_id, course_id,
                                 enrollment_date, grade, score, status)
        VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id,
                TRUNC(SYSDATE), NULL, NULL, 'Active');

        pr_log_action('ENROLL', p_student_id, p_course_id,
                      'Enrolled in ' || v_code);
        p_message := 'Enrolled: ' || fn_student_name(p_student_id)
                  || ' in ' || v_code;
    ELSE
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_result);
        p_message := 'Rejected: ' || v_result;
    END IF;
END pr_enroll_student;
/


CREATE OR REPLACE PROCEDURE pr_record_score(
    p_enrollment_id IN  enrollments.enrollment_id%TYPE,
    p_score         IN  NUMBER,
    p_message       OUT VARCHAR2)
IS
    v_student_id enrollments.student_id%TYPE;
    v_course_id  enrollments.course_id%TYPE;
    v_old_score  enrollments.score%TYPE;
    v_score      NUMBER;
    v_grade      enrollments.grade%TYPE;
BEGIN
    -- who it belongs to and the old score (stays NULL if missing)
    BEGIN
        SELECT student_id, course_id, score
        INTO   v_student_id, v_course_id, v_old_score
        FROM   enrollments
        WHERE  enrollment_id = p_enrollment_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            NULL;   -- detected below with SQL%ROWCOUNT
    END;

    -- R5: 0 to 100 only
    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
        pr_log_action('SCORE_REJECTED', v_student_id, v_course_id,
            'Enrollment ' || p_enrollment_id || ': score ' || p_score
            || ' outside 0 to 100');
        p_message := 'Rejected: score ' || p_score
                  || ' is outside 0 to 100 (score unchanged)';
        RETURN;
    END IF;

    -- R5 rounding (IN OUT) and R6 grade
    v_score := p_score;
    pr_round_score(v_score);
    v_grade := fn_letter_grade(v_score);

    UPDATE enrollments
    SET    score = v_score,
           grade = v_grade
    WHERE  enrollment_id = p_enrollment_id;

    IF SQL%ROWCOUNT = 0 THEN
        pr_log_action('SCORE_REJECTED', NULL, NULL,
            'Enrollment ' || p_enrollment_id || ' not found');
        p_message := 'Rejected: enrollment ' || p_enrollment_id
                  || ' not found';
    ELSE
        pr_log_action('SCORE', v_student_id, v_course_id,
            'Enrollment ' || p_enrollment_id || ': old '
            || NVL(TO_CHAR(v_old_score), 'none') || ', new ' || v_score);
        p_message := 'Score saved: ' || v_score || ' (' || v_grade || ')';
    END IF;
END pr_record_score;
/


CREATE OR REPLACE PROCEDURE pr_recalculate_gpa(
    p_student_id IN  students.student_id%TYPE,
    p_old_gpa    OUT students.gpa%TYPE,
    p_new_gpa    OUT students.gpa%TYPE)
IS
    v_old students.gpa%TYPE;
    v_new students.gpa%TYPE;
    v_avg NUMBER;
BEGIN
    BEGIN
        SELECT gpa INTO v_old
        FROM   students
        WHERE  student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            p_old_gpa := NULL;
            p_new_gpa := NULL;
            RETURN;
    END;

    v_avg := fn_student_average(p_student_id);

    -- R7: nothing graded -> nothing changes
    IF v_avg IS NULL THEN
        p_old_gpa := v_old;
        p_new_gpa := v_old;
        RETURN;
    END IF;

    -- R7: average / 25, 2 decimals, never above 4.00
    v_new := LEAST(ROUND(v_avg / 25, 2), 4.00);

    p_old_gpa := v_old;
    p_new_gpa := v_new;

    IF v_old IS NULL OR v_new <> v_old THEN
        UPDATE students SET gpa = v_new WHERE student_id = p_student_id;
        pr_log_action('GPA_UPDATE', p_student_id, NULL,
            'GPA ' || NVL(TO_CHAR(v_old), 'none') || ' -> ' || v_new);
    END IF;
END pr_recalculate_gpa;
/

COLUMN object_name FORMAT A20
COLUMN object_type FORMAT A12
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type = 'PROCEDURE'
AND    object_name LIKE 'PR\_%' ESCAPE '\'
ORDER  BY object_name;

-- -------------------------------------------
-- Phase 2 quick test (rolled back)
-- -------------------------------------------
DECLARE
    v_msg VARCHAR2(400);
    v_id  enrollments.enrollment_id%TYPE;
    v_old students.gpa%TYPE;
    v_new students.gpa%TYPE;
BEGIN
    pr_enroll_student(1010, 103, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);
    pr_enroll_student(1001, 101, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);

    SELECT enrollment_id INTO v_id
    FROM   enrollments WHERE student_id = 1010 AND course_id = 103;

    pr_record_score(v_id, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);
    pr_record_score(5, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);
    pr_record_score(9999, 80, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);

    pr_recalculate_gpa(1010, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE('GPA 1010: ' || TO_CHAR(v_old, 'FM0.00')
        || ' -> ' || TO_CHAR(v_new, 'FM0.00'));
END;
/

ROLLBACK;
