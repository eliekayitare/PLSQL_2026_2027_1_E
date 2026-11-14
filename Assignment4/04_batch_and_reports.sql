-- =====================================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 4: The AUCA Registrar Module
-- Phase 3: Batch Processing and Reports
-- Student: Jarwin Monboe (26233)
-- Branch: 26233_jarwin_monboe_assignment4
-- =====================================================================


-- =====================================================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : recalculates the GPA of every Active student who has at
--           least p_min_graded graded courses (calls pr_recalculate_gpa)
-- Params  : p_min_graded IN  NUMBER DEFAULT 1
--           p_changed    OUT NUMBER
--           p_unchanged  OUT NUMBER
-- Returns : none (procedure); counts returned through OUT params
-- Rules   : R7, R8, R9
-- Author  : Jarwin Monboe | ID: 26233
-- =====================================================================

CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed OUT NUMBER,
    p_unchanged OUT NUMBER
)
IS
    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;
BEGIN
    p_changed := 0;
    p_unchanged := 0;

    FOR student_rec IN (
        SELECT
            s.student_id,
            COUNT(e.score) AS graded_courses
        FROM students s
        JOIN enrollments e
            ON s.student_id = e.student_id
        WHERE s.status = 'Active'
        AND e.score IS NOT NULL
        GROUP BY s.student_id
        HAVING COUNT(e.score) >= p_min_graded
    )
    LOOP

        pr_recalculate_gpa(
            student_rec.student_id,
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


-- =====================================================================
-- PROCEDURE: pr_course_report
-- Purpose : prints a per-course performance report and a department total
-- Params  : p_department IN VARCHAR2 DEFAULT NULL (NULL = all departments)
-- Returns : none (procedure); output is printed with DBMS_OUTPUT
-- Rules   : R3, R6, R7
-- Author  : Jarwin Monboe | ID: 26233
-- =====================================================================

CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
)
IS
    -- Explicit outer cursor for courses.
    CURSOR c_courses IS
        SELECT
            course_id,
            course_code,
            course_name,
            instructor,
            department
        FROM courses
        WHERE p_department IS NULL
           OR UPPER(department) = UPPER(p_department)
        ORDER BY course_code;

    v_course c_courses%ROWTYPE;

    -- Inner cursor with a course ID parameter.
    CURSOR c_enrollments (
        p_course_id enrollments.course_id%TYPE
    ) IS
        SELECT score, grade
        FROM enrollments
        WHERE course_id = p_course_id
        AND status = 'Active';

    -- Per-course totals.
    v_graded NUMBER;
    v_sum NUMBER;
    v_average NUMBER;
    v_seats NUMBER;

    v_a NUMBER;
    v_b NUMBER;
    v_c NUMBER;
    v_d NUMBER;
    v_f NUMBER;

    -- Department totals.
    v_total_courses NUMBER := 0;
    v_total_graded NUMBER := 0;
    v_total_sum NUMBER := 0;

    v_total_a NUMBER := 0;
    v_total_b NUMBER := 0;
    v_total_c NUMBER := 0;
    v_total_d NUMBER := 0;
    v_total_f NUMBER := 0;

BEGIN
    DBMS_OUTPUT.PUT_LINE('======================================');
    DBMS_OUTPUT.PUT_LINE('       COURSE PERFORMANCE REPORT');
    DBMS_OUTPUT.PUT_LINE('======================================');

    -- Open the outer cursor.
    OPEN c_courses;

    LOOP
        FETCH c_courses INTO v_course;
        EXIT WHEN c_courses%NOTFOUND;

        -- Reset course totals.
        v_graded := 0;
        v_sum := 0;

        v_a := 0;
        v_b := 0;
        v_c := 0;
        v_d := 0;
        v_f := 0;

        v_seats := fn_seats_left(v_course.course_id);

        -- Process enrollments using the inner cursor.
        FOR enrollment_rec IN c_enrollments(v_course.course_id)
        LOOP

            IF enrollment_rec.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_sum := v_sum + enrollment_rec.score;
            END IF;

            -- Grade distribution using CASE.
            CASE enrollment_rec.grade
                WHEN 'A' THEN
                    v_a := v_a + 1;
                WHEN 'B' THEN
                    v_b := v_b + 1;
                WHEN 'C' THEN
                    v_c := v_c + 1;
                WHEN 'D' THEN
                    v_d := v_d + 1;
                WHEN 'F' THEN
                    v_f := v_f + 1;
                ELSE
                    NULL;
            END CASE;

        END LOOP;

        IF v_graded > 0 THEN
            v_average := ROUND(v_sum / v_graded, 2);
        ELSE
            v_average := NULL;
        END IF;

        -- Display course information.
        DBMS_OUTPUT.PUT_LINE('--------------------------------------');
        DBMS_OUTPUT.PUT_LINE(
            'Course: ' || v_course.course_code ||
            ' - ' || v_course.course_name
        );

        DBMS_OUTPUT.PUT_LINE(
            'Instructor: ' || v_course.instructor
        );

        DBMS_OUTPUT.PUT_LINE(
            'Seats left: ' || NVL(TO_CHAR(v_seats), 'N/A')
        );

        DBMS_OUTPUT.PUT_LINE(
            'Number graded: ' || v_graded
        );

        DBMS_OUTPUT.PUT_LINE(
            'Average score: ' ||
            NVL(TO_CHAR(v_average), 'N/A')
        );

        DBMS_OUTPUT.PUT_LINE(
            'Grades: A=' || v_a ||
            ', B=' || v_b ||
            ', C=' || v_c ||
            ', D=' || v_d ||
            ', F=' || v_f
        );

        -- Update department totals.
        v_total_courses := v_total_courses + 1;
        v_total_graded := v_total_graded + v_graded;
        v_total_sum := v_total_sum + v_sum;

        v_total_a := v_total_a + v_a;
        v_total_b := v_total_b + v_b;
        v_total_c := v_total_c + v_c;
        v_total_d := v_total_d + v_d;
        v_total_f := v_total_f + v_f;

    END LOOP;

    -- Close the outer cursor.
    CLOSE c_courses;

    -- Display department totals.
    DBMS_OUTPUT.PUT_LINE('======================================');
    DBMS_OUTPUT.PUT_LINE('          DEPARTMENT TOTAL');
    DBMS_OUTPUT.PUT_LINE('======================================');

    DBMS_OUTPUT.PUT_LINE(
        'Courses: ' || v_total_courses
    );

    DBMS_OUTPUT.PUT_LINE(
        'Number graded: ' || v_total_graded
    );

    IF v_total_graded > 0 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Overall average: ' ||
            ROUND(v_total_sum / v_total_graded, 2)
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Overall average: N/A');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Grades: A=' || v_total_a ||
        ', B=' || v_total_b ||
        ', C=' || v_total_c ||
        ', D=' || v_total_d ||
        ', F=' || v_total_f
    );

    DBMS_OUTPUT.PUT_LINE('======================================');

END pr_course_report;
/


-- =====================================================================
-- TEST 1: RECALCULATE ALL GPAs USING DEFAULT VALUE
-- Default p_min_graded = 1: every Active student with at least one graded course.
-- =====================================================================

SET SERVEROUTPUT ON;

DECLARE
    v_changed NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(
        p_changed => v_changed,
        p_unchanged => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE(
        'GPAs Changed: ' || v_changed
    );

    DBMS_OUTPUT.PUT_LINE(
        'GPAs Unchanged: ' || v_unchanged
    );
END;
/

ROLLBACK;


-- =====================================================================
-- TEST 2: RECALCULATE STUDENTS WITH AT LEAST 3 GRADES
-- =====================================================================

DECLARE
    v_changed NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(
        p_min_graded => 3,
        p_changed => v_changed,
        p_unchanged => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE(
        'GPAs Changed: ' || v_changed
    );

    DBMS_OUTPUT.PUT_LINE(
        'GPAs Unchanged: ' || v_unchanged
    );
END;
/

ROLLBACK;


-- =====================================================================
-- TEST 3: COMPUTER SCIENCE REPORT
-- Positional notation.
-- =====================================================================

BEGIN
    pr_course_report('Computer Science');
END;
/


-- =====================================================================
-- TEST 4: ENGLISH REPORT
-- Named notation.
-- =====================================================================

BEGIN
    pr_course_report(
        p_department => 'English'
    );
END;
/


-- =====================================================================
-- TEST 5: ALL DEPARTMENTS REPORT
-- Default parameter.
-- =====================================================================

BEGIN
    pr_course_report;
END;
/