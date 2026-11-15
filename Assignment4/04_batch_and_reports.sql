-- ============================================================================
-- Script : 04_batch_and_reports.sql
-- Phase  : Phase 3 - Batch Processing and Reports with Cursors (20 pts)
-- Purpose: Creates pr_recalculate_all_gpas and pr_course_report using cursor
--          FOR loops, explicit cursors (OPEN/FETCH/CLOSE), and parameterized
--          nested cursors.
-- Author : [Muhire Daddy]  ID: [29637]
-- ============================================================================

SET SERVEROUTPUT ON;

-- ============================================================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose  : Batch-recalculates GPAs for all Active students with at least
--            p_min_graded graded courses
-- Params   : p_min_graded IN  NUMBER DEFAULT 1,
--            p_changed    OUT NUMBER,
--            p_unchanged  OUT NUMBER
-- Rules    : R7, R8, R9 (reuses pr_recalculate_gpa)
-- Author   : [Muhire Daddy]  ID: [29637]
-- ============================================================================
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN  NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
)
IS
    CURSOR c_active_students IS
        SELECT s.student_id
        FROM students s
        WHERE s.status = 'Active'
          AND (
              SELECT COUNT(*)
              FROM enrollments e
              WHERE e.student_id = s.student_id
                AND e.score IS NOT NULL
          ) >= p_min_graded
        ORDER BY s.student_id;

    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;
BEGIN
    p_changed   := 0;
    p_unchanged := 0;

    FOR r_stu IN c_active_students LOOP
        pr_recalculate_gpa(r_stu.student_id, v_old_gpa, v_new_gpa);

        IF NVL(v_new_gpa, -1) <> NVL(v_old_gpa, -1) THEN
            p_changed := p_changed + 1;
        ELSE
            p_unchanged := p_unchanged + 1;
        END IF;
    END LOOP;
END pr_recalculate_all_gpas;
/

-- ============================================================================
-- PROCEDURE: pr_course_report
-- Purpose  : Prints a departmental (or university-wide) course summary with
--            seats left, graded counts, average scores, and grade breakdown
-- Params   : p_department IN VARCHAR2 DEFAULT NULL
-- Rules    : R6, R9 (reuses fn_seats_left)
-- Author   : [Muhire Daddy]  ID: [29637]
-- ============================================================================
CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
)
IS
    -- Explicit outer cursor over courses in the requested department (or all)
    CURSOR c_courses IS
        SELECT course_id,
               course_code,
               course_name,
               instructor,
               department
        FROM courses
        WHERE p_department IS NULL
           OR UPPER(department) = UPPER(p_department)
        ORDER BY department, course_code;

    -- Parameterized inner cursor over a course's enrollments
    CURSOR c_enrollments (p_course_id courses.course_id%TYPE) IS
        SELECT score,
               grade,
               status
        FROM enrollments
        WHERE course_id = p_course_id;

    v_course        c_courses%ROWTYPE;
    v_seats_left    NUMBER;
    v_graded_count  NUMBER;
    v_score_sum     NUMBER;
    v_avg_display   VARCHAR2(10);
    v_cnt_a         NUMBER;
    v_cnt_b         NUMBER;
    v_cnt_c         NUMBER;
    v_cnt_d         NUMBER;
    v_cnt_f         NUMBER;

    -- Department / overall totals
    v_total_courses NUMBER := 0;
    v_total_graded  NUMBER := 0;
    v_total_seats   NUMBER := 0;
    v_total_a       NUMBER := 0;
    v_total_b       NUMBER := 0;
    v_total_c       NUMBER := 0;
    v_total_d       NUMBER := 0;
    v_total_f       NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('================================================================================');
    DBMS_OUTPUT.PUT_LINE('COURSE REPORT - DEPARTMENT: ' || NVL(p_department, 'ALL DEPARTMENTS'));
    DBMS_OUTPUT.PUT_LINE('================================================================================');

    OPEN c_courses;
    LOOP
        FETCH c_courses INTO v_course;
        EXIT WHEN c_courses%NOTFOUND;

        v_seats_left   := fn_seats_left(v_course.course_id);
        v_graded_count := 0;
        v_score_sum    := 0;
        v_cnt_a        := 0;
        v_cnt_b        := 0;
        v_cnt_c        := 0;
        v_cnt_d        := 0;
        v_cnt_f        := 0;

        FOR r_enr IN c_enrollments(v_course.course_id) LOOP
            IF r_enr.score IS NOT NULL THEN
                v_graded_count := v_graded_count + 1;
                v_score_sum    := v_score_sum + r_enr.score;

                CASE
                    WHEN r_enr.score >= 90 THEN v_cnt_a := v_cnt_a + 1;
                    WHEN r_enr.score >= 80 THEN v_cnt_b := v_cnt_b + 1;
                    WHEN r_enr.score >= 70 THEN v_cnt_c := v_cnt_c + 1;
                    WHEN r_enr.score >= 60 THEN v_cnt_d := v_cnt_d + 1;
                    ELSE                        v_cnt_f := v_cnt_f + 1;
                END CASE;
            END IF;
        END LOOP;

        IF v_graded_count > 0 THEN
            v_avg_display := TO_CHAR(ROUND(v_score_sum / v_graded_count, 2), 'FM990.00');
        ELSE
            v_avg_display := 'N/A';
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            RPAD(v_course.course_code, 8) || ' | ' ||
            RPAD(v_course.course_name, 28) || ' | ' ||
            RPAD(NVL(v_course.instructor, 'TBD'), 14) || ' | ' ||
            'Seats: ' || LPAD(v_seats_left, 2) || ' | ' ||
            'Graded: ' || LPAD(v_graded_count, 2) || ' | ' ||
            'Avg: ' || LPAD(v_avg_display, 6) || ' | ' ||
            'A:' || v_cnt_a || ' B:' || v_cnt_b || ' C:' || v_cnt_c ||
            ' D:' || v_cnt_d || ' F:' || v_cnt_f
        );

        v_total_courses := v_total_courses + 1;
        v_total_seats   := v_total_seats + v_seats_left;
        v_total_graded  := v_total_graded + v_graded_count;
        v_total_a       := v_total_a + v_cnt_a;
        v_total_b       := v_total_b + v_cnt_b;
        v_total_c       := v_total_c + v_cnt_c;
        v_total_d       := v_total_d + v_cnt_d;
        v_total_f       := v_total_f + v_cnt_f;
    END LOOP;
    CLOSE c_courses;

    DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE(
        'DEPARTMENT TOTAL (' || NVL(p_department, 'ALL') || '): ' ||
        v_total_courses || ' courses | Seats Left: ' || v_total_seats ||
        ' | Graded: ' || v_total_graded ||
        ' | Grades -> A:' || v_total_a || ' B:' || v_total_b ||
        ' C:' || v_total_c || ' D:' || v_total_d || ' F:' || v_total_f
    );
    DBMS_OUTPUT.PUT_LINE('================================================================================');
END pr_course_report;
/

-- ============================================================================
-- Test Block for Phase 3 Procedures
-- ============================================================================
DECLARE
    v_changed   NUMBER;
    v_unchanged NUMBER;
BEGIN
    -- 1. Call pr_recalculate_all_gpas with default (p_min_graded => 1)
    pr_recalculate_all_gpas(p_changed => v_changed, p_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Batch GPA (default p_min_graded=1) -> Changed: ' ||
                         v_changed || ', Unchanged: ' || v_unchanged);

    -- Rollback so the second call runs against the original baseline GPAs
    ROLLBACK;

    -- 2. Call pr_recalculate_all_gpas with named notation (p_min_graded => 3)
    pr_recalculate_all_gpas(
        p_min_graded => 3,
        p_changed    => v_changed,
        p_unchanged  => v_unchanged
    );
    DBMS_OUTPUT.PUT_LINE('Batch GPA (named p_min_graded => 3) -> Changed: ' ||
                         v_changed || ', Unchanged: ' || v_unchanged);

    -- Rollback so baseline data remains clean for Phase 4
    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('');

    -- 3. Call pr_course_report with positional notation for 'Computer Science'
    pr_course_report('Computer Science');

    DBMS_OUTPUT.PUT_LINE('');

    -- 4. Call pr_course_report with named notation for 'English'
    pr_course_report(p_department => 'English');

    DBMS_OUTPUT.PUT_LINE('');

    -- 5. Call pr_course_report with no argument (all departments)
    pr_course_report;
END;
/