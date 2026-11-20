-- ############################################################
-- INSY 8311 - Assignment 4: The AUCA Registrar Module
-- Phase 2: Core Procedures            (03_procedures.sql)
-- Author : Obay Eljinaid Benoof Abbas | ID: 28801
-- Run AFTER 01_setup_and_baseline.sql and 02_functions.sql
-- ############################################################

SET SERVEROUTPUT ON;

-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose : writes one row into REGISTRAR_LOG. Every other
--           procedure of the module logs through this one.
-- Params  : p_action     IN  registrar_log.action%TYPE
--           p_student_id IN  registrar_log.student_id%TYPE
--           p_course_id  IN  registrar_log.course_id%TYPE  DEFAULT NULL
--           p_details    IN  registrar_log.details%TYPE    DEFAULT NULL
-- Rules   : R8 (who = USER, when = SYSDATE), R9 (no COMMIT)
-- Author  : Obay Eljinaid Benoof Abbas | ID: 28801
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action     IN registrar_log.action%TYPE,
    p_student_id IN registrar_log.student_id%TYPE,
    p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
    p_details    IN registrar_log.details%TYPE   DEFAULT NULL
) IS
BEGIN
    INSERT INTO registrar_log
        (log_id, action, student_id, course_id, details, logged_by, logged_at)
    VALUES
        (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
         p_details, USER, SYSDATE);
END pr_log_action;
/
SHOW ERRORS;


-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose : rounds a score to the nearest 0.5 and hands it
--           back in the same parameter (87.3 -> 87.5)
-- Params  : p_score IN OUT NUMBER
-- Rules   : R5 (rounding part)
-- Author  : Obay Eljinaid Benoof Abbas | ID: 28801
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
) IS
BEGIN
    -- double it, round to a whole number, halve it again
    p_score := ROUND(p_score * 2) / 2;
END pr_round_score;
/
SHOW ERRORS;


-- ===========================================
-- PROCEDURE: pr_enroll_student
-- Purpose : enrolls a student in a course if all the rules
--           allow it, otherwise rejects the request.
--           Both outcomes are logged.
-- Params  : p_student_id IN  students.student_id%TYPE
--           p_course_id  IN  courses.course_id%TYPE
--           p_message    OUT VARCHAR2
--             'Enrolled: [student name] in [course code]'
--             'Rejected: [reason]'
-- Rules   : R1, R2, R3, R4 (through fn_can_enroll), R8, R9
-- Author  : Obay Eljinaid Benoof Abbas | ID: 28801
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN  students.student_id%TYPE,
    p_course_id  IN  courses.course_id%TYPE,
    p_message    OUT VARCHAR2
) IS
    v_result      VARCHAR2(50);
    v_course_code courses.course_code%TYPE;
BEGIN
    -- all the checks live in the function, not here
    v_result := fn_can_enroll(p_student_id, p_course_id);

    IF v_result = 'OK' THEN
        SELECT course_code
          INTO v_course_code
          FROM courses
         WHERE course_id = p_course_id;

        INSERT INTO enrollments
            (enrollment_id, student_id, course_id, enrollment_date,
             grade, score, status)
        VALUES
            (enrollment_seq.NEXTVAL, p_student_id, p_course_id, SYSDATE,
             NULL, NULL, 'Active');

        pr_log_action('ENROLL', p_student_id, p_course_id,
                      'Enrolled in ' || v_course_code);

        p_message := 'Enrolled: ' || fn_student_name(p_student_id)
                     || ' in ' || v_course_code;
    ELSE
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_result);
        p_message := 'Rejected: ' || v_result;
    END IF;
END pr_enroll_student;
/
SHOW ERRORS;


-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose : saves a score and its letter grade for one
--           enrollment. Rejects scores outside 0-100 and
--           enrollment IDs that do not exist.
-- Params  : p_enrollment_id IN  enrollments.enrollment_id%TYPE
--           p_score         IN  enrollments.score%TYPE
--           p_message       OUT VARCHAR2
--             'Score saved: 87.5 (B)'  or  'Rejected: ...'
-- Rules   : R5 (range + rounding via pr_round_score),
--           R6 (via fn_letter_grade), R8, R9
-- Author  : Obay Eljinaid Benoof Abbas | ID: 28801
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN  enrollments.enrollment_id%TYPE,
    p_score         IN  enrollments.score%TYPE,
    p_message       OUT VARCHAR2
) IS
    v_student_id enrollments.student_id%TYPE;
    v_course_id  enrollments.course_id%TYPE;
    v_old_score  enrollments.score%TYPE;
    v_new_score  enrollments.score%TYPE;
    v_grade      enrollments.grade%TYPE;
BEGIN
    -- Read the current row only to know WHO and the OLD score for the log.
    -- If the row is missing we stay quiet here: SQL%ROWCOUNT below is
    -- what decides that the enrollment does not exist.
    BEGIN
        SELECT student_id, course_id, score
          INTO v_student_id, v_course_id, v_old_score
          FROM enrollments
         WHERE enrollment_id = p_enrollment_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            NULL;
    END;

    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
        -- R5: outside 0..100, nothing is changed
        pr_log_action('SCORE_REJECTED', v_student_id, v_course_id,
                      'Enrollment ' || p_enrollment_id || ': score '
                      || NVL(TO_CHAR(p_score), 'NULL')
                      || ' is outside 0-100');
        p_message := 'Rejected: score must be between 0 and 100, score unchanged';
    ELSE
        v_new_score := p_score;
        pr_round_score(v_new_score);              -- IN OUT: comes back rounded
        v_grade := fn_letter_grade(v_new_score);

        UPDATE enrollments
           SET score = v_new_score,
               grade = v_grade
         WHERE enrollment_id = p_enrollment_id;

        IF SQL%ROWCOUNT = 0 THEN
            pr_log_action('SCORE_REJECTED', NULL, NULL,
                          'Enrollment ' || p_enrollment_id
                          || ' not found, score ' || v_new_score || ' not saved');
            p_message := 'Rejected: enrollment ' || p_enrollment_id || ' not found';
        ELSE
            pr_log_action('SCORE', v_student_id, v_course_id,
                          'Enrollment ' || p_enrollment_id
                          || ': old score = ' || NVL(TO_CHAR(v_old_score), 'none')
                          || ', new score = ' || v_new_score
                          || ' (' || v_grade || ')');
            p_message := 'Score saved: ' || v_new_score || ' (' || v_grade || ')';
        END IF;
    END IF;
END pr_record_score;
/
SHOW ERRORS;


-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose : recalculates one student's GPA from the graded
--           scores and stores it when it is different.
-- Params  : p_student_id IN  students.student_id%TYPE
--           p_old_gpa    OUT students.gpa%TYPE  (GPA before the call)
--           p_new_gpa    OUT students.gpa%TYPE  (GPA after the call)
--           No graded course -> both return the current GPA.
--           Unknown student  -> both return NULL.
-- Rules   : R7 (via fn_student_average), R8, R9
-- Author  : Obay Eljinaid Benoof Abbas | ID: 28801
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN  students.student_id%TYPE,
    p_old_gpa    OUT students.gpa%TYPE,
    p_new_gpa    OUT students.gpa%TYPE
) IS
    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;
    v_average NUMBER;
BEGIN
    SELECT gpa
      INTO v_old_gpa
      FROM students
     WHERE student_id = p_student_id;

    v_average := fn_student_average(p_student_id);

    IF v_average IS NULL THEN
        -- nothing graded yet: GPA stays as it is
        v_new_gpa := v_old_gpa;
    ELSE
        -- R7: average / 25, 2 decimals, never above 4.00
        v_new_gpa := LEAST(ROUND(v_average / 25, 2), 4);

        IF v_old_gpa IS NULL OR v_new_gpa <> v_old_gpa THEN
            UPDATE students
               SET gpa = v_new_gpa
             WHERE student_id = p_student_id;

            pr_log_action(
                p_action     => 'GPA_UPDATE',
                p_student_id => p_student_id,
                p_details    => 'GPA changed from '
                                || NVL(TO_CHAR(v_old_gpa, 'FM0.00'), 'NULL')
                                || ' to ' || TO_CHAR(v_new_gpa, 'FM0.00'));
        END IF;
    END IF;

    p_old_gpa := v_old_gpa;
    p_new_gpa := v_new_gpa;
EXCEPTION
    WHEN NO_DATA_FOUND THEN       -- the student ID does not exist
        p_old_gpa := NULL;
        p_new_gpa := NULL;
END pr_recalculate_gpa;
/
SHOW ERRORS;


-- ############################################################
-- TESTS  (everything below is undone by the ROLLBACK at the end,
--         so the data stays exactly as Phase 4 expects it)
-- ############################################################

-- All five procedures must be VALID
SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_type = 'PROCEDURE'
   AND object_name IN ('PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
                       'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA')
 ORDER BY object_name;

-- ---------- Test 2.1: pr_log_action ----------
BEGIN
    -- positional notation, both defaults used
    pr_log_action('ENROLL', 1001);
    -- named notation, all four parameters
    pr_log_action(p_action     => 'SCORE',
                  p_student_id => 1002,
                  p_course_id  => 101,
                  p_details    => 'Test row for pr_log_action');
END;
/

SELECT log_id, action, student_id, course_id, details, logged_by,
       TO_CHAR(logged_at, 'DD-MON-YYYY HH24:MI:SS') AS logged_at
  FROM registrar_log
 ORDER BY log_id;

-- ---------- Test 2.2: pr_round_score ----------
DECLARE
    v_score NUMBER := 87.3;
BEGIN
    DBMS_OUTPUT.PUT_LINE('Before the call: ' || v_score);
    pr_round_score(v_score);
    DBMS_OUTPUT.PUT_LINE('After the call : ' || v_score);

    v_score := 91.2;
    pr_round_score(v_score);
    DBMS_OUTPUT.PUT_LINE('91.2 becomes   : ' || v_score);
END;
/

-- ---------- Test 2.3: pr_enroll_student ----------
DECLARE
    v_message VARCHAR2(200);
BEGIN
    pr_enroll_student(1010, 103, v_message);       -- should be accepted
    DBMS_OUTPUT.PUT_LINE('1010 in 103: ' || v_message);

    pr_enroll_student(1001, 101, v_message);       -- already enrolled
    DBMS_OUTPUT.PUT_LINE('1001 in 101: ' || v_message);

    pr_enroll_student(9999, 101, v_message);       -- no such student
    DBMS_OUTPUT.PUT_LINE('9999 in 101: ' || v_message);

    pr_enroll_student(p_student_id => 1030,        -- no such course
                      p_course_id  => 999,
                      p_message    => v_message);
    DBMS_OUTPUT.PUT_LINE('1030 in 999: ' || v_message);
END;
/

-- the new enrollment row
SELECT enrollment_id, student_id, course_id, enrollment_date, grade, score, status
  FROM enrollments
 WHERE student_id = 1010
   AND course_id  = 103;

-- ---------- Test 2.4: pr_record_score ----------
DECLARE
    v_message VARCHAR2(200);
BEGIN
    pr_record_score(3, 91.2, v_message);           -- valid, rounds to 91
    DBMS_OUTPUT.PUT_LINE('Enrollment 3, 91.2    : ' || v_message);

    pr_record_score(5, 105, v_message);            -- outside 0-100
    DBMS_OUTPUT.PUT_LINE('Enrollment 5, 105     : ' || v_message);

    pr_record_score(9999, 80, v_message);          -- enrollment does not exist
    DBMS_OUTPUT.PUT_LINE('Enrollment 9999, 80   : ' || v_message);
END;
/

SELECT enrollment_id, student_id, course_id, score, grade
  FROM enrollments
 WHERE enrollment_id IN (3, 5);

-- ---------- Test 2.5: pr_recalculate_gpa ----------
DECLARE
    v_old students.gpa%TYPE;
    v_new students.gpa%TYPE;
BEGIN
    pr_recalculate_gpa(1001, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE('Student 1001: ' || TO_CHAR(v_old, 'FM0.00')
                         || ' -> ' || TO_CHAR(v_new, 'FM0.00'));

    -- second call: GPA is already correct, so nothing changes and nothing is logged
    pr_recalculate_gpa(1001, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE('Student 1001 again: ' || TO_CHAR(v_old, 'FM0.00')
                         || ' -> ' || TO_CHAR(v_new, 'FM0.00'));
END;
/

-- ---------- Everything the tests wrote to the log ----------
SELECT log_id, action, student_id, course_id, details, logged_by
  FROM registrar_log
 ORDER BY log_id;

SELECT action, COUNT(*) AS log_rows
  FROM registrar_log
 GROUP BY action
 ORDER BY action;

-- ---------- Undo the test data ----------
ROLLBACK;

SELECT (SELECT COUNT(*) FROM enrollments)   AS enrollments_rows,
       (SELECT COUNT(*) FROM registrar_log) AS log_rows
  FROM dual;