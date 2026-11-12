
-- ============================================================
-- AUCA REGISTRAR MODULE - PHASE 3
-- FILE: 04_batch_and_reports.sql
-- AUTHOR: Isaro Roxane
-- STUDENT ID: 28762
-- ============================================================

SET SERVEROUTPUT ON;

-- ============================================================
-- PROCEDURE 1: PR_RECALCULATE_ALL_GPAS
--
-- Purpose:
-- Recalculates GPA for active students who have at least
-- the required number of graded courses.
--
-- Parameters:
-- p_min_graded IN NUMBER DEFAULT 1
-- p_changed OUT NUMBER
-- p_unchanged OUT NUMBER
--
-- Returns:
-- Number of students whose GPA changed and did not change.
--
-- Business Rules: R7, R8, R9
-- ============================================================

CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
)
IS
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;

    -- Cursor for active students and their graded course counts.
    CURSOR c_active_students IS
        SELECT
            s.student_id,
            (
                SELECT COUNT(*)
                FROM enrollments e
                WHERE e.student_id = s.student_id
                  AND e.score IS NOT NULL
            ) AS graded_count
        FROM students s
        WHERE s.status = 'Active'
        ORDER BY s.student_id;

BEGIN
    p_changed := 0;
    p_unchanged := 0;

    -- Process active students.
    FOR r_student IN c_active_students LOOP

        -- Only process students with enough graded courses.
        IF r_student.graded_count >= p_min_graded THEN

            pr_recalculate_gpa(
                r_student.student_id,
                v_old_gpa,
                v_new_gpa
            );

            -- Count students whose GPA changed.
            IF NVL(v_old_gpa, -1) <> NVL(v_new_gpa, -1) THEN
                p_changed := p_changed + 1;
            ELSE
                p_unchanged := p_unchanged + 1;
            END IF;

        END IF;

    END LOOP;

END;
/

-- ============================================================
-- PROCEDURE 2: PR_COURSE_REPORT
--
-- Purpose:
-- Displays course information and enrollment performance.
--
-- Parameters:
-- p_department IN VARCHAR2 DEFAULT NULL
--
-- Returns:
-- Course reports and department totals using DBMS_OUTPUT.
--
-- Business Rules: R3, R6, R9
-- ============================================================

CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
)
IS

    -- Outer cursor: courses.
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

    -- Inner parameterized cursor: enrollments for one course.
    CURSOR c_enrollments (p_course_id NUMBER) IS
        SELECT
            score,
            grade
        FROM enrollments
        WHERE course_id = p_course_id
          AND status = 'Active';

    v_course_id courses.course_id%TYPE;
    v_course_code courses.course_code%TYPE;
    v_course_name courses.course_name%TYPE;
    v_instructor courses.instructor%TYPE;
    v_department courses.department%TYPE;

    v_score enrollments.score%TYPE;
    v_grade enrollments.grade%TYPE;

    v_seats_left NUMBER;
    v_active_count NUMBER := 0;
    v_graded_count NUMBER := 0;
    v_score_sum NUMBER := 0;
    v_average NUMBER;

    v_a NUMBER := 0;
    v_b NUMBER := 0;
    v_c NUMBER := 0;
    v_d NUMBER := 0;
    v_f NUMBER := 0;

    -- Department totals.
    v_total_courses NUMBER := 0;
    v_total_active NUMBER := 0;
    v_total_graded NUMBER := 0;
    v_total_score NUMBER := 0;

    v_total_a NUMBER := 0;
    v_total_b NUMBER := 0;
    v_total_c NUMBER := 0;
    v_total_d NUMBER := 0;
    v_total_f NUMBER := 0;

BEGIN

    DBMS_OUTPUT.PUT_LINE('==========================================');
    DBMS_OUTPUT.PUT_LINE('             COURSE REPORT');
    DBMS_OUTPUT.PUT_LINE('==========================================');

    IF p_department IS NULL THEN
        DBMS_OUTPUT.PUT_LINE('Department: ALL DEPARTMENTS');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Department: ' || p_department);
    END IF;

    DBMS_OUTPUT.PUT_LINE('==========================================');

    -- Explicitly open the outer cursor.
    OPEN c_courses;

    LOOP
        FETCH c_courses INTO
            v_course_id,
            v_course_code,
            v_course_name,
            v_instructor,
            v_department;

        EXIT WHEN c_courses%NOTFOUND;

        -- Reset course-level totals.
        v_active_count := 0;
        v_graded_count := 0;
        v_score_sum := 0;
        v_average := NULL;

        v_a := 0;
        v_b := 0;
        v_c := 0;
        v_d := 0;
        v_f := 0;

        v_total_courses := v_total_courses + 1;

        -- Get seats remaining using the required helper function.
        v_seats_left := fn_seats_left(v_course_id);

        DBMS_OUTPUT.PUT_LINE(' ');
        DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_code ||
                             ' - ' || v_course_name);

        DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);

        DBMS_OUTPUT.PUT_LINE('Seats left: ' || v_seats_left);

        -- Explicitly open the inner parameterized cursor.
        OPEN c_enrollments(v_course_id);

        LOOP
            FETCH c_enrollments INTO v_score, v_grade;

            EXIT WHEN c_enrollments%NOTFOUND;

            v_active_count := v_active_count + 1;

            -- Count only enrollments with a recorded score.
            IF v_score IS NOT NULL THEN

                v_graded_count := v_graded_count + 1;
                v_score_sum := v_score_sum + v_score;

            END IF;

            -- Grade distribution.
            -- ELSE handles enrollments without a grade.
            CASE v_grade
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

        -- Close the inner cursor.
        CLOSE c_enrollments;

        -- Calculate average score.
        IF v_graded_count > 0 THEN
            v_average := ROUND(
                v_score_sum / v_graded_count,
                2
            );
        END IF;

        DBMS_OUTPUT.PUT_LINE('Active enrollments: ' ||
                             v_active_count);

        DBMS_OUTPUT.PUT_LINE('Graded enrollments: ' ||
                             v_graded_count);

        DBMS_OUTPUT.PUT_LINE('Average score: ' ||
                             NVL(TO_CHAR(v_average), 'N/A'));

        DBMS_OUTPUT.PUT_LINE(
            'Grades: A=' || v_a ||
            ', B=' || v_b ||
            ', C=' || v_c ||
            ', D=' || v_d ||
            ', F=' || v_f
        );

        -- Add course values to department totals.
        v_total_active := v_total_active + v_active_count;
        v_total_graded := v_total_graded + v_graded_count;
        v_total_score := v_total_score + v_score_sum;

        v_total_a := v_total_a + v_a;
        v_total_b := v_total_b + v_b;
        v_total_c := v_total_c + v_c;
        v_total_d := v_total_d + v_d;
        v_total_f := v_total_f + v_f;

    END LOOP;

    -- Close the outer cursor.
    CLOSE c_courses;

    -- Print department totals.
    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('==========================================');
    DBMS_OUTPUT.PUT_LINE('             DEPARTMENT TOTAL');
    DBMS_OUTPUT.PUT_LINE('==========================================');

    DBMS_OUTPUT.PUT_LINE('Total courses: ' || v_total_courses);

    DBMS_OUTPUT.PUT_LINE('Total active enrollments: ' ||
                         v_total_active);

    DBMS_OUTPUT.PUT_LINE('Total graded enrollments: ' ||
                         v_total_graded);

    IF v_total_graded > 0 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Overall average score: ' ||
            ROUND(v_total_score / v_total_graded, 2)
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Overall average score: N/A');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Total grades: A=' || v_total_a ||
        ', B=' || v_total_b ||
        ', C=' || v_total_c ||
        ', D=' || v_total_d ||
        ', F=' || v_total_f
    );

    DBMS_OUTPUT.PUT_LINE('==========================================');

END;
/

-- ============================================================
-- PHASE 3 TESTS
-- ============================================================

-- Savepoint protects the database from test changes.
SAVEPOINT phase3_tests;


-- ------------------------------------------------------------
-- TEST 1: CHECK PROCEDURE STATUS
-- Expected: Both procedures VALID.
-- ------------------------------------------------------------

SELECT object_name, status
FROM user_objects
WHERE object_type = 'PROCEDURE'
AND object_name IN (
    'PR_RECALCULATE_ALL_GPAS',
    'PR_COURSE_REPORT'
)
ORDER BY object_name;


-- ------------------------------------------------------------
-- TEST 2: RECALCULATE ALL GPAs
-- Default parameter: p_min_graded = 1.
-- ------------------------------------------------------------

DECLARE
    v_changed NUMBER;
    v_unchanged NUMBER;
BEGIN

    pr_recalculate_all_gpas(
        p_changed   => v_changed,
        p_unchanged => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE('GPA RECALCULATION - DEFAULT');

    DBMS_OUTPUT.PUT_LINE('Students changed: ' ||
                         v_changed);

    DBMS_OUTPUT.PUT_LINE('Students unchanged: ' ||
                         v_unchanged);

END;
/


-- ------------------------------------------------------------
-- TEST 3: RECALCULATE GPAs WITH AT LEAST 3 GRADED COURSES
-- Named parameter: p_min_graded => 3.
-- ------------------------------------------------------------

DECLARE
    v_changed NUMBER;
    v_unchanged NUMBER;
BEGIN

    pr_recalculate_all_gpas(
        p_min_graded => 3,
        p_changed   => v_changed,
        p_unchanged => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE('GPA RECALCULATION - MINIMUM 3');

    DBMS_OUTPUT.PUT_LINE('Students changed: ' ||
                         v_changed);

    DBMS_OUTPUT.PUT_LINE('Students unchanged: ' ||
                         v_unchanged);

END;
/


-- ------------------------------------------------------------
-- TEST 4: COURSE REPORT FOR COMPUTER SCIENCE
-- Positional parameter.
-- ------------------------------------------------------------

BEGIN
    pr_course_report('Computer Science');
END;
/


-- ------------------------------------------------------------
-- TEST 5: COURSE REPORT FOR ENGLISH
-- Named parameter.
-- ------------------------------------------------------------

BEGIN
    pr_course_report(
        p_department => 'English'
    );
END;
/


-- ------------------------------------------------------------
-- TEST 6: COURSE REPORT FOR ALL DEPARTMENTS
-- No parameter.
-- ------------------------------------------------------------

BEGIN
    pr_course_report;
END;
/


-- ------------------------------------------------------------
-- TEST 7: FINAL PROCEDURE STATUS CHECK
-- Expected: Both procedures VALID.
-- ------------------------------------------------------------

SELECT object_name, status
FROM user_objects
WHERE object_type = 'PROCEDURE'
AND object_name IN (
    'PR_RECALCULATE_ALL_GPAS',
    'PR_COURSE_REPORT'
)
ORDER BY object_name;


-- ============================================================
-- RESTORE DATABASE STATE AFTER PHASE 3 TESTS
-- ============================================================

ROLLBACK TO phase3_tests;

PROMPT Phase 3 tests completed. Test data changes rolled back.

-- ============================================================
-- END OF PHASE 3
-- ============================================================
