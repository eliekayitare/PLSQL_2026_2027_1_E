-- ============================================================================
-- SCRIPT  : 04_batch_and_reports.sql
-- Purpose : PHASE 3 - Batch processing and reports
-- Author  : Hirwa Joshua | ID: 28324
-- Depends : 01_setup_and_baseline.sql, 02_functions.sql, 03_procedures.sql
-- Contains: pr_recalculate_all_gpas, pr_course_report, and a test block
-- ============================================================================

SET SERVEROUTPUT ON
SET LINESIZE 200


-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : Batch recalculates GPAs for active students
--           with at least p_min_graded graded courses.
-- Params  : p_min_graded IN NUMBER DEFAULT 1,
--           p_changed OUT NUMBER,
--           p_unchanged OUT NUMBER
-- Rules   : R7, R8, R9
-- Author  : Hirwa Joshua | ID: 28324
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
)
IS
    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;
BEGIN
    p_changed := 0;
    p_unchanged := 0;

    FOR r IN (
        SELECT s.student_id
        FROM students s
        WHERE s.status = 'Active'
          AND (
              SELECT COUNT(*)
              FROM enrollments e
              WHERE e.student_id = s.student_id
                AND e.score IS NOT NULL
          ) >= p_min_graded
    )
    LOOP
        pr_recalculate_gpa(
            r.student_id,
            v_old_gpa,
            v_new_gpa
        );

        IF NVL(v_old_gpa, -1) <> NVL(v_new_gpa, -1) THEN
            p_changed := p_changed + 1;
        ELSE
            p_unchanged := p_unchanged + 1;
        END IF;
    END LOOP;
END pr_recalculate_all_gpas;
/


-- ===========================================
-- PROCEDURE: pr_course_report
-- Purpose : Prints course capacity, averages,
--           grade distribution and department totals.
-- Params  : p_department IN VARCHAR2 DEFAULT NULL
-- Rules   : R4, R6, R8
-- Author  : Hirwa Joshua | ID: 28324
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
)
IS
    CURSOR c_course IS
        SELECT course_id,
               course_code,
               course_name,
               instructor
        FROM courses
        WHERE p_department IS NULL
           OR department = p_department
        ORDER BY course_code;

    CURSOR c_enroll (p_course_id NUMBER) IS
        SELECT score
        FROM enrollments
        WHERE course_id = p_course_id;

    v_course_id courses.course_id%TYPE;
    v_course_code courses.course_code%TYPE;
    v_course_name courses.course_name%TYPE;
    v_instructor courses.instructor%TYPE;

    v_graded NUMBER;
    v_avg NUMBER;

    v_a NUMBER;
    v_b NUMBER;
    v_c NUMBER;
    v_d NUMBER;
    v_f NUMBER;

    v_total_courses NUMBER := 0;
    v_total_graded NUMBER := 0;
    v_total_score NUMBER := 0;

    v_total_a NUMBER := 0;
    v_total_b NUMBER := 0;
    v_total_c NUMBER := 0;
    v_total_d NUMBER := 0;
    v_total_f NUMBER := 0;

BEGIN

    DBMS_OUTPUT.PUT_LINE('==============================================');
    DBMS_OUTPUT.PUT_LINE('COURSE REPORT: ' || NVL(p_department, 'ALL DEPARTMENTS'));
    DBMS_OUTPUT.PUT_LINE('==============================================');

    OPEN c_course;

    LOOP
        FETCH c_course INTO
            v_course_id,
            v_course_code,
            v_course_name,
            v_instructor;

        EXIT WHEN c_course%NOTFOUND;

        v_total_courses := v_total_courses + 1;

        v_graded := 0;
        v_avg := 0;

        v_a := 0;
        v_b := 0;
        v_c := 0;
        v_d := 0;
        v_f := 0;

        FOR e IN c_enroll(v_course_id)
        LOOP
            IF e.score IS NOT NULL THEN

                v_graded := v_graded + 1;
                v_avg := v_avg + e.score;

                CASE fn_letter_grade(e.score)
                    WHEN 'A' THEN v_a := v_a + 1;
                    WHEN 'B' THEN v_b := v_b + 1;
                    WHEN 'C' THEN v_c := v_c + 1;
                    WHEN 'D' THEN v_d := v_d + 1;
                    WHEN 'F' THEN v_f := v_f + 1;
                END CASE;

            END IF;
        END LOOP;

        DBMS_OUTPUT.PUT_LINE(
            RPAD(v_course_code, 10) ||
            RPAD(v_course_name, 30) ||
            ' | Instr: ' || RPAD(NVL(v_instructor, '-'), 20) ||
            ' | Seats: ' || fn_seats_left(v_course_id) ||
            ' | Graded: ' || v_graded ||
            ' | Avg: ' || NVL(TO_CHAR(ROUND(v_avg / NULLIF(v_graded, 0), 1)), 'N/A') ||
            ' | A=' || v_a ||
            ' B=' || v_b ||
            ' C=' || v_c ||
            ' D=' || v_d ||
            ' F=' || v_f
        );

        v_total_graded := v_total_graded + v_graded;
        v_total_score := v_total_score + v_avg;

        v_total_a := v_total_a + v_a;
        v_total_b := v_total_b + v_b;
        v_total_c := v_total_c + v_c;
        v_total_d := v_total_d + v_d;
        v_total_f := v_total_f + v_f;

    END LOOP;

    CLOSE c_course;

    DBMS_OUTPUT.PUT_LINE('----------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('DEPARTMENT TOTALS');
    DBMS_OUTPUT.PUT_LINE('Total courses: ' || v_total_courses);
    DBMS_OUTPUT.PUT_LINE('Total graded enrollments: ' || v_total_graded);

    DBMS_OUTPUT.PUT_LINE(
        'Overall average: ' ||
        NVL(TO_CHAR(ROUND(v_total_score / NULLIF(v_total_graded, 0), 2)), 'N/A')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Grade distribution: A=' || v_total_a ||
        ' B=' || v_total_b ||
        ' C=' || v_total_c ||
        ' D=' || v_total_d ||
        ' F=' || v_total_f
    );

    DBMS_OUTPUT.PUT_LINE('==============================================');
    DBMS_OUTPUT.PUT_LINE('END OF REPORT');

END pr_course_report;
/


-- ===========================================
-- TEST BLOCK: PHASE 3
-- Purpose : Tests batch GPA recalculation and
--           course reports.
-- ===========================================

DECLARE
    v_ch1 NUMBER;
    v_un1 NUMBER;

    v_ch2 NUMBER;
    v_un2 NUMBER;

BEGIN

    DBMS_OUTPUT.PUT_LINE(
        '=== RUNNING BATCH GPA RECALCULATION TESTS ==='
    );

    pr_recalculate_all_gpas(
        p_changed => v_ch1,
        p_unchanged => v_un1
    );

    DBMS_OUTPUT.PUT_LINE(
        'Default min_graded=1 -> changed=' ||
        v_ch1 || ' unchanged=' || v_un1
    );

    pr_recalculate_all_gpas(
        p_min_graded => 3,
        p_changed => v_ch2,
        p_unchanged => v_un2
    );

    DBMS_OUTPUT.PUT_LINE(
        'min_graded=3 -> changed=' ||
        v_ch2 || ' unchanged=' || v_un2
    );

    DBMS_OUTPUT.PUT_LINE(
        CHR(10) || '=== RUNNING COURSE REPORT TESTS ==='
    );

    pr_course_report('Computer Science');

    pr_course_report(
        p_department => 'English'
    );

    pr_course_report();

END;
/