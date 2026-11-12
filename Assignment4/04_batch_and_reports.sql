
-- =========================================================
-- AUCA REGISTRAR MODULE - ASSIGNMENT 4
-- Student Name: Emerance Himbazwe
-- Student ID: 28769
-- Phase 3: Batch Processing and Reports with Cursors
-- =========================================================


-- =========================================================
-- PROCEDURE 3.1: PR_RECALCULATE_ALL_GPAS
-- Purpose : Recalculates GPAs for eligible Active students.
-- Params  :
--   p_min_graded IN NUMBER DEFAULT 1
--   p_changed    OUT NUMBER
--   p_unchanged  OUT NUMBER
-- =========================================================

CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
)
IS
    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;

    CURSOR c_active_students IS
        SELECT
            s.student_id,
            COUNT(e.score) AS graded_count
        FROM students s
        JOIN enrollments e
            ON e.student_id = s.student_id
        WHERE s.status = 'Active'
        GROUP BY s.student_id
        HAVING COUNT(e.score) >= p_min_graded;
BEGIN
    p_changed := 0;
    p_unchanged := 0;

    FOR r_student IN c_active_students
    LOOP
        pr_recalculate_gpa(
            r_student.student_id,
            v_old_gpa,
            v_new_gpa
        );

        IF NVL(v_old_gpa, -1) <> NVL(v_new_gpa, -1) THEN
            p_changed := p_changed + 1;
        ELSE
            p_unchanged := p_unchanged + 1;
        END IF;
    END LOOP;
END;
/


-- =========================================================
-- PROCEDURE 3.2: PR_COURSE_REPORT
-- Purpose : Displays course information and grade reports.
-- Params  :
--   p_department IN VARCHAR2 DEFAULT NULL
-- =========================================================

CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
)
IS
    -- Explicit outer cursor over courses.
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
        ORDER BY department, course_code;

    -- Parameterized inner cursor over each course's enrollments.
    CURSOR c_enrollments (
        p_course_id enrollments.course_id%TYPE
    ) IS
        SELECT score, grade
        FROM enrollments
        WHERE course_id = p_course_id;

    v_course_id courses.course_id%TYPE;
    v_course_code courses.course_code%TYPE;
    v_course_name courses.course_name%TYPE;
    v_instructor courses.instructor%TYPE;
    v_department courses.department%TYPE;

    v_seats_left NUMBER;
    v_graded NUMBER;
    v_score_sum NUMBER;
    v_average NUMBER;

    v_a NUMBER;
    v_b NUMBER;
    v_c NUMBER;
    v_d NUMBER;
    v_f NUMBER;

    v_current_department courses.department%TYPE;
    v_department_courses NUMBER := 0;
    v_department_graded NUMBER := 0;
    v_department_score_sum NUMBER := 0;
    v_department_average NUMBER;

    v_found BOOLEAN := FALSE;
BEGIN
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('             COURSE REPORT');
    DBMS_OUTPUT.PUT_LINE('========================================');

    IF p_department IS NULL THEN
        DBMS_OUTPUT.PUT_LINE('Department: ALL');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Department: ' || p_department);
    END IF;

    OPEN c_courses;

    LOOP
        FETCH c_courses INTO
            v_course_id,
            v_course_code,
            v_course_name,
            v_instructor,
            v_department;

        EXIT WHEN c_courses%NOTFOUND;

        v_found := TRUE;

        -- Print the previous department total when department changes.
        IF v_current_department IS NOT NULL
           AND v_current_department <> v_department THEN

            IF v_department_graded > 0 THEN
                v_department_average :=
                    ROUND(
                        v_department_score_sum / v_department_graded,
                        2
                    );
            ELSE
                v_department_average := NULL;
            END IF;

            DBMS_OUTPUT.PUT_LINE(
                'Department total for ' || v_current_department ||
                ': Courses = ' || v_department_courses ||
                ', Graded = ' || v_department_graded ||
                ', Average = ' ||
                NVL(TO_CHAR(v_department_average), 'N/A')
            );

            v_department_courses := 0;
            v_department_graded := 0;
            v_department_score_sum := 0;
        END IF;

        v_current_department := v_department;
        v_department_courses := v_department_courses + 1;

        -- Reset course totals.
        v_graded := 0;
        v_score_sum := 0;

        v_a := 0;
        v_b := 0;
        v_c := 0;
        v_d := 0;
        v_f := 0;

        -- Use the required helper function.
        v_seats_left := fn_seats_left(v_course_id);

        -- Process each course's enrollments using the inner cursor.
        FOR r_enrollment IN c_enrollments(v_course_id)
        LOOP
            IF r_enrollment.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_score_sum := v_score_sum + r_enrollment.score;

                v_department_graded := v_department_graded + 1;
                v_department_score_sum :=
                    v_department_score_sum + r_enrollment.score;

                -- Grade distribution using CASE inside the inner loop.
                CASE r_enrollment.grade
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
                END CASE;
            END IF;
        END LOOP;

        IF v_graded > 0 THEN
            v_average := ROUND(v_score_sum / v_graded, 2);
        ELSE
            v_average := NULL;
        END IF;

        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
        DBMS_OUTPUT.PUT_LINE(
            'Course: ' || v_course_code || ' - ' || v_course_name
        );
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
        DBMS_OUTPUT.PUT_LINE('Seats left: ' || v_seats_left);
        DBMS_OUTPUT.PUT_LINE('Number graded: ' || v_graded);
        DBMS_OUTPUT.PUT_LINE(
            'Average score: ' || NVL(TO_CHAR(v_average), 'N/A')
        );
        DBMS_OUTPUT.PUT_LINE(
            'Grades: A=' || v_a ||
            ', B=' || v_b ||
            ', C=' || v_c ||
            ', D=' || v_d ||
            ', F=' || v_f
        );
    END LOOP;

    CLOSE c_courses;

    -- Print the final department total.
    IF v_found THEN
        IF v_department_graded > 0 THEN
            v_department_average :=
                ROUND(
                    v_department_score_sum / v_department_graded,
                    2
                );
        ELSE
            v_department_average := NULL;
        END IF;

        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
        DBMS_OUTPUT.PUT_LINE(
            'Department total for ' || v_current_department ||
            ': Courses = ' || v_department_courses ||
            ', Graded = ' || v_department_graded ||
            ', Average = ' ||
            NVL(TO_CHAR(v_department_average), 'N/A')
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('No courses found.');
    END IF;

    DBMS_OUTPUT.PUT_LINE('========================================');
END;
/


-- =========================================================
-- REQUIRED PHASE 3 TEST CALLS
-- =========================================================

SET SERVEROUTPUT ON;

DECLARE
    v_changed NUMBER;
    v_unchanged NUMBER;
BEGIN
    -- Test 3.1: Use the default p_min_graded value.
    SAVEPOINT phase3_test;

    pr_recalculate_all_gpas(
        p_changed => v_changed,
        p_unchanged => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE('GPA recalculation (default):');
    DBMS_OUTPUT.PUT_LINE('Changed: ' || v_changed);
    DBMS_OUTPUT.PUT_LINE('Unchanged: ' || v_unchanged);

    -- Test 3.1: Use named notation with p_min_graded = 3.
    pr_recalculate_all_gpas(
        p_min_graded => 3,
        p_changed => v_changed,
        p_unchanged => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE('GPA recalculation (minimum 3 graded courses):');
    DBMS_OUTPUT.PUT_LINE('Changed: ' || v_changed);
    DBMS_OUTPUT.PUT_LINE('Unchanged: ' || v_unchanged);

    -- Undo GPA updates and log entries caused by these tests.
    ROLLBACK TO phase3_test;

    -- Test 3.2: Positional notation.
    DBMS_OUTPUT.PUT_LINE('COURSE REPORT: COMPUTER SCIENCE');
    pr_course_report('Computer Science');

    -- Test 3.2: Named notation.
    DBMS_OUTPUT.PUT_LINE('COURSE REPORT: ENGLISH');
    pr_course_report(p_department => 'English');

    -- Test 3.2: No argument (all departments).
    DBMS_OUTPUT.PUT_LINE('COURSE REPORT: ALL DEPARTMENTS');
    pr_course_report;
END;
/
