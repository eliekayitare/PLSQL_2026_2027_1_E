SET SERVEROUTPUT ON;

-- ============================================================
-- ASSIGNMENT 3: CURSORS AND ADVANCED DATA PROCESSING
-- Students: Hornella Murerwa (28229)
--           Buregeya Teta Samuella (28288)
-- Branch: 28229_28288_assignment3
-- Database: XEPDB1 | User: lecturer
-- ============================================================


-- ===========================================
-- TASK A1: High-Performing Students
-- Students: Hornella Murerwa (28229)
--           Buregeya Teta Samuella (28288)
-- ===========================================
-- This query considers only graded enrollments.
-- It calculates each student's graded-course count,
-- average score and highest score.
-- The outer query uses RANK() to rank students
-- by their average score from highest to lowest.

SELECT full_name,
       graded_courses,
       average_score,
       highest_score,
       RANK() OVER (
           ORDER BY average_score DESC
       ) AS average_rank
FROM (
    SELECT s.student_id,
           s.first_name || ' ' || s.last_name AS full_name,
           COUNT(e.enrollment_id) AS graded_courses,
           ROUND(AVG(e.score), 1) AS average_score,
           MAX(e.score) AS highest_score
    FROM students s
    JOIN enrollments e
         ON e.student_id = s.student_id
    WHERE e.score IS NOT NULL
    GROUP BY s.student_id,
             s.first_name,
             s.last_name
    HAVING AVG(e.score) >= 85
)
ORDER BY average_rank, full_name;


-- ===========================================
-- TASK A2: Course Demand Report
-- Students: Hornella Murerwa (28229)
--           Buregeya Teta Samuella (28288)
-- ===========================================
-- This task uses the Chapter 2 approach requested by the lecturer:
-- a numeric FOR loop, SELECT INTO and variables declared with %TYPE.
-- No explicit cursor or cursor FOR loop is used.
--
-- One SELECT is executed for each course_id from 101 to 115.
-- The SELECT also counts the enrollments for that course.
-- CASE assigns the demand label, while IF statements keep
-- totals for each label.

DECLARE
    v_course_code   courses.course_code%TYPE;
    v_credits       courses.credits%TYPE;
    v_max_students  courses.max_students%TYPE;
    v_enrolled      NUMBER;
    v_fill_rate     NUMBER;
    v_demand_label  VARCHAR2(30);

    v_low_count       PLS_INTEGER := 0;
    v_moderate_count  PLS_INTEGER := 0;
    v_high_count      PLS_INTEGER := 0;

BEGIN
    FOR v_course_id IN 101..115 LOOP

        SELECT c.course_code,
               c.credits,
               c.max_students,
               (
                   SELECT COUNT(*)
                   FROM enrollments e
                   WHERE e.course_id = c.course_id
               )
        INTO   v_course_code,
               v_credits,
               v_max_students,
               v_enrolled
        FROM courses c
        WHERE c.course_id = v_course_id;

        IF v_max_students > 0 THEN
            v_fill_rate :=
                ROUND((v_enrolled / v_max_students) * 100, 1);
        ELSE
            v_fill_rate := 0;
        END IF;

        v_demand_label :=
            CASE
                WHEN v_fill_rate < 20 THEN
                    'Low Demand'

                WHEN v_fill_rate < 50 THEN
                    'Moderate Demand'

                ELSE
                    'High Demand'
            END;

        IF v_demand_label = 'Low Demand' THEN
            v_low_count := v_low_count + 1;

        ELSIF v_demand_label = 'Moderate Demand' THEN
            v_moderate_count := v_moderate_count + 1;

        ELSE
            v_high_count := v_high_count + 1;
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            v_course_code ||
            ' | Credits: ' || v_credits ||
            ' | Enrolled: ' || v_enrolled ||
            '/' || v_max_students ||
            ' | Fill Rate: ' ||
            TO_CHAR(v_fill_rate, 'FM990.0') || '%' ||
            ' | ' || v_demand_label
        );

    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        '---------------------------------------------'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Low Demand courses: ' || v_low_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'Moderate Demand courses: ' || v_moderate_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'High Demand courses: ' || v_high_count
    );

END;
/


-- ===========================================
-- TASK B1: SQL%ROWCOUNT and SQL%FOUND
-- Students: Hornella Murerwa (28229)
--           Buregeya Teta Samuella (28288)
-- ===========================================
-- This block updates graded enrollments belonging to courses
-- in the Mathematics department.
-- The course IDs are found using a subquery instead of being hardcoded.
--
-- SQL%FOUND tells whether the most recent DML statement affected
-- at least one row.
-- SQL%ROWCOUNT tells how many rows were affected.
--
-- ROLLBACK restores the original data after the test.
-- COMMIT would permanently save the UPDATE instead.

DECLARE
    v_rows_updated PLS_INTEGER;
BEGIN
    UPDATE enrollments
    SET status = 'Completed'
    WHERE score IS NOT NULL
      AND course_id IN (
          SELECT course_id
          FROM courses
          WHERE department = 'Mathematics'
      );

    -- Save SQL%ROWCOUNT immediately after the UPDATE.
    v_rows_updated := SQL%ROWCOUNT;

    IF SQL%FOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            v_rows_updated ||
            ' enrollment(s) marked as Completed'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'No enrollments updated'
        );
    END IF;

    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE(
        'Changes rolled back'
    );
END;
/


-- ===========================================
-- TASK B2: SQL%NOTFOUND
-- Students: Hornella Murerwa (28229)
--           Buregeya Teta Samuella (28288)
-- ===========================================
-- SQL%NOTFOUND is TRUE when the most recent DELETE affects no rows.
--
-- SQL%ISOPEN always returns FALSE for implicit cursors because
-- Oracle automatically opens, processes and closes the implicit
-- cursor for DML statements.
--
-- ROLLBACK restores the original data after each test.
-- COMMIT would permanently save the DELETE instead.


-- Test 1: an enrollment that does not exist
DECLARE
    v_student_id enrollments.student_id%TYPE := 1050;
    v_course_id  enrollments.course_id%TYPE := 999;
BEGIN
    DELETE FROM enrollments
    WHERE student_id = v_student_id
      AND course_id = v_course_id;

    IF SQL%NOTFOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            'No enrollment found for student ' ||
            v_student_id ||
            ' in course ' ||
            v_course_id
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Enrollment removed');
    END IF;

    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/


-- Test 2: an enrollment that exists
DECLARE
    v_student_id enrollments.student_id%TYPE := 1050;
    v_course_id  enrollments.course_id%TYPE := 105;
BEGIN
    DELETE FROM enrollments
    WHERE student_id = v_student_id
      AND course_id = v_course_id;

    IF SQL%NOTFOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            'No enrollment found for student ' ||
            v_student_id ||
            ' in course ' ||
            v_course_id
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Enrollment removed');
    END IF;

    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/

