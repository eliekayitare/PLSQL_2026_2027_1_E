-- =====================================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 4 : The AUCA Registrar Module
-- Script      : 04_batch_and_reports.sql  (Phase 3)
-- Author      : Keza Uluat Kendra | ID: 29083
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : recalculates the GPA of every Active student with enough graded courses
-- Params  : p_min_graded IN  NUMBER DEFAULT 1
--           p_changed    OUT NUMBER
--           p_unchanged  OUT NUMBER
-- Rules   : R7 (via pr_recalculate_gpa), R8, R9
-- Author  : Keza Uluat Kendra | ID: 29083
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN  NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
)
IS
    v_old students.gpa%TYPE;
    v_new students.gpa%TYPE;
BEGIN
    p_changed   := 0;
    p_unchanged := 0;

    FOR r IN (SELECT s.student_id,
                     (SELECT COUNT(*)
                      FROM   enrollments e
                      WHERE  e.student_id = s.student_id
                      AND    e.score IS NOT NULL) AS graded_count
              FROM   students s
              WHERE  s.status = 'Active'
              ORDER BY s.student_id)
    LOOP
        IF r.graded_count >= p_min_graded THEN
            pr_recalculate_gpa(r.student_id, v_old, v_new);

            IF (v_old IS NULL AND v_new IS NOT NULL) OR v_old <> v_new THEN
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
-- Purpose : prints a course report per department with grade distribution
-- Params  : p_department IN courses.department%TYPE DEFAULT NULL
--           (NULL means all departments)
-- Rules   : R3 (via fn_seats_left), R6 (via fn_letter_grade)
-- Author  : Keza Uluat Kendra | ID: 29083
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN courses.department%TYPE DEFAULT NULL
)
IS
    CURSOR c_courses IS
        SELECT course_id,
               course_code,
               course_name,
               department AS department_name,
               instructor
        FROM   courses
        WHERE  p_department IS NULL
        OR     department = p_department
        ORDER BY department, course_code;

    CURSOR c_enrollments (p_course_id courses.course_id%TYPE) IS
        SELECT score
        FROM   enrollments
        WHERE  course_id = p_course_id;

    v_course      c_courses%ROWTYPE;
    v_current_dep courses.department%TYPE;
    v_first       BOOLEAN := TRUE;

    v_graded      NUMBER;
    v_sum         NUMBER;
    v_a           NUMBER;
    v_b           NUMBER;
    v_c           NUMBER;
    v_d           NUMBER;
    v_f           NUMBER;

    v_dep_courses NUMBER := 0;
    v_dep_graded  NUMBER := 0;
    v_dep_sum     NUMBER := 0;
    v_all_courses NUMBER := 0;
    v_all_graded  NUMBER := 0;
    v_all_sum     NUMBER := 0;

    PROCEDURE print_dep_total IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('  >> TOTAL ' || NVL(v_current_dep, 'No department')
            || ': ' || v_dep_courses || ' course(s), ' || v_dep_graded
            || ' graded, average '
            || CASE WHEN v_dep_graded > 0
                    THEN TO_CHAR(ROUND(v_dep_sum / v_dep_graded, 2), 'FM990.00')
                    ELSE 'N/A' END);
        DBMS_OUTPUT.PUT_LINE('');
    END print_dep_total;
BEGIN
    DBMS_OUTPUT.PUT_LINE('===== COURSE REPORT: ' || NVL(p_department, 'ALL DEPARTMENTS') || ' =====');

    OPEN c_courses;
    LOOP
        FETCH c_courses INTO v_course;
        EXIT WHEN c_courses%NOTFOUND;

        IF v_first OR NVL(v_course.department_name, '~') <> NVL(v_current_dep, '~') THEN
            IF NOT v_first THEN
                print_dep_total;
            END IF;
            v_current_dep := v_course.department_name;
            v_dep_courses := 0;
            v_dep_graded  := 0;
            v_dep_sum     := 0;
            v_first       := FALSE;
            DBMS_OUTPUT.PUT_LINE('Department: ' || NVL(v_current_dep, 'No department'));
        END IF;

        v_graded := 0; v_sum := 0;
        v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;

        FOR r IN c_enrollments(v_course.course_id) LOOP
            IF r.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_sum    := v_sum + r.score;
            END IF;

            CASE fn_letter_grade(r.score)
                WHEN 'A' THEN v_a := v_a + 1;
                WHEN 'B' THEN v_b := v_b + 1;
                WHEN 'C' THEN v_c := v_c + 1;
                WHEN 'D' THEN v_d := v_d + 1;
                WHEN 'F' THEN v_f := v_f + 1;
                ELSE NULL;
            END CASE;
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('  ' || v_course.course_code || ' - ' || v_course.course_name);
        DBMS_OUTPUT.PUT_LINE('     Instructor : ' || NVL(TO_CHAR(v_course.instructor), 'Not assigned'));
        DBMS_OUTPUT.PUT_LINE('     Seats left : ' || fn_seats_left(v_course.course_id));
        DBMS_OUTPUT.PUT_LINE('     Graded     : ' || v_graded
            || '   Average: '
            || CASE WHEN v_graded > 0
                    THEN TO_CHAR(ROUND(v_sum / v_graded, 2), 'FM990.00')
                    ELSE 'N/A' END);
        DBMS_OUTPUT.PUT_LINE('     Grades     : A=' || v_a || '  B=' || v_b || '  C=' || v_c
            || '  D=' || v_d || '  F=' || v_f);

        v_dep_courses := v_dep_courses + 1;
        v_dep_graded  := v_dep_graded + v_graded;
        v_dep_sum     := v_dep_sum + v_sum;
        v_all_courses := v_all_courses + 1;
        v_all_graded  := v_all_graded + v_graded;
        v_all_sum     := v_all_sum + v_sum;
    END LOOP;
    CLOSE c_courses;

    IF v_first THEN
        DBMS_OUTPUT.PUT_LINE('No courses found.');
    ELSE
        print_dep_total;
        IF p_department IS NULL THEN
            DBMS_OUTPUT.PUT_LINE('GRAND TOTAL: ' || v_all_courses || ' course(s), '
                || v_all_graded || ' graded, average '
                || CASE WHEN v_all_graded > 0
                        THEN TO_CHAR(ROUND(v_all_sum / v_all_graded, 2), 'FM990.00')
                        ELSE 'N/A' END);
        END IF;
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        IF c_courses%ISOPEN THEN
            CLOSE c_courses;
        END IF;
        DBMS_OUTPUT.PUT_LINE('Report error: ' || SQLERRM);
END pr_course_report;
/

-- ---------------------------------------------------------------------
-- Phase 3 tests (rolled back so the data stays unchanged)
-- ---------------------------------------------------------------------
DECLARE
    v_changed   NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(p_changed => v_changed, p_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Default (p_min_graded = 1): changed = ' || v_changed
                         || ', unchanged = ' || v_unchanged);
    ROLLBACK;

    pr_recalculate_all_gpas(p_min_graded => 3, p_changed => v_changed, p_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Named (p_min_graded => 3): changed = ' || v_changed
                         || ', unchanged = ' || v_unchanged);
    ROLLBACK;
END;
/

BEGIN
    pr_course_report('Computer Science');
END;
/

BEGIN
    pr_course_report(p_department => 'English');
END;
/

BEGIN
    pr_course_report;
END;
/
