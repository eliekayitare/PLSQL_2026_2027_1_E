-- AUCA INSY 8311 - Assignment 4
-- PHASE 3: batch processing and course reports
SET SERVEROUTPUT ON
SET DEFINE OFF

-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : Recalculates GPAs for active students with enough graded courses
-- Params  : p_min_graded IN NUMBER DEFAULT 1,
--           p_changed OUT NUMBER, p_unchanged OUT NUMBER
-- Rules   : R7, R8, R9
-- Author  : Mugabe Alexis | ID: 20251SEN154
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed OUT NUMBER,
    p_unchanged OUT NUMBER
)
IS
    v_old students.gpa%TYPE;
    v_new students.gpa%TYPE;
    v_graded NUMBER;
BEGIN
    p_changed := 0;
    p_unchanged := 0;

    FOR s IN (SELECT student_id
                FROM students
               WHERE status = 'Active')
    LOOP
        SELECT COUNT(*) INTO v_graded
          FROM enrollments
         WHERE student_id = s.student_id
           AND score IS NOT NULL;

        IF v_graded >= p_min_graded THEN
            pr_recalculate_gpa(s.student_id, v_old, v_new);
            IF NVL(v_old, -1) <> NVL(v_new, -1) THEN
                p_changed := p_changed + 1;
            ELSE
                p_unchanged := p_unchanged + 1;
            END IF;
        END IF;
    END LOOP;
END;
/

-- ===========================================
-- PROCEDURE: pr_course_report
-- Purpose : Prints course capacity, grade and department summary
-- Params  : p_department IN VARCHAR2 DEFAULT NULL
-- Rules   : R3, R6, R9
-- Author  : Mugabe Alexis | ID: 20251SEN154
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
)
IS
    CURSOR c_courses IS
        SELECT course_id, course_code, course_name, instructor, department
          FROM courses
         WHERE p_department IS NULL OR department = p_department
         ORDER BY course_code;

    CURSOR c_enrollments (p_course_id courses.course_id%TYPE) IS
        SELECT score, grade
          FROM enrollments
         WHERE course_id = p_course_id
           AND status = 'Active';

    v_course_id courses.course_id%TYPE;
    v_course_code courses.course_code%TYPE;
    v_course_name courses.course_name%TYPE;
    v_instructor courses.instructor%TYPE;
    v_department courses.department%TYPE;
    v_graded NUMBER;
    v_course_score_sum NUMBER;
    v_grand_score_sum NUMBER := 0;
    v_avg NUMBER;
    v_a NUMBER;
    v_b NUMBER;
    v_c NUMBER;
    v_d NUMBER;
    v_f NUMBER;
    v_course_count NUMBER := 0;
    v_total_graded NUMBER := 0;
    v_total_score NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('REGISTRAR COURSE REPORT: ' ||
                         NVL(p_department, 'ALL DEPARTMENTS'));

    OPEN c_courses;
    LOOP
        FETCH c_courses INTO v_course_id, v_course_code, v_course_name,
                             v_instructor, v_department;
        EXIT WHEN c_courses%NOTFOUND;

        v_course_count := v_course_count + 1;
        v_graded := 0; v_course_score_sum := 0;
        v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;

        FOR e IN c_enrollments(v_course_id) LOOP
            IF e.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_course_score_sum := v_course_score_sum + e.score;
                CASE fn_letter_grade(e.score)
                    WHEN 'A' THEN v_a := v_a + 1;
                    WHEN 'B' THEN v_b := v_b + 1;
                    WHEN 'C' THEN v_c := v_c + 1;
                    WHEN 'D' THEN v_d := v_d + 1;
                    WHEN 'F' THEN v_f := v_f + 1;
                END CASE;
            END IF;
        END LOOP;

        v_total_graded := v_total_graded + v_graded;
        v_grand_score_sum := v_grand_score_sum + v_course_score_sum;

        IF v_graded > 0 THEN v_avg := ROUND(v_course_score_sum / v_graded, 2);
        ELSE v_avg := NULL; END IF;

        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
        DBMS_OUTPUT.PUT_LINE(v_course_code || ' - ' || v_course_name);
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || NVL(v_instructor, 'Not assigned'));
        DBMS_OUTPUT.PUT_LINE('Seats left: ' || fn_seats_left(v_course_id));
        DBMS_OUTPUT.PUT_LINE('Graded: ' || v_graded || ', Average: ' || NVL(TO_CHAR(v_avg), 'N/A'));
        DBMS_OUTPUT.PUT_LINE('Grades A=' || v_a || ' B=' || v_b || ' C=' || v_c ||
                             ' D=' || v_d || ' F=' || v_f);
    END LOOP;
    CLOSE c_courses;

    DBMS_OUTPUT.PUT_LINE('DEPARTMENT TOTAL: courses=' || v_course_count ||
                         ', graded enrollments=' || v_total_graded ||
                         ', average score=' ||
                         CASE WHEN v_total_graded > 0
                              THEN TO_CHAR(ROUND(v_grand_score_sum / v_total_graded, 2))
                              ELSE 'N/A' END);
EXCEPTION
    WHEN OTHERS THEN
        IF c_courses%ISOPEN THEN CLOSE c_courses; END IF;
        RAISE;
END;
/


-- Required Phase 3 demonstrations: default and named notation.
DECLARE
    v_changed NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(v_changed => v_changed,
                            v_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Default minimum: changed=' || v_changed ||
                         ', unchanged=' || v_unchanged);

    pr_recalculate_all_gpas(p_min_graded => 3,
                            p_changed => v_changed,
                            p_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Minimum 3 graded: changed=' || v_changed ||
                         ', unchanged=' || v_unchanged);
END;
/

-- Required report demonstrations: positional, named, and default argument.
BEGIN
    pr_course_report('Computer Science');
    pr_course_report(p_department => 'English');
    pr_course_report;
END;
/
