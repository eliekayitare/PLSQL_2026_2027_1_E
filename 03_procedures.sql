-- Q2.1Test of pr_log_action (task 2.1)
BEGIN
    pr_log_action('ENROLL', 1001, 101, 'Smoke test');   -- all four parameters
    pr_log_action('GPA_UPDATE', 1001);                  -- course and details default to NULL
END;
/

-- Show the two new rows (logged_by and logged_at are filled automatically, R8)
SELECT log_id, action, student_id, course_id, details, logged_by, logged_at
FROM   registrar_log
ORDER  BY log_id;

-- Remove the test rows (the procedure itself never commits, R9)
ROLLBACK;

-- Comment: This block tests pr_log_action. The first call passes all four parameters, and
-- the second call passes only the action and the student ID, so course_id and details
-- default to NULL. The SELECT shows the two new rows in REGISTRAR_LOG, with logged_by and
-- logged_at filled automatically (R8). I used ROLLBACK at the end to remove the test rows.

-- Task 2.2: pr_round_score
-- Rounds a score to the nearest 0.5 (R5) and returns it in the same IN OUT parameter
CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER                 -- receives the score, hands back the rounded value
)
IS
BEGIN
    p_score := ROUND(p_score * 2) / 2;    -- double, round to a whole number, halve: 87.3 -> 174.6 -> 175 -> 87.5
END pr_round_score;                       -- no COMMIT or ROLLBACK here (R9)
/

-- Test block: the variable holds 87.3 before the call and 87.5 after it
SET SERVEROUTPUT ON
DECLARE
    v_score NUMBER := 87.3;
BEGIN
    DBMS_OUTPUT.PUT_LINE('Before: ' || v_score);   -- expected 87.3
    pr_round_score(v_score);
    DBMS_OUTPUT.PUT_LINE('After : ' || v_score);   -- expected 87.5
END;
/

-- Comment: pr_round_score takes the score in an IN OUT parameter, rounds it to the nearest
-- 0.5 (R5) by doubling it, rounding to a whole number and halving it, and hands the result
-- back in the same parameter. In the test block, the variable holds 87.3 before the call
-- and 87.5 after it, which shows how IN OUT works.

SET SERVEROUTPUT ON

-- Task 2.3: pr_enroll_student
-- Enrolls a student if every rule passes, otherwise logs the rejection
CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN  students.student_id%TYPE,
    p_course_id  IN  courses.course_id%TYPE,
    p_message    OUT VARCHAR2                     -- result message returned to the caller
)
IS
    v_result VARCHAR2(50);
    v_code   courses.course_code%TYPE;
BEGIN
    v_result := fn_can_enroll(p_student_id, p_course_id);   -- R1-R4: 'OK' or the failing rule

    IF v_result = 'OK' THEN
        -- all rules passed: insert an Active enrollment, with no grade or score
        INSERT INTO enrollments (enrollment_id, student_id, course_id, enrollment_date, status)
        VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id, SYSDATE, 'Active');

        SELECT course_code INTO v_code FROM courses WHERE course_id = p_course_id;
        p_message := 'Enrolled: ' || fn_student_name(p_student_id) || ' in ' || v_code;
        pr_log_action('ENROLL', p_student_id, p_course_id, p_message);          -- R8
    ELSE
        -- a rule failed: insert nothing, log the rejection with the reason
        p_message := 'Rejected: ' || v_result;
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_result);  -- R8
    END IF;
END pr_enroll_student;                            -- no COMMIT or ROLLBACK here (R9)
/

-- Test block: one successful enrollment and three rejections
DECLARE
    v_msg VARCHAR2(200);
BEGIN
    pr_enroll_student(1010, 103, v_msg);  DBMS_OUTPUT.PUT_LINE('T1: ' || v_msg);   -- should enroll
    pr_enroll_student(1001, 101, v_msg);  DBMS_OUTPUT.PUT_LINE('T2: ' || v_msg);   -- ALREADY ENROLLED
    pr_enroll_student(9999, 101, v_msg);  DBMS_OUTPUT.PUT_LINE('T6: ' || v_msg);   -- STUDENT NOT FOUND
    pr_enroll_student(1030, 999, v_msg);  DBMS_OUTPUT.PUT_LINE('T7: ' || v_msg);   -- COURSE NOT FOUND
END;
/

-- The new enrollment of student 1010 in course 103
SELECT enrollment_id, student_id, course_id, status
FROM   enrollments
WHERE  student_id = 1010 AND course_id = 103;

-- The log rows written by the test
SELECT action, student_id, course_id, details
FROM   registrar_log
ORDER  BY log_id;

-- Undo the test data (the procedure itself never commits)
ROLLBACK;

-- Comment: pr_enroll_student calls fn_can_enroll to check rules R1-R4. If the answer is
-- 'OK', it inserts an Active enrollment using enrollment_seq, logs 'ENROLL' and returns
-- 'Enrolled: [student name] in [course code]'. Otherwise it inserts nothing, logs
-- 'ENROLL_REJECTED' with the reason, and returns 'Rejected: [reason]'. The test block
-- covers one successful enrollment (T1) and three rejections (T2, T6, T7), and the two
-- SELECTs show the new enrollment and the log rows. I used ROLLBACK at the end, so
-- the procedure itself never commits (R9).


SET SERVEROUTPUT ON

Q2.4-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose  : validates, rounds and stores a score and its letter grade
-- Params   : p_enrollment_id IN  enrollments.enrollment_id%TYPE
--            p_score         IN  NUMBER
--            p_message       OUT VARCHAR2
-- Rules    : R5 (range check, rounding via pr_round_score),
--            R6 (grade via fn_letter_grade), R8 (via pr_log_action), R9
-- Author   : [Your Name] | ID: [Your ID]
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN  enrollments.enrollment_id%TYPE,
    p_score         IN  NUMBER,
    p_message       OUT VARCHAR2                  -- result message returned to the caller
)
IS
    v_student enrollments.student_id%TYPE;
    v_course  enrollments.course_id%TYPE;
    v_old     enrollments.score%TYPE;
    v_score   NUMBER;
    v_grade   enrollments.grade%TYPE;
BEGIN
    -- context for the log; stays NULL if the enrollment does not exist
    BEGIN
        SELECT student_id, course_id, score
        INTO   v_student, v_course, v_old
        FROM   enrollments
        WHERE  enrollment_id = p_enrollment_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN NULL;             -- not found: handled after the UPDATE
    END;

    -- R5: score must be between 0 and 100
    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
        p_message := 'Rejected: score must be between 0 and 100';
        pr_log_action('SCORE_REJECTED', v_student, v_course,
                      'Enrollment ' || p_enrollment_id || ': invalid score ' || p_score);
        RETURN;                                   -- nothing is updated
    END IF;

    -- R5: round to nearest 0.5, R6: letter grade (both reuse existing objects)
    v_score := p_score;
    pr_round_score(v_score);
    v_grade := fn_letter_grade(v_score);

    UPDATE enrollments
    SET    score = v_score,
           grade = v_grade
    WHERE  enrollment_id = p_enrollment_id;

    IF SQL%ROWCOUNT = 0 THEN                      -- no row updated: the enrollment ID does not exist
        p_message := 'Rejected: enrollment not found';
        pr_log_action('SCORE_REJECTED', NULL, NULL,
                      'Enrollment ' || p_enrollment_id || ' not found');
    ELSE
        p_message := 'Score saved: ' || RTRIM(TO_CHAR(v_score, 'FM990.9'), '.')
                     || ' (' || v_grade || ')';
        pr_log_action('SCORE', v_student, v_course,   -- log old and new score (R8)
                      'Enrollment ' || p_enrollment_id || ': old='
                      || NVL(TO_CHAR(v_old), 'none') || ', new=' || v_score);
    END IF;
END pr_record_score;                              -- no COMMIT or ROLLBACK here (R9)
/

-- Test block: two valid scores, one score above 100, one missing enrollment
DECLARE
    v_msg VARCHAR2(200);
BEGIN
    pr_record_score(3,    87.3, v_msg);  DBMS_OUTPUT.PUT_LINE('Enr 3,    87.3: ' || v_msg);   -- 87.5 (B)
    pr_record_score(3,    91.2, v_msg);  DBMS_OUTPUT.PUT_LINE('Enr 3,    91.2: ' || v_msg);   -- 91 (A)
    pr_record_score(5,    105,  v_msg);  DBMS_OUTPUT.PUT_LINE('Enr 5,    105 : ' || v_msg);   -- rejected, out of range
    pr_record_score(9999, 80,   v_msg);  DBMS_OUTPUT.PUT_LINE('Enr 9999, 80  : ' || v_msg);   -- rejected, not found
END;
/

-- What changed: enrollment 3 has the new score, enrollment 5 is unchanged
SELECT enrollment_id, score, grade
FROM   enrollments
WHERE  enrollment_id IN (3, 5);

-- The four log rows written by the test
SELECT action, student_id, course_id, details
FROM   registrar_log
ORDER  BY log_id;

-- Undo the test data (the procedure never commits, R9)
ROLLBACK;

-- Comment: pr_record_score rejects scores outside 0 to 100 (R5). Otherwise it rounds the
-- score with pr_round_score, gets the letter grade from fn_letter_grade (R6), and updates
-- both score and grade. It uses SQL%ROWCOUNT to detect an enrollment ID that does not
-- exist, logs 'SCORE' (with old and new score) or 'SCORE_REJECTED' through pr_log_action,
-- and returns a message such as 'Score saved: 87.5 (B)'. The test block covers two valid
-- scores, one score of 105 and one missing enrollment (9999), and the ROLLBACK at the
-- end undoes the test data because the procedure itself never commits (R9).



SET SERVEROUTPUT ON

Q2.5-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose  : recalculates a student's GPA from their graded scores
-- Params   : p_student_id IN  students.student_id%TYPE
--            p_old_gpa    OUT students.gpa%TYPE
--            p_new_gpa    OUT students.gpa%TYPE
-- Rules    : R7 (average / 25, 2 decimals, max 4.00, only if something is graded),
--            R8 (via pr_log_action), R9
-- Author   : [Your Name] | ID: [Your ID]
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN  students.student_id%TYPE,
    p_old_gpa    OUT students.gpa%TYPE,           -- GPA before the recalculation
    p_new_gpa    OUT students.gpa%TYPE            -- GPA after the recalculation
)
IS
    v_avg NUMBER;
BEGIN
    SELECT gpa INTO p_old_gpa                     -- current stored GPA
    FROM   students
    WHERE  student_id = p_student_id;

    v_avg := fn_student_average(p_student_id);    -- average of graded scores (NULL if none)

    IF v_avg IS NULL THEN
        p_new_gpa := p_old_gpa;                   -- nothing graded: no change, nothing logged
    ELSE
        p_new_gpa := LEAST(ROUND(v_avg / 25, 2), 4.00);   -- R7: average / 25, 2 decimals, max 4.00

        IF p_old_gpa IS NULL OR p_old_gpa <> p_new_gpa THEN   -- only act if the GPA really changed
            UPDATE students
            SET    gpa = p_new_gpa
            WHERE  student_id = p_student_id;

            pr_log_action('GPA_UPDATE', p_student_id, NULL,   -- R8: log old and new values
                          'Old GPA=' || p_old_gpa || ', new GPA=' || p_new_gpa);
        END IF;
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN                       -- the student does not exist
        p_old_gpa := NULL;
        p_new_gpa := NULL;
END pr_recalculate_gpa;                           -- no COMMIT or ROLLBACK here (R9)
/

-- Test block: recalculate before and after a new score, then try a missing student
DECLARE
    v_old students.gpa%TYPE;
    v_new students.gpa%TYPE;
    v_msg VARCHAR2(200);
BEGIN
    pr_recalculate_gpa(1001, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE('1001 (current data): ' || v_old || ' -> ' || v_new);

    pr_record_score(3, 91.2, v_msg);              -- grade enrollment 3, then recalculate again
    DBMS_OUTPUT.PUT_LINE(v_msg);
    pr_recalculate_gpa(1001, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE('1001 (after score)  : ' || v_old || ' -> ' || v_new);

    pr_recalculate_gpa(9999, v_old, v_new);       -- student does not exist: both OUT values are NULL
    DBMS_OUTPUT.PUT_LINE('9999 (not found)    : old=' || NVL(TO_CHAR(v_old), 'NULL')
                         || ', new=' || NVL(TO_CHAR(v_new), 'NULL'));
END;
/

-- Stored GPA of student 1001 after the test
SELECT student_id, gpa FROM students WHERE student_id = 1001;

-- The GPA_UPDATE rows written by the test
SELECT action, student_id, details
FROM   registrar_log
WHERE  action = 'GPA_UPDATE'
ORDER  BY log_id;

-- Undo the test data (the procedure itself never commits)
ROLLBACK;

-- Comment: pr_recalculate_gpa applies rule R7. It reads the student's current GPA, gets
-- the average of the graded scores from fn_student_average, and calculates the new GPA as
-- average / 25, rounded to 2 decimals and never above 4.00. If the student has no graded
-- course, both OUT parameters return the current GPA and nothing changes. If the GPA
-- changes, it updates STUDENTS and logs 'GPA_UPDATE' with the old and new values through
-- pr_log_action. The test block recalculates student 1001 before and after a new score,
-- and tries a student that does not exist (9999). The ROLLBACK at the end undoes the test
-- data because the procedure itself never commits (R9).