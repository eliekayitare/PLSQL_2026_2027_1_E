-- ============================================================================
-- Assignment 4 - Phase 3: Batch Processing and Reports with Cursors
-- Author : Bintou Adam Abakar  ID: 28878
-- ============================================================================

-- 3.1 pr_recalculate_all_gpas
/*
PROCEDURE: pr_recalculate_all_gpas
Purpose: recalculates GPA for active students meeting minimum graded course count
Params p_min_graded IN NUMBER DEFAULT 1,
       p_changed OUT NUMBER,
       p_unchanged OUT NUMBER
Rules : R7, R8, R9
Author
==
Bintou Adam Abakar  ID: 28878
==
*/
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN  NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
) IS
    CURSOR c_active_students IS
        SELECT student_id, gpa
          FROM students
         WHERE status = 'Active'
         ORDER BY student_id;

    v_graded_count NUMBER;
    v_old_gpa      students.gpa%TYPE;
    v_new_gpa      students.gpa%TYPE;
BEGIN
    p_changed   := 0;
    p_unchanged := 0;

    FOR r_stu IN c_active_students LOOP
        SELECT COUNT(*)
          INTO v_graded_count
          FROM enrollments
         WHERE student_id = r_stu.student_id
           AND score IS NOT NULL;

        IF v_graded_count >= NVL(p_min_graded, 1) THEN
            pr_recalculate_gpa(
                p_student_id => r_stu.student_id,
                p_old_gpa    => v_old_gpa,
                p_new_gpa    => v_new_gpa
            );

            IF NVL(v_old_gpa, -1) <> NVL(v_new_gpa, -1) THEN
                p_changed := p_changed + 1;
            ELSE
                p_unchanged := p_unchanged + 1;
            END IF;
        END IF;
    END LOOP;
END pr_recalculate_all_gpas;
/

-- 3.2 pr_course_report
/*
PROCEDURE: pr_course_report
Purpose: prints a formatted enrollment and grade report by department or all departments
Params p_department IN departments.department_name%TYPE DEFAULT NULL
Rules : R3, R6, R9
Author
==
Bintou Adam Abakar  ID: 28878
==
*/
CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN departments.department_name%TYPE DEFAULT NULL
) IS
    CURSOR c_courses IS
        SELECT c.course_id,
               c.course_code,
               c.course_name,
               NVL(e.first_name || ' ' || e.last_name, 'Unassigned') AS instructor_name,
               d.department_name
          FROM courses c
          JOIN departments d
            ON d.department_id = c.department_id
          LEFT JOIN employees e
            ON e.employee_id = c.instructor_id
         WHERE p_department IS NULL
            OR UPPER(d.department_name) = UPPER(p_department)
         ORDER BY d.department_name, c.course_code;

    CURSOR c_enrollments (cp_course_id IN enrollments.course_id%TYPE) IS
        SELECT score, grade
          FROM enrollments
         WHERE course_id = cp_course_id;

    v_course_row    c_courses%ROWTYPE;
    v_seats_left    NUMBER;
    v_graded_cnt    NUMBER;
    v_sum_scores    NUMBER;
    v_avg_score     NUMBER;
    v_cnt_a         NUMBER;
    v_cnt_b         NUMBER;
    v_cnt_c         NUMBER;
    v_cnt_d         NUMBER;
    v_cnt_f         NUMBER;
    v_grade_letter  VARCHAR2(2);
    v_course_total  NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('====================================================================');
    DBMS_OUTPUT.PUT_LINE('COURSE REPORT - Filter: ' || NVL(p_department, 'ALL DEPARTMENTS'));
    DBMS_OUTPUT.PUT_LINE('====================================================================');

    OPEN c_courses;
    LOOP
        FETCH c_courses INTO v_course_row;
        EXIT WHEN c_courses%NOTFOUND;

        v_course_total := v_course_total + 1;
        v_seats_left   := fn_seats_left(v_course_row.course_id);
        v_graded_cnt   := 0;
        v_sum_scores   := 0;
        v_cnt_a        := 0;
        v_cnt_b        := 0;
        v_cnt_c        := 0;
        v_cnt_d        := 0;
        v_cnt_f        := 0;

        FOR r_enr IN c_enrollments(v_course_row.course_id) LOOP
            IF r_enr.score IS NOT NULL THEN
                v_graded_cnt := v_graded_cnt + 1;
                v_sum_scores := v_sum_scores + r_enr.score;

                v_grade_letter := NVL(r_enr.grade, fn_letter_grade(r_enr.score));
                CASE v_grade_letter
                    WHEN 'A' THEN v_cnt_a := v_cnt_a + 1;
                    WHEN 'B' THEN v_cnt_b := v_cnt_b + 1;
                    WHEN 'C' THEN v_cnt_c := v_cnt_c + 1;
                    WHEN 'D' THEN v_cnt_d := v_cnt_d + 1;
                    ELSE v_cnt_f := v_cnt_f + 1;
                END CASE;
            END IF;
        END LOOP;

        IF v_graded_cnt > 0 THEN
            v_avg_score := ROUND(v_sum_scores / v_graded_cnt, 2);
        ELSE
            v_avg_score := NULL;
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            v_course_row.course_code || ' - ' || v_course_row.course_name ||
            ' | Instructor: ' || v_course_row.instructor_name ||
            ' | Seats left: ' || NVL(TO_CHAR(v_seats_left), 'N/A')
        );
        DBMS_OUTPUT.PUT_LINE(
            '   Graded: ' || v_graded_cnt ||
            ' | Avg score: ' || NVL(TO_CHAR(v_avg_score), 'N/A') ||
            ' | Grades [A:' || v_cnt_a ||
            ', B:' || v_cnt_b ||
            ', C:' || v_cnt_c ||
            ', D:' || v_cnt_d ||
            ', F:' || v_cnt_f || ']'
        );
    END LOOP;
    CLOSE c_courses;

    DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Department (' || NVL(p_department, 'ALL') || ') total courses: ' || v_course_total);
    DBMS_OUTPUT.PUT_LINE('====================================================================');
END pr_course_report;
/

-- Test calls for Phase 3 (default, named notation, positional, no argument)
SET SERVEROUTPUT ON
DECLARE
    v_ch NUMBER;
    v_un NUMBER;
BEGIN
    pr_recalculate_all_gpas(p_changed => v_ch, p_unchanged => v_un);
    DBMS_OUTPUT.PUT_LINE('Default min_graded (1) -> Changed: ' || v_ch || ', Unchanged: ' || v_un);

    pr_recalculate_all_gpas(p_min_graded => 3, p_changed => v_ch, p_unchanged => v_un);
    DBMS_OUTPUT.PUT_LINE('Named min_graded => 3 -> Changed: ' || v_ch || ', Unchanged: ' || v_un);

    pr_course_report('Computer Science');
    pr_course_report(p_department => 'English');
    pr_course_report;
END;
/