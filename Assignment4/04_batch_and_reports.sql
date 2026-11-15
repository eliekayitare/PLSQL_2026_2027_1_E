-- ==============================================================================
-- 04_batch_and_reports.sql
-- Phase 3: Batch Processing and Reports with Cursors
-- Author : SEBATWARE Bonny  ID: 28321
-- ==============================================================================
SET SERVEROUTPUT ON;

-- ==============================================================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose: recalculates the GPA of every Active student who has at least
--          p_min_graded graded courses, and counts changed / unchanged GPAs
-- Params : p_min_graded IN  NUMBER DEFAULT 1
--          p_changed    OUT NUMBER
--          p_unchanged  OUT NUMBER
-- Rules  : R7 and R8 (through pr_recalculate_gpa), R9
-- Cursor : cursor FOR loop over Active students
-- ==============================================================================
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

    FOR rec_student IN (
        SELECT s.student_id
          FROM students s
         WHERE s.status = 'Active'
           AND (SELECT COUNT(*)
                  FROM enrollments e
                 WHERE e.student_id = s.student_id
                   AND e.score IS NOT NULL) >= p_min_graded
         ORDER BY s.student_id
    ) LOOP
        pr_recalculate_gpa(rec_student.student_id, v_old_gpa, v_new_gpa);

        IF v_old_gpa IS NULL OR v_old_gpa <> v_new_gpa THEN
            p_changed := p_changed + 1;
        ELSE
            p_unchanged := p_unchanged + 1;
        END IF;
    END LOOP;
END pr_recalculate_all_gpas;
/

-- ==============================================================================
-- PROCEDURE: pr_course_report
-- Purpose: prints a capacity and grade report per course, then department totals
-- Params : p_department IN VARCHAR2 DEFAULT NULL (NULL = all departments)
-- Rules  : read only (no data change); uses fn_seats_left (R3) and
--          fn_letter_grade (R6)
-- Cursors: explicit outer cursor c_courses (OPEN / FETCH / CLOSE)
--          inner cursor with parameter c_enrollments(p_course_id)
-- ==============================================================================
CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
) IS
    CURSOR c_courses IS
        SELECT course_id, course_code, course_name, instructor
          FROM courses
         WHERE p_department IS NULL
            OR department = p_department
         ORDER BY course_code;

    CURSOR c_enrollments (p_course_id courses.course_id%TYPE) IS
        SELECT score
          FROM enrollments
         WHERE course_id = p_course_id;

    v_course_id   courses.course_id%TYPE;
    v_course_code courses.course_code%TYPE;
    v_course_name courses.course_name%TYPE;
    v_instructor  courses.instructor%TYPE;

    v_seats_left  NUMBER;
    v_num_graded  NUMBER;
    v_sum_score   NUMBER;
    v_a NUMBER; v_b NUMBER; v_c NUMBER; v_d NUMBER; v_f NUMBER;

    v_tot_courses NUMBER := 0;
    v_tot_seats   NUMBER := 0;
    v_tot_graded  NUMBER := 0;
    v_tot_sum     NUMBER := 0;
    v_tot_a NUMBER := 0; v_tot_b NUMBER := 0; v_tot_c NUMBER := 0;
    v_tot_d NUMBER := 0; v_tot_f NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('====================================================');
    DBMS_OUTPUT.PUT_LINE('COURSE REPORT: ' || NVL(p_department, 'ALL DEPARTMENTS'));
    DBMS_OUTPUT.PUT_LINE('====================================================');

    OPEN c_courses;
    LOOP
        FETCH c_courses INTO v_course_id, v_course_code, v_course_name, v_instructor;
        EXIT WHEN c_courses%NOTFOUND;

        v_tot_courses := v_tot_courses + 1;
        v_seats_left  := fn_seats_left(v_course_id);
        v_tot_seats   := v_tot_seats + NVL(v_seats_left, 0);

        v_num_graded := 0; v_sum_score := 0;
        v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;

        FOR rec_enroll IN c_enrollments(v_course_id) LOOP
            IF rec_enroll.score IS NOT NULL THEN
                v_num_graded := v_num_graded + 1;
                v_sum_score  := v_sum_score + rec_enroll.score;

                CASE fn_letter_grade(rec_enroll.score)
                    WHEN 'A' THEN v_a := v_a + 1;
                    WHEN 'B' THEN v_b := v_b + 1;
                    WHEN 'C' THEN v_c := v_c + 1;
                    WHEN 'D' THEN v_d := v_d + 1;
                    ELSE          v_f := v_f + 1;
                END CASE;
            END IF;
        END LOOP;

        v_tot_graded := v_tot_graded + v_num_graded;
        v_tot_sum    := v_tot_sum + v_sum_score;
        v_tot_a := v_tot_a + v_a; v_tot_b := v_tot_b + v_b; v_tot_c := v_tot_c + v_c;
        v_tot_d := v_tot_d + v_d; v_tot_f := v_tot_f + v_f;

        DBMS_OUTPUT.PUT_LINE(v_course_code || ' - ' || v_course_name ||
                             ' (Instructor: ' || v_instructor || ')');
        DBMS_OUTPUT.PUT_LINE('  Capacity   : Seats Left: ' || NVL(TO_CHAR(v_seats_left), 'N/A'));
        DBMS_OUTPUT.PUT_LINE('  Performance: Graded: ' || v_num_graded || ' | Avg Score: ' ||
                             CASE WHEN v_num_graded > 0
                                  THEN TO_CHAR(ROUND(v_sum_score / v_num_graded, 2))
                                  ELSE 'N/A' END);
        DBMS_OUTPUT.PUT_LINE('  Grades     : A:' || v_a || ' B:' || v_b || ' C:' || v_c ||
                             ' D:' || v_d || ' F:' || v_f);
        DBMS_OUTPUT.PUT_LINE('----------------------------------------------------');
    END LOOP;
    CLOSE c_courses;

    DBMS_OUTPUT.PUT_LINE('DEPARTMENT TOTAL (' || NVL(p_department, 'ALL') || ')');
    DBMS_OUTPUT.PUT_LINE('  Courses: ' || v_tot_courses || ' | Seats Left: ' || v_tot_seats ||
                         ' | Graded: ' || v_tot_graded || ' | Avg Score: ' ||
                         CASE WHEN v_tot_graded > 0
                              THEN TO_CHAR(ROUND(v_tot_sum / v_tot_graded, 2))
                              ELSE 'N/A' END);
    DBMS_OUTPUT.PUT_LINE('  Grades : A:' || v_tot_a || ' B:' || v_tot_b || ' C:' || v_tot_c ||
                         ' D:' || v_tot_d || ' F:' || v_tot_f);
    DBMS_OUTPUT.PUT_LINE('====================================================');
END pr_course_report;
/

-- ==============================================================================
-- Test executions
-- The GPA runs change data, so this block ROLLBACKs (R9: the caller decides).
-- Without the ROLLBACK the changes stay in the session and spoil Phase 4
-- (old GPA of 1001 shows 3.54 instead of 3.80, and the log gets 47 extra rows).
-- ==============================================================================
DECLARE
    v_changed   NUMBER;
    v_unchanged NUMBER;
BEGIN
    -- 1. Default p_min_graded (= 1); OUT parameters passed by name
    pr_recalculate_all_gpas(p_changed => v_changed, p_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('GPA run (default, min 1 graded) -> Changed: ' || v_changed ||
                         ', Unchanged: ' || v_unchanged);
    ROLLBACK;  -- undo, so the second run starts from the same data

    -- 2. Named notation with p_min_graded => 3
    pr_recalculate_all_gpas(p_min_graded => 3, p_changed => v_changed, p_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('GPA run (p_min_graded => 3)     -> Changed: ' || v_changed ||
                         ', Unchanged: ' || v_unchanged);
    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE(CHR(10));

    -- 3. Positional notation
    pr_course_report('Computer Science');
    DBMS_OUTPUT.PUT_LINE(CHR(10));

    -- 4. Named notation
    pr_course_report(p_department => 'English');
    DBMS_OUTPUT.PUT_LINE(CHR(10));

    -- 5. No argument (default NULL = all departments)
    pr_course_report;
END;
/
