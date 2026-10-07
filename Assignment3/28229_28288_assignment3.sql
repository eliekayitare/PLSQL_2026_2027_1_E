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


-- ===========================================
-- TASK C1: Explicit Cursor with OPEN-FETCH-CLOSE
-- Students: Hornella Murerwa (28229)
--           Buregeya Teta Samuella (28288)
-- ===========================================
-- This cursor returns students from the 01-SEP-2024 cohort,
-- ordered from the highest GPA to the lowest.
--
-- One cursor%ROWTYPE record receives each fetched row.
-- The student total and GPA average are calculated while
-- processing the rows inside the loop.
--
-- The cursor is closed normally and also in the EXCEPTION
-- section if an error occurs while it is still open.

DECLARE
    CURSOR c_cohort IS
        SELECT student_id,
               first_name || ' ' || last_name AS full_name,
               email,
               gpa
        FROM students
        WHERE enrollment_date = DATE '2024-09-01'
        ORDER BY gpa DESC;

    v_student       c_cohort%ROWTYPE;

    v_student_count PLS_INTEGER := 0;
    v_gpa_count     PLS_INTEGER := 0;
    v_gpa_total     NUMBER := 0;
    v_average_gpa   NUMBER := 0;

BEGIN
    OPEN c_cohort;

    LOOP
        FETCH c_cohort
        INTO v_student;

        EXIT WHEN c_cohort%NOTFOUND;

        v_student_count := v_student_count + 1;

        -- Add only non-NULL GPA values to the GPA average.
        IF v_student.gpa IS NOT NULL THEN
            v_gpa_total := v_gpa_total + v_student.gpa;
            v_gpa_count := v_gpa_count + 1;
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            v_student_count || '. ' ||
            v_student.full_name ||
            ' (' || v_student.student_id || ')' ||
            ' | ' || v_student.email ||
            ' | GPA ' ||
            NVL(TO_CHAR(v_student.gpa, 'FM0.0'), 'N/A')
        );

    END LOOP;

    IF v_gpa_count > 0 THEN
        v_average_gpa := v_gpa_total / v_gpa_count;
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        '---------------------------------------------'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Total Students: ' || v_student_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'Average GPA: ' ||
        TO_CHAR(v_average_gpa, 'FM0.00')
    );

    CLOSE c_cohort;

EXCEPTION
    WHEN OTHERS THEN

        IF c_cohort%ISOPEN THEN
            CLOSE c_cohort;
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            'Error: ' || SQLERRM
        );
END;
/


-- ===========================================
-- TASK C2: Cursor Attributes
-- Students: Hornella Murerwa (28229)
--           Buregeya Teta Samuella (28288)
-- ===========================================
-- This explicit cursor reads employees from highest salary
-- to lowest salary.
--
-- %ISOPEN is checked before OPEN, after OPEN and after CLOSE.
-- %ROWCOUNT is used both to number each output line and to
-- stop after the top 5 employees.
--
-- %ROWCOUNT after the loop is not the number of employees
-- in the EMPLOYEES table. It is only the number of rows
-- fetched by this cursor. Since the loop stops after 5 rows,
-- the final %ROWCOUNT is 5.
--
-- The cursor is also closed in the EXCEPTION section if an
-- error occurs while it is still open.

DECLARE
    CURSOR c_employees IS
        SELECT employee_id,
               first_name || ' ' || last_name AS full_name,
               department,
               job_title,
               salary
        FROM employees
        ORDER BY salary DESC;

    v_employee c_employees%ROWTYPE;

BEGIN
    -- Cursor has not yet been opened.
    IF c_employees%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE(
            'Before OPEN: cursor is OPEN'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Before OPEN: cursor is CLOSED'
        );
    END IF;

    OPEN c_employees;

    -- Cursor is now open.
    IF c_employees%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE(
            'After OPEN: cursor is OPEN'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'After OPEN: cursor is CLOSED'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        '---------------------------------------------'
    );

    LOOP
        FETCH c_employees
        INTO v_employee;

        EXIT WHEN c_employees%NOTFOUND;

        DBMS_OUTPUT.PUT_LINE(
            c_employees%ROWCOUNT || '. ' ||
            v_employee.full_name ||
            ' (' || v_employee.employee_id || ')' ||
            ' | ' || v_employee.department ||
            ' | ' || v_employee.job_title ||
            ' | RWF ' ||
            TO_CHAR(v_employee.salary, 'FM999,999,990')
        );

        -- Stop after the fifth fetched employee.
        EXIT WHEN c_employees%ROWCOUNT >= 5;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        '---------------------------------------------'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Cursor ROWCOUNT after loop: ' ||
        c_employees%ROWCOUNT
    );

    CLOSE c_employees;

    -- Cursor should now be closed.
    IF c_employees%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE(
            'After CLOSE: cursor is OPEN'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'After CLOSE: cursor is CLOSED'
        );
    END IF;

EXCEPTION
    WHEN OTHERS THEN

        IF c_employees%ISOPEN THEN
            CLOSE c_employees;
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            'Error: ' || SQLERRM
        );
END;
/

-- ===========================================
-- TASK D1: Parameterized Cursor - Course Roster
-- Students: Hornella Murerwa (28229)
--           Buregeya Teta Samuella (28288)
-- ===========================================
-- The parameterized cursor receives a course_id and returns
-- every student enrolled in that course.
--
-- A cursor FOR loop automatically opens, fetches and closes
-- the cursor.
--
-- Scores are ordered from highest to lowest, with NULL
-- (ungraded) scores placed last.
--
-- The student total, graded total and average graded score
-- are calculated while processing the rows.

DECLARE
    CURSOR c_roster (
        p_course_id courses.course_id%TYPE
    ) IS
        SELECT s.first_name || ' ' || s.last_name AS full_name,
               e.score,
               e.grade
        FROM enrollments e
        JOIN students s
             ON s.student_id = e.student_id
        WHERE e.course_id = p_course_id
        ORDER BY e.score DESC NULLS LAST;

    v_total_students PLS_INTEGER;
    v_graded_students PLS_INTEGER;
    v_score_total NUMBER;
    v_average_score NUMBER;

BEGIN

    -- Process only the three courses required by the task.
    FOR course_rec IN (
        SELECT course_id,
               course_code,
               course_name
        FROM courses
        WHERE course_id IN (101, 103, 110)
        ORDER BY course_id
    ) LOOP

        -- Reset counters for each course.
        v_total_students := 0;
        v_graded_students := 0;
        v_score_total := 0;
        v_average_score := 0;

        DBMS_OUTPUT.PUT_LINE(
            '============================================='
        );

        DBMS_OUTPUT.PUT_LINE(
            'Course: ' ||
            course_rec.course_code ||
            ' - ' ||
            course_rec.course_name
        );

        DBMS_OUTPUT.PUT_LINE(
            '============================================='
        );

        -- Parameterized cursor FOR loop.
        FOR student_rec IN c_roster(course_rec.course_id) LOOP

            v_total_students :=
                v_total_students + 1;

            IF student_rec.score IS NULL THEN

                DBMS_OUTPUT.PUT_LINE(
                    v_total_students || '. ' ||
                    student_rec.full_name ||
                    ' | Score: Not graded' ||
                    ' | Grade: ' ||
                    NVL(student_rec.grade, 'N/A')
                );

            ELSE

                v_graded_students :=
                    v_graded_students + 1;

                v_score_total :=
                    v_score_total + student_rec.score;

                DBMS_OUTPUT.PUT_LINE(
                    v_total_students || '. ' ||
                    student_rec.full_name ||
                    ' | Score: ' ||
                    TO_CHAR(student_rec.score, 'FM990.0') ||
                    ' | Grade: ' ||
                    NVL(student_rec.grade, 'N/A')
                );

            END IF;

        END LOOP;

        -- Handle a course with no enrollments.
        IF v_total_students = 0 THEN

            DBMS_OUTPUT.PUT_LINE(
                'No students enrolled'
            );

        ELSE

            IF v_graded_students > 0 THEN

                v_average_score :=
                    v_score_total / v_graded_students;

            END IF;

            DBMS_OUTPUT.PUT_LINE(
                '---------------------------------------------'
            );

            DBMS_OUTPUT.PUT_LINE(
                'Total Students: ' ||
                v_total_students
            );

            DBMS_OUTPUT.PUT_LINE(
                'Graded Students: ' ||
                v_graded_students
            );

            IF v_graded_students > 0 THEN

                DBMS_OUTPUT.PUT_LINE(
                    'Average Graded Score: ' ||
                    TO_CHAR(
                        v_average_score,
                        'FM990.00'
                    )
                );

            ELSE

                DBMS_OUTPUT.PUT_LINE(
                    'Average Graded Score: No graded results'
                );

            END IF;

        END IF;

        DBMS_OUTPUT.PUT_LINE('');

    END LOOP;

END;
/


-- ===========================================
-- TASK D2: Staff Above Their Department Average
-- Students: Hornella Murerwa (28229)
--           Buregeya Teta Samuella (28288)
-- ===========================================
-- The outer cursor FOR loop processes every department.
--
-- For each department, its average salary and staff count
-- are calculated.
--
-- The inner cursor has two parameters:
--   p_department  = department currently being processed
--   p_min_salary  = that department's average salary
--
-- It returns only employees earning more than the average.
-- A running counter keeps the total number of employees
-- listed across all departments.

DECLARE

    -- Parameterized cursor for employees earning
    -- above a supplied salary in a supplied department.
    CURSOR c_above_average (
        p_department employees.department%TYPE,
        p_min_salary employees.salary%TYPE
    ) IS
        SELECT employee_id,
               first_name || ' ' || last_name AS full_name,
               job_title,
               salary
        FROM employees
        WHERE department = p_department
          AND salary > p_min_salary
        ORDER BY salary DESC;

    v_average_salary NUMBER;
    v_staff_count    PLS_INTEGER;

    -- Number listed for the current department.
    v_dept_listed    PLS_INTEGER;

    -- Number listed across all departments.
    v_total_listed   PLS_INTEGER := 0;

BEGIN

    -- Outer cursor FOR loop over every department.
    FOR dept_rec IN (
        SELECT department_name
        FROM departments
        ORDER BY department_name
    ) LOOP

        v_dept_listed := 0;

        -- Calculate staff count and average salary
        -- for the current department.
        SELECT COUNT(*),
               AVG(salary)
        INTO   v_staff_count,
               v_average_salary
        FROM employees
        WHERE department = dept_rec.department_name;

        DBMS_OUTPUT.PUT_LINE(
            '============================================='
        );

        DBMS_OUTPUT.PUT_LINE(
            'Department: ' || dept_rec.department_name
        );

        -- Department has no employees.
        IF v_staff_count = 0 THEN

            DBMS_OUTPUT.PUT_LINE(
                'No staff in this department'
            );

        ELSE

            DBMS_OUTPUT.PUT_LINE(
                'Department Average Salary: RWF ' ||
                TO_CHAR(
                    v_average_salary,
                    'FM999,999,990.00'
                )
            );

            -- Inner parameterized cursor FOR loop.
            FOR emp_rec IN c_above_average(
                dept_rec.department_name,
                v_average_salary
            ) LOOP

                v_dept_listed :=
                    v_dept_listed + 1;

                v_total_listed :=
                    v_total_listed + 1;

                DBMS_OUTPUT.PUT_LINE(
                    v_dept_listed || '. ' ||
                    emp_rec.full_name ||
                    ' (' || emp_rec.employee_id || ')' ||
                    ' | ' || emp_rec.job_title ||
                    ' | Salary: RWF ' ||
                    TO_CHAR(
                        emp_rec.salary,
                        'FM999,999,990'
                    ) ||
                    ' | Above Average By: RWF ' ||
                    TO_CHAR(
                        emp_rec.salary - v_average_salary,
                        'FM999,999,990.00'
                    )
                );

            END LOOP;

            -- The department has staff, but nobody earns
            -- more than its average.
            IF v_dept_listed = 0 THEN

                DBMS_OUTPUT.PUT_LINE(
                    'No employees above the department average'
                );

            END IF;

        END IF;

        DBMS_OUTPUT.PUT_LINE('');

    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        '============================================='
    );

    DBMS_OUTPUT.PUT_LINE(
        'Total Employees Listed: ' ||
        v_total_listed
    );

END;
/


-- ===========================================
-- TASK E1: One Cursor, Three Reports
-- Students: Hornella Murerwa (28229)
--           Buregeya Teta Samuella (28288)
-- ===========================================
-- This task uses one SYS_REFCURSOR variable to produce
-- different reports depending on the value of v_report.
--
-- All three valid reports return the same four values:
--   1. student_id
--   2. full name
--   3. GPA
--   4. enrollment_date
--
-- Because the returned columns are the same, one common
-- FETCH loop can process all three reports.
--
-- During testing, I changed ONLY the value of v_report.
--
-- Test 1:
--     v_report := 'HONOURS';
--     Result: 17 rows returned.
--
-- Test 2:
--     v_report := 'PROBATION';
--     Result: 8 rows returned.
--
-- Test 3:
--     v_report := 'NEW_INTAKE';
--     Result: 12 rows returned.
--
-- Test 4:
--     v_report := 'ALL_STUDENTS';
--     Result: "Unknown report type".
--     The cursor was not opened for this invalid value.
--
-- I left HONOURS as the default value in the final SQL file.
-- To reproduce the other tests, change only v_report and
-- run the same block again.

DECLARE
    -- Cursor variable used for all three valid reports.
    v_cursor SYS_REFCURSOR;

    -- Change only this value when testing.
    -- Tested values:
    -- 'HONOURS'
    -- 'PROBATION'
    -- 'NEW_INTAKE'
    -- 'ALL_STUDENTS'  -- invalid test
    v_report VARCHAR2(20) := 'HONOURS';

    -- Variables used by the common FETCH loop.
    -- %TYPE is used so the variables follow the table datatypes.
    v_student_id      students.student_id%TYPE;

    -- The query returns first_name || ' ' || last_name as one value.
    -- EMAIL%TYPE is used here because it provides a VARCHAR2 variable
    -- large enough to receive the combined full name while still
    -- following the assignment requirement to use %TYPE.
    v_full_name       students.email%TYPE;

    v_gpa             students.gpa%TYPE;
    v_enrollment_date students.enrollment_date%TYPE;

    -- This BOOLEAN helps us know whether a valid report
    -- actually opened the cursor.
    v_cursor_open BOOLEAN := FALSE;

BEGIN

    -- =========================================================
    -- HONOURS REPORT
    -- Students with GPA 3.7 or above.
    -- Highest GPA is shown first.
    -- My test returned 17 rows.
    -- =========================================================
    IF v_report = 'HONOURS' THEN

        OPEN v_cursor FOR
            SELECT student_id,
                   first_name || ' ' || last_name AS full_name,
                   gpa,
                   enrollment_date
            FROM students
            WHERE gpa >= 3.7
            ORDER BY gpa DESC;

        v_cursor_open := TRUE;


    -- =========================================================
    -- PROBATION REPORT
    -- Students with GPA below 3.0.
    -- Lowest GPA is shown first.
    -- My test returned 8 rows.
    -- =========================================================
    ELSIF v_report = 'PROBATION' THEN

        OPEN v_cursor FOR
            SELECT student_id,
                   first_name || ' ' || last_name AS full_name,
                   gpa,
                   enrollment_date
            FROM students
            WHERE gpa < 3.0
            ORDER BY gpa ASC;

        v_cursor_open := TRUE;


    -- =========================================================
    -- NEW INTAKE REPORT
    -- Students enrolled on or after 01-SEP-2024.
    -- Most recent enrollment date is shown first.
    -- My test returned 12 rows.
    -- =========================================================
    ELSIF v_report = 'NEW_INTAKE' THEN

        OPEN v_cursor FOR
            SELECT student_id,
                   first_name || ' ' || last_name AS full_name,
                   gpa,
                   enrollment_date
            FROM students
            WHERE enrollment_date >= DATE '2024-09-01'
            ORDER BY enrollment_date DESC;

        v_cursor_open := TRUE;


    -- =========================================================
    -- INVALID REPORT TYPE
    -- During testing I used 'ALL_STUDENTS'.
    -- The cursor must NOT be opened in this case.
    -- =========================================================
    ELSE

        DBMS_OUTPUT.PUT_LINE(
            'Unknown report type'
        );

    END IF;


    -- =========================================================
    -- COMMON FETCH LOOP
    -- This same loop processes HONOURS, PROBATION and
    -- NEW_INTAKE because all three queries return the
    -- same four columns.
    -- =========================================================
    IF v_cursor_open THEN

        DBMS_OUTPUT.PUT_LINE(
            'Report: ' || v_report
        );

        DBMS_OUTPUT.PUT_LINE(
            '------------------------------------------------------------'
        );

        LOOP
            FETCH v_cursor
            INTO  v_student_id,
                  v_full_name,
                  v_gpa,
                  v_enrollment_date;

            EXIT WHEN v_cursor%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE(
                v_student_id ||
                ' | ' ||
                v_full_name ||
                ' | GPA ' ||
                NVL(
                    TO_CHAR(v_gpa, 'FM0.0'),
                    'N/A'
                ) ||
                ' | ' ||
                TO_CHAR(
                    v_enrollment_date,
                    'DD-MON-YYYY'
                )
            );

        END LOOP;

        DBMS_OUTPUT.PUT_LINE(
            '------------------------------------------------------------'
        );

        -- %ROWCOUNT gives the number of rows fetched
        -- by the current cursor variable.
        DBMS_OUTPUT.PUT_LINE(
            'Rows returned: ' ||
            v_cursor%ROWCOUNT
        );

        CLOSE v_cursor;
        v_cursor_open := FALSE;

    END IF;


EXCEPTION
    WHEN OTHERS THEN

        -- Close the cursor if an error occurs while it is open.
        IF v_cursor_open THEN
            CLOSE v_cursor;
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            'Error: ' || SQLERRM
        );

END;
/


-- ===========================================
-- TASK F1: Score Curve Using FOR UPDATE
-- Students: Hornella Murerwa (28229)
--           Buregeya Teta Samuella (28288)
-- ===========================================
-- This cursor selects graded enrollments for course 101
-- where the score is below 80.
--
-- FOR UPDATE locks the selected rows so another transaction
-- cannot make conflicting changes while this transaction is
-- processing them.
--
-- The row locks are released when the transaction ends with
-- COMMIT or ROLLBACK.
--
-- This assignment requires ROLLBACK so the original lab data
-- is restored after testing.
-- COMMIT would permanently save the curved scores and grades.

DECLARE
    CURSOR c_scores IS
        SELECT student_id,
               score,
               grade
        FROM enrollments
        WHERE course_id = 101
          AND score IS NOT NULL
          AND score < 80
        ORDER BY student_id
        FOR UPDATE OF score, grade;

    v_new_score enrollments.score%TYPE;
    v_new_grade enrollments.grade%TYPE;

    v_curved_count PLS_INTEGER := 0;

BEGIN

    FOR score_rec IN c_scores LOOP

        -- Add 3 points, but never allow the result above 100.
        v_new_score :=
            LEAST(score_rec.score + 3, 100);

        -- Recalculate the new letter grade.
        v_new_grade :=
            CASE
                WHEN v_new_score >= 90 THEN 'A'
                WHEN v_new_score >= 80 THEN 'B'
                WHEN v_new_score >= 70 THEN 'C'
                WHEN v_new_score >= 60 THEN 'D'
                ELSE 'F'
            END;

        UPDATE enrollments
        SET score = v_new_score,
            grade = v_new_grade
        WHERE CURRENT OF c_scores;

        v_curved_count :=
            v_curved_count + 1;

        DBMS_OUTPUT.PUT_LINE(
            'Student ' ||
            score_rec.student_id ||
            ': ' ||
            TO_CHAR(score_rec.score, 'FM990.0') ||
            ' (' ||
            NVL(score_rec.grade, 'N/A') ||
            ') -> ' ||
            TO_CHAR(v_new_score, 'FM990.0') ||
            ' (' ||
            v_new_grade ||
            ')'
        );

    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        '---------------------------------------------'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Enrollments curved: ' ||
        v_curved_count
    );

    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE(
        'Changes rolled back'
    );

EXCEPTION
    WHEN OTHERS THEN

        ROLLBACK;

        DBMS_OUTPUT.PUT_LINE(
            'Error: ' || SQLERRM
        );

        DBMS_OUTPUT.PUT_LINE(
            'Changes rolled back'
        );

END;
/


-- ===========================================
-- TASK G1: Computer Science Course Performance Report
-- Students: Hornella Murerwa (28229)
--           Buregeya Teta Samuella (28288)
-- ===========================================
-- The outer cursor is an explicit cursor over all courses
-- offered by the Computer Science department.
--
-- It is processed manually using OPEN, FETCH,
-- EXIT WHEN %NOTFOUND and CLOSE.
--
-- The inner cursor has one parameter, p_course_id,
-- and is processed with a cursor FOR loop.
--
-- All statistics are calculated while processing the
-- enrollment rows. No separate aggregate query is used.
--
-- Graded student names and scores are temporarily stored
-- so that after calculating the course average, the block
-- can identify students scoring below that average.

DECLARE

    -- =====================================================
    -- OUTER CURSOR
    -- Computer Science courses in course_code order.
    -- =====================================================
    CURSOR c_courses IS
        SELECT course_id,
               course_code,
               course_name,
               instructor,
               max_students
        FROM courses
        WHERE department = 'Computer Science'
        ORDER BY course_code;

    v_course c_courses%ROWTYPE;


    -- =====================================================
    -- INNER PARAMETERIZED CURSOR
    -- Returns all enrollments for one course.
    -- =====================================================
    CURSOR c_enrollments (
        p_course_id courses.course_id%TYPE
    ) IS
        SELECT s.student_id,
               s.first_name || ' ' || s.last_name AS full_name,
               e.score
        FROM enrollments e
        JOIN students s
             ON s.student_id = e.student_id
        WHERE e.course_id = p_course_id
        ORDER BY s.student_id;


    -- =====================================================
    -- Arrays used to remember graded students and scores.
    -- We need them later to identify who scored below
    -- the calculated course average.
    -- =====================================================
    TYPE t_name_table IS TABLE OF VARCHAR2(200)
        INDEX BY PLS_INTEGER;

    TYPE t_score_table IS TABLE OF enrollments.score%TYPE
        INDEX BY PLS_INTEGER;

    v_names  t_name_table;
    v_scores t_score_table;


    -- Current course statistics.
    v_enrolled_count PLS_INTEGER;
    v_graded_count   PLS_INTEGER;
    v_score_total    NUMBER;

    v_min_score enrollments.score%TYPE;
    v_max_score enrollments.score%TYPE;
    v_avg_score NUMBER;

    v_label VARCHAR2(30);

    v_course_below_count PLS_INTEGER;


    -- Final summary variables.
    v_courses_processed    PLS_INTEGER := 0;
    v_total_below_average  PLS_INTEGER := 0;

    v_highest_avg          NUMBER := NULL;
    v_highest_course       VARCHAR2(200) := NULL;

BEGIN

    OPEN c_courses;

    LOOP

        FETCH c_courses
        INTO v_course;

        EXIT WHEN c_courses%NOTFOUND;


        -- Count each Computer Science course processed.
        v_courses_processed :=
            v_courses_processed + 1;


        -- Reset statistics for the current course.
        v_enrolled_count := 0;
        v_graded_count := 0;
        v_score_total := 0;

        v_min_score := NULL;
        v_max_score := NULL;
        v_avg_score := NULL;

        v_course_below_count := 0;

        -- Clear stored students from the previous course.
        v_names.DELETE;
        v_scores.DELETE;


        -- =================================================
        -- INNER CURSOR FOR LOOP
        -- Process every enrollment for this course.
        -- =================================================
        FOR student_rec IN
            c_enrollments(v_course.course_id)
        LOOP

            v_enrolled_count :=
                v_enrolled_count + 1;


            -- Only graded rows are used in score statistics.
            IF student_rec.score IS NOT NULL THEN

                v_graded_count :=
                    v_graded_count + 1;

                v_score_total :=
                    v_score_total +
                    student_rec.score;


                -- Store the student's name and score.
                v_names(v_graded_count) :=
                    student_rec.full_name;

                v_scores(v_graded_count) :=
                    student_rec.score;


                -- Calculate minimum score manually.
                IF v_min_score IS NULL
                   OR student_rec.score < v_min_score THEN

                    v_min_score :=
                        student_rec.score;

                END IF;


                -- Calculate maximum score manually.
                IF v_max_score IS NULL
                   OR student_rec.score > v_max_score THEN

                    v_max_score :=
                        student_rec.score;

                END IF;

            END IF;

        END LOOP;


        -- =================================================
        -- Calculate course average and performance label.
        -- =================================================
        IF v_graded_count > 0 THEN

            v_avg_score :=
                v_score_total /
                v_graded_count;

            v_label :=
                CASE
                    WHEN v_avg_score >= 85 THEN
                        'Strong'

                    WHEN v_avg_score >= 75 THEN
                        'Satisfactory'

                    ELSE
                        'Needs Attention'
                END;

        ELSE

            v_label :=
                'No results yet';

        END IF;


        -- =================================================
        -- Print course report.
        -- =================================================
        DBMS_OUTPUT.PUT_LINE(
            '============================================================'
        );

        DBMS_OUTPUT.PUT_LINE(
            'Course: ' ||
            v_course.course_code ||
            ' - ' ||
            v_course.course_name
        );

        DBMS_OUTPUT.PUT_LINE(
            'Instructor: ' ||
            v_course.instructor
        );

        DBMS_OUTPUT.PUT_LINE(
            'Enrollment: ' ||
            v_enrolled_count ||
            '/' ||
            v_course.max_students
        );

        DBMS_OUTPUT.PUT_LINE(
            'Graded Students: ' ||
            v_graded_count
        );


        IF v_graded_count > 0 THEN

            DBMS_OUTPUT.PUT_LINE(
                'Minimum Score: ' ||
                TO_CHAR(
                    v_min_score,
                    'FM990.0'
                )
            );

            DBMS_OUTPUT.PUT_LINE(
                'Maximum Score: ' ||
                TO_CHAR(
                    v_max_score,
                    'FM990.0'
                )
            );

            DBMS_OUTPUT.PUT_LINE(
                'Average Score: ' ||
                TO_CHAR(
                    v_avg_score,
                    'FM990.00'
                )
            );

        ELSE

            DBMS_OUTPUT.PUT_LINE(
                'Minimum Score: N/A'
            );

            DBMS_OUTPUT.PUT_LINE(
                'Maximum Score: N/A'
            );

            DBMS_OUTPUT.PUT_LINE(
                'Average Score: N/A'
            );

        END IF;


        DBMS_OUTPUT.PUT_LINE(
            'Performance: ' ||
            v_label
        );


        -- =================================================
        -- Find students below this course's average.
        -- =================================================
        DBMS_OUTPUT.PUT_LINE(
            'Students Below Course Average:'
        );


        IF v_graded_count > 0 THEN

            FOR i IN 1..v_graded_count LOOP

                IF v_scores(i) < v_avg_score THEN

                    v_course_below_count :=
                        v_course_below_count + 1;

                    v_total_below_average :=
                        v_total_below_average + 1;

                    DBMS_OUTPUT.PUT_LINE(
                        '  - ' ||
                        v_names(i) ||
                        ' | Score: ' ||
                        TO_CHAR(
                            v_scores(i),
                            'FM990.0'
                        )
                    );

                END IF;

            END LOOP;

        END IF;


        IF v_course_below_count = 0 THEN

            DBMS_OUTPUT.PUT_LINE(
                '  None'
            );

        END IF;


        -- =================================================
        -- Keep the course with the highest average.
        -- Courses without graded results are ignored.
        -- =================================================
        IF v_graded_count > 0 THEN

            IF v_highest_avg IS NULL
               OR v_avg_score > v_highest_avg THEN

                v_highest_avg :=
                    v_avg_score;

                v_highest_course :=
                    v_course.course_code ||
                    ' - ' ||
                    v_course.course_name;

            END IF;

        END IF;


        DBMS_OUTPUT.PUT_LINE('');

    END LOOP;


    CLOSE c_courses;


    -- =====================================================
    -- FINAL SUMMARY
    -- =====================================================
    DBMS_OUTPUT.PUT_LINE(
        '============================================================'
    );

    DBMS_OUTPUT.PUT_LINE(
        'FINAL SUMMARY'
    );

    DBMS_OUTPUT.PUT_LINE(
        '============================================================'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Courses Processed: ' ||
        v_courses_processed
    );


    IF v_highest_course IS NOT NULL THEN

        DBMS_OUTPUT.PUT_LINE(
            'Highest Average Course: ' ||
            v_highest_course ||
            ' | Average: ' ||
            TO_CHAR(
                v_highest_avg,
                'FM990.00'
            )
        );

    ELSE

        DBMS_OUTPUT.PUT_LINE(
            'Highest Average Course: No graded results'
        );

    END IF;


    DBMS_OUTPUT.PUT_LINE(
        'Total Below-Average Students: ' ||
        v_total_below_average
    );


EXCEPTION
    WHEN OTHERS THEN

        -- The lecturer requires every manually opened
        -- explicit cursor to be closed even after an error.
        IF c_courses%ISOPEN THEN
            CLOSE c_courses;
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            'Error: ' || SQLERRM
        );

END;
/

