-- ############################################################
-- INSY 8311 - Assignment 4: The AUCA Registrar Module
-- Phase 3: Batch Processing and Reports with Cursors
--                                     (04_batch_and_reports.sql)
-- Author : Obay Eljinaid Benoof Abbas | ID: 28801
-- Run AFTER 01, 02 and 03
-- ############################################################

SET SERVEROUTPUT ON SIZE UNLIMITED;

-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : recalculates the GPA of every Active student who
--           has enough graded courses, and counts the results
-- Params  : p_min_graded IN  NUMBER DEFAULT 1
--             (minimum number of graded courses a student needs)
--           p_changed    OUT NUMBER  (GPAs that were changed)
--           p_unchanged  OUT NUMBER  (GPAs that stayed the same)
-- Rules   : R7 and R8 (both through pr_recalculate_gpa), R9
-- Author  : Obay Eljinaid Benoof Abbas | ID: 28801
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN  NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
) IS
    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;
BEGIN
    p_changed   := 0;
    p_unchanged := 0;

    -- cursor FOR loop: one row per Active student with the number
    -- of graded courses that student has
    FOR r_student IN (SELECT s.student_id,
                             (SELECT COUNT(*)
                                FROM enrollments e
                               WHERE e.student_id = s.student_id
                                 AND e.score IS NOT NULL) AS graded_courses
                        FROM students s
                       WHERE s.status = 'Active'
                       ORDER BY s.student_id)
    LOOP
        IF r_student.graded_courses >= NVL(p_min_graded, 1) THEN
            -- the single-student procedure does the calculation and the logging
            pr_recalculate_gpa(r_student.student_id, v_old_gpa, v_new_gpa);

            IF v_new_gpa = v_old_gpa
               OR (v_new_gpa IS NULL AND v_old_gpa IS NULL) THEN
                p_unchanged := p_unchanged + 1;
            ELSE
                p_changed := p_changed + 1;
            END IF;
        END IF;
    END LOOP;
END pr_recalculate_all_gpas;
/
SHOW ERRORS;


-- ===========================================
-- PROCEDURE: pr_course_report
-- Purpose : prints a report of the courses of one department
--           (or of all departments): instructor, seats left,
--           number graded, average score, grade distribution,
--           and one total line at the end
-- Params  : p_department IN courses.department%TYPE DEFAULT NULL
--             (NULL = all departments)
-- Rules   : R3 figures via fn_seats_left, R6 via fn_letter_grade,
--           R9 (read only, no COMMIT)
-- Author  : Obay Eljinaid Benoof Abbas | ID: 28801
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN courses.department%TYPE DEFAULT NULL
) IS
    -- outer cursor: the courses of the department (explicit OPEN/FETCH/CLOSE)
    CURSOR c_courses IS
        SELECT course_id, course_code, course_name, instructor, department
          FROM courses
         WHERE p_department IS NULL
            OR department = p_department
         ORDER BY department, course_code;

    -- inner cursor with a parameter: the enrollments of one course
    CURSOR c_enrollments (p_course_id courses.course_id%TYPE) IS
        SELECT enrollment_id, score
          FROM enrollments
         WHERE course_id = p_course_id;

    v_course c_courses%ROWTYPE;

    -- counters for one course
    v_enrolled NUMBER;
    v_graded   NUMBER;
    v_sum      NUMBER;
    v_a        NUMBER;
    v_b        NUMBER;
    v_c        NUMBER;
    v_d        NUMBER;
    v_f        NUMBER;

    -- counters for the whole department
    v_tot_courses  NUMBER := 0;
    v_tot_enrolled NUMBER := 0;
    v_tot_graded   NUMBER := 0;
    v_tot_sum      NUMBER := 0;
    v_tot_a        NUMBER := 0;
    v_tot_b        NUMBER := 0;
    v_tot_c        NUMBER := 0;
    v_tot_d        NUMBER := 0;
    v_tot_f        NUMBER := 0;

    v_title VARCHAR2(60) := NVL(p_department, 'All departments');
BEGIN
    DBMS_OUTPUT.PUT_LINE('==================================================');
    DBMS_OUTPUT.PUT_LINE('COURSE REPORT: ' || v_title);
    DBMS_OUTPUT.PUT_LINE('==================================================');

    OPEN c_courses;
    LOOP
        FETCH c_courses INTO v_course;
        EXIT WHEN c_courses%NOTFOUND;

        v_enrolled := 0;
        v_graded   := 0;
        v_sum      := 0;
        v_a := 0;  v_b := 0;  v_c := 0;  v_d := 0;  v_f := 0;

        FOR r_enr IN c_enrollments(v_course.course_id) LOOP
            v_enrolled := v_enrolled + 1;

            IF r_enr.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_sum    := v_sum + r_enr.score;

                CASE fn_letter_grade(r_enr.score)
                    WHEN 'A' THEN v_a := v_a + 1;
                    WHEN 'B' THEN v_b := v_b + 1;
                    WHEN 'C' THEN v_c := v_c + 1;
                    WHEN 'D' THEN v_d := v_d + 1;
                    ELSE          v_f := v_f + 1;
                END CASE;
            END IF;
        END LOOP;

        DBMS_OUTPUT.PUT_LINE(v_course.course_code || ' - ' || v_course.course_name
                             || '  [' || v_course.department || ']');
        DBMS_OUTPUT.PUT_LINE('   Instructor : ' || NVL(v_course.instructor, 'not assigned'));
        DBMS_OUTPUT.PUT_LINE('   Seats left : ' || fn_seats_left(v_course.course_id));
        DBMS_OUTPUT.PUT_LINE('   Graded     : ' || v_graded || ' of ' || v_enrolled
                             || ' enrollments');
        IF v_graded > 0 THEN
            DBMS_OUTPUT.PUT_LINE('   Average    : '
                                 || TO_CHAR(ROUND(v_sum / v_graded, 2), 'FM990.00'));
        ELSE
            DBMS_OUTPUT.PUT_LINE('   Average    : n/a');
        END IF;
        DBMS_OUTPUT.PUT_LINE('   Grades     : A=' || v_a || '  B=' || v_b || '  C=' || v_c
                             || '  D=' || v_d || '  F=' || v_f);
        DBMS_OUTPUT.PUT_LINE('--------------------------------------------------');

        v_tot_courses  := v_tot_courses  + 1;
        v_tot_enrolled := v_tot_enrolled + v_enrolled;
        v_tot_graded   := v_tot_graded   + v_graded;
        v_tot_sum      := v_tot_sum      + v_sum;
        v_tot_a := v_tot_a + v_a;
        v_tot_b := v_tot_b + v_b;
        v_tot_c := v_tot_c + v_c;
        v_tot_d := v_tot_d + v_d;
        v_tot_f := v_tot_f + v_f;
    END LOOP;
    CLOSE c_courses;

    IF v_tot_courses = 0 THEN
        DBMS_OUTPUT.PUT_LINE('No courses found for department: ' || v_title);
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'TOTAL ' || v_title || ': ' || v_tot_courses || ' courses, '
            || v_tot_enrolled || ' enrollments, ' || v_tot_graded || ' graded, average '
            || CASE
                   WHEN v_tot_graded > 0
                   THEN TO_CHAR(ROUND(v_tot_sum / v_tot_graded, 2), 'FM990.00')
                   ELSE 'n/a'
               END
            || ', A=' || v_tot_a || ' B=' || v_tot_b || ' C=' || v_tot_c
            || ' D=' || v_tot_d || ' F=' || v_tot_f);
    END IF;
    DBMS_OUTPUT.PUT_LINE('==================================================');
END pr_course_report;
/
SHOW ERRORS;


-- ############################################################
-- TESTS
-- ############################################################

SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_type = 'PROCEDURE'
   AND object_name IN ('PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT')
 ORDER BY object_name;

-- ---------- Test 3.1a: default p_min_graded (= 1) ----------
-- p_min_graded is left out, so the OUT parameters are passed by name
DECLARE
    v_changed   NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(p_changed   => v_changed,
                            p_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Default (min graded = 1): changed = ' || v_changed
                         || ', unchanged = ' || v_unchanged);
END;
/

-- what the batch wrote to the log
SELECT student_id, details
  FROM registrar_log
 WHERE action = 'GPA_UPDATE'
 ORDER BY student_id;

-- undo, so that the second call starts from the same data
ROLLBACK;

-- ---------- Test 3.1b: named notation, p_min_graded => 3 ----------
DECLARE
    v_changed   NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(p_min_graded => 3,
                            p_changed    => v_changed,
                            p_unchanged  => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Named (min graded = 3)  : changed = ' || v_changed
                         || ', unchanged = ' || v_unchanged);
END;
/

SELECT student_id, details
  FROM registrar_log
 WHERE action = 'GPA_UPDATE'
 ORDER BY student_id;

ROLLBACK;

-- ---------- Test 3.2a: positional notation ----------
BEGIN
    pr_course_report('Computer Science');
END;
/

-- ---------- Test 3.2b: named notation ----------
BEGIN
    pr_course_report(p_department => 'English');
END;
/

-- ---------- Test 3.2c: no argument (all departments) ----------
BEGIN
    pr_course_report;
END;
/

-- ---------- Data is back to the baseline ----------
SELECT (SELECT COUNT(*) FROM enrollments)   AS enrollments_rows,
       (SELECT COUNT(*) FROM registrar_log) AS log_rows
  FROM dual;