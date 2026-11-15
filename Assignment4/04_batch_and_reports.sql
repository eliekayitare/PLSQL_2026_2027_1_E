-- ===========================================
-- Phase 3: Batch Processing and Reports with Cursors
-- Author : Marwan Essameldin Said | ID: 28860
-- ===========================================
SET SERVEROUTPUT ON;

-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : recalculates the GPA of every Active student that has at least
--           p_min_graded graded courses, and counts changed / unchanged GPAs
-- Params  : p_min_graded IN  NUMBER DEFAULT 1,
--           p_changed    OUT NUMBER,
--           p_unchanged  OUT NUMBER
-- Rules   : R7, R8, R9 (through pr_recalculate_gpa)
-- Author  : Marwan Essameldin Said | ID: 28860
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN  NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
) IS
    v_graded  NUMBER;
    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;
BEGIN
    p_changed   := 0;
    p_unchanged := 0;

    FOR r IN (SELECT student_id FROM students WHERE status = 'Active' ORDER BY student_id) LOOP
        SELECT COUNT(*) INTO v_graded
        FROM   enrollments
        WHERE  student_id = r.student_id
        AND    score IS NOT NULL;

        IF v_graded >= p_min_graded THEN
            pr_recalculate_gpa(r.student_id, v_old_gpa, v_new_gpa);
            IF NVL(v_old_gpa, -1) <> NVL(v_new_gpa, -1) THEN
                p_changed := p_changed + 1;
            ELSE
                p_unchanged := p_unchanged + 1;
            END IF;
        END IF;
    END LOOP;
END pr_recalculate_all_gpas;
/

-- ===========================================
-- PROCEDURE: pr_course_report
-- Purpose : prints, per course, instructor, seats left, graded count, average
--           and A-F distribution, then a department total
-- Params  : p_department IN VARCHAR2 DEFAULT NULL (NULL = all departments)
-- Rules   : R3 (fn_seats_left), R6 (fn_letter_grade)
-- Author  : Marwan Essameldin Said | ID: 28860
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
) IS
    -- ASSUMPTION: courses has department_id and instructor_id;
    -- departments has department_name; employees has employee_id, first_name, last_name.
    -- Check with DESC courses / DESC employees / DESC departments and adjust the names.
    CURSOR c_courses IS
        SELECT c.course_id, c.course_code, c.course_name,
               NVL(emp.first_name || ' ' || emp.last_name, 'N/A') AS instructor
        FROM   courses c
        LEFT JOIN departments d   ON c.department_id = d.department_id
        LEFT JOIN employees   emp ON c.instructor_id = emp.employee_id
        WHERE  p_department IS NULL OR d.department_name = p_department
        ORDER BY c.course_code;

    CURSOR c_enr (p_course_id courses.course_id%TYPE) IS
        SELECT score
        FROM   enrollments
        WHERE  course_id = p_course_id;

    v_course   c_courses%ROWTYPE;
    v_graded   NUMBER;
    v_sum      NUMBER;
    v_a NUMBER; v_b NUMBER; v_c NUMBER; v_d NUMBER; v_f NUMBER;
    v_tot_courses NUMBER := 0;
    v_tot_graded  NUMBER := 0;
    v_tot_sum     NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('===== COURSE REPORT: ' || NVL(p_department, 'ALL DEPARTMENTS') || ' =====');

    OPEN c_courses;
    LOOP
        FETCH c_courses INTO v_course;
        EXIT WHEN c_courses%NOTFOUND;

        v_graded := 0; v_sum := 0;
        v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;

        FOR e IN c_enr(v_course.course_id) LOOP
            IF e.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_sum    := v_sum + e.score;
                CASE fn_letter_grade(e.score)
                    WHEN 'A' THEN v_a := v_a + 1;
                    WHEN 'B' THEN v_b := v_b + 1;
                    WHEN 'C' THEN v_c := v_c + 1;
                    WHEN 'D' THEN v_d := v_d + 1;
                    ELSE          v_f := v_f + 1;
                END CASE;
            END IF;
        END LOOP;

        v_tot_courses := v_tot_courses + 1;
        v_tot_graded  := v_tot_graded + v_graded;
        v_tot_sum     := v_tot_sum + v_sum;

        DBMS_OUTPUT.PUT_LINE(v_course.course_code || ' - ' || v_course.course_name
            || ' | Instructor: ' || v_course.instructor
            || ' | Seats left: ' || fn_seats_left(v_course.course_id));
        DBMS_OUTPUT.PUT_LINE('    Graded: ' || v_graded
            || ' | Average: ' || CASE WHEN v_graded = 0 THEN 'n/a' ELSE TO_CHAR(ROUND(v_sum / v_graded, 2)) END
            || ' | A:' || v_a || ' B:' || v_b || ' C:' || v_c || ' D:' || v_d || ' F:' || v_f);
    END LOOP;
    CLOSE c_courses;

    DBMS_OUTPUT.PUT_LINE('TOTAL ' || NVL(p_department, 'ALL') || ': ' || v_tot_courses || ' courses, '
        || v_tot_graded || ' graded, average '
        || CASE WHEN v_tot_graded = 0 THEN 'n/a' ELSE TO_CHAR(ROUND(v_tot_sum / v_tot_graded, 2)) END);
END pr_course_report;
/

-- ===========================================
-- Tests (everything is rolled back at the end, R9: the caller decides)
-- ===========================================
DECLARE
    v_changed   NUMBER;
    v_unchanged NUMBER;
BEGIN
    -- default value for p_min_graded (= 1)
    pr_recalculate_all_gpas(p_changed => v_changed, p_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Default (min 1)  -> changed: ' || v_changed || ', unchanged: ' || v_unchanged);

    -- named notation
    pr_recalculate_all_gpas(p_min_graded => 3, p_changed => v_changed, p_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Named (min 3)    -> changed: ' || v_changed || ', unchanged: ' || v_unchanged);

    pr_course_report('Computer Science');          -- positional
    pr_course_report(p_department => 'English');   -- named
    pr_course_report;                              -- no argument = all

    ROLLBACK;
END;
/