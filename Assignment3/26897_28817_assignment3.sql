SET SERVEROUTPUT ON SIZE UNLIMITED;
SET LINESIZE 200;
SET PAGESIZE 100;

-- ============================================================================
-- Course Code and Name: INSY 8311 – Database Development with PL/SQL
-- Assignment 3: Cursors and Advanced Data Processing (Group Assignment)
-- Student Names: Ineza Daniella (ID: 26897) & Joyeuse Umutoniwase (ID: 28817)
-- File Name: 26897_28817_assignment3.sql
-- Dedicated Branch: 26897_28817_assignment3
-- Database Target: Oracle Database XE (Schema: LECTURER)
-- ============================================================================


-- ============================================================================
-- SECTION A: RECAP OF PREVIOUS CHAPTERS (15 pts)
-- ============================================================================

-- ===========================================
-- TASK A1: Plain SQL Query - High-Achieving Students Ranking
-- Student: Ineza Daniella (ID: 26897) & Joyeuse Umutoniwase (ID: 28817)
-- ===========================================
-- Approach & Logic:
-- 1. Plain SQL query with NO PL/SQL wrapper.
-- 2. Joins STUDENTS and ENROLLMENTS on student_id to access course scores.
-- 3. Filters for graded enrollments using WHERE e.score IS NOT NULL.
-- 4. Computes COUNT(e.score) as graded_courses, ROUND(AVG(e.score), 1) as avg_score,
--    and MAX(e.score) as highest_score grouped by student ID and full name.
-- 5. Restricts output to students with average score >= 85 using the HAVING clause.
-- 6. Adds a rank column using the analytic window function RANK() OVER (ORDER BY AVG(e.score) DESC).
-- 7. Orders the final output by the calculated rank.
-- Result: Returned exactly 28 qualifying students.
-- ===========================================

SELECT 
    s.first_name || ' ' || s.last_name AS full_name,
    COUNT(e.score) AS graded_courses,
    ROUND(AVG(e.score), 1) AS avg_score,
    MAX(e.score) AS highest_score,
    RANK() OVER (ORDER BY AVG(e.score) DESC) AS rank_by_avg
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name
HAVING AVG(e.score) >= 85
ORDER BY rank_by_avg;


-- ===========================================
-- TASK A2: PL/SQL Fundamentals (Numeric FOR Loop without Cursors)
-- Student: Ineza Daniella (ID: 26897) & Joyeuse Umutoniwase (ID: 28817)
-- ===========================================
-- Approach & Logic:
-- 1. Demonstrates Chapter 2 procedural approach using a numeric FOR loop (101 to 115).
-- 2. Uses %TYPE to anchor local variables to the corresponding schema columns.
-- 3. In each iteration, executes a SELECT INTO to retrieve course details and
--    total enrolled students. A LEFT JOIN ensures courses with 0 enrollments return safely.
-- 4. Computes fill rate as (enrolled / max_students) * 100 rounded to 1 decimal place.
-- 5. Classifies demand using a searched CASE statement:
--      - Below 20%: 'Low Demand'
--      - 20% to below 50%: 'Moderate Demand'
--      - 50% or more: 'High Demand'
-- 6. Maintains separate accumulators using IF/ELSIF branching and prints summary counts.
-- Note: As analyzed in the README, this approach triggers 15 separate query executions
-- (context switches), which can be executed far more efficiently with a single cursor.
-- ===========================================

DECLARE
    v_course_code   courses.course_code%TYPE;
    v_credits       courses.credits%TYPE;
    v_max_students  courses.max_students%TYPE;
    v_enrolled      NUMBER;
    v_fill_rate     NUMBER(5,1);
    v_demand_label  VARCHAR2(20);
    v_low_count     NUMBER := 0;
    v_mod_count     NUMBER := 0;
    v_high_count    NUMBER := 0;
BEGIN
    FOR v_course_id IN 101 .. 115 LOOP
        SELECT c.course_code, c.credits, c.max_students, COUNT(e.enrollment_id)
        INTO v_course_code, v_credits, v_max_students, v_enrolled
        FROM courses c
        LEFT JOIN enrollments e ON c.course_id = e.course_id
        WHERE c.course_id = v_course_id
        GROUP BY c.course_code, c.credits, c.max_students;

        v_fill_rate := ROUND((v_enrolled / v_max_students) * 100, 1);

        CASE 
            WHEN v_fill_rate < 20.0 THEN
                v_demand_label := 'Low Demand';
            WHEN v_fill_rate < 50.0 THEN
                v_demand_label := 'Moderate Demand';
            ELSE
                v_demand_label := 'High Demand';
        END CASE;

        IF v_demand_label = 'Low Demand' THEN
            v_low_count := v_low_count + 1;
        ELSIF v_demand_label = 'Moderate Demand' THEN
            v_mod_count := v_mod_count + 1;
        ELSE
            v_high_count := v_high_count + 1;
        END IF;

        DBMS_OUTPUT.PUT_LINE('Course: ' || RPAD(v_course_code, 8) || 
                             ' | Credits: ' || v_credits || 
                             ' | Enrolled: ' || LPAD(v_enrolled, 2) || 
                             '/' || LPAD(v_max_students, 2) || 
                             ' | Fill Rate: ' || LPAD(TO_CHAR(v_fill_rate, 'FM990.0'), 5) || '%' ||
                             ' | Label: ' || v_demand_label);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('----------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Demand Summary:');
    DBMS_OUTPUT.PUT_LINE('Total Low Demand Courses     : ' || v_low_count);
    DBMS_OUTPUT.PUT_LINE('Total Moderate Demand Courses: ' || v_mod_count);
    DBMS_OUTPUT.PUT_LINE('Total High Demand Courses    : ' || v_high_count);
END;
/


-- ============================================================================
-- SECTION B: IMPLICIT CURSORS (10 pts)
-- ============================================================================

-- ===========================================
-- TASK B1: Implicit Cursor Attributes - SQL%ROWCOUNT and SQL%FOUND
-- Student: Ineza Daniella (ID: 26897) & Joyeuse Umutoniwase (ID: 28817)
-- ===========================================
-- Approach & Logic:
-- 1. Executes a single UPDATE statement modifying the status of all graded enrollments
--    (score IS NOT NULL) belonging to the Mathematics department.
-- 2. Mathematics courses are dynamically identified via a subquery on COURSES.department.
-- 3. Immediately evaluates SQL%FOUND:
--      - If TRUE, prints the exact count updated using SQL%ROWCOUNT (8 enrollments).
--      - If FALSE, prints 'No enrollments updated'.
-- 4. Concludes with ROLLBACK to leave the database in its pristine initial state.
--
-- Transaction Mechanics Comment:
-- If COMMIT had been executed instead of ROLLBACK, the status of these 8 enrollment
-- records in courses MATH101 and MATH201 would have been permanently saved as 'Completed'
-- in the database. ROLLBACK undoes the transaction so future lab exercises remain unaffected.
-- ===========================================

BEGIN
    UPDATE enrollments
    SET status = 'Completed'
    WHERE score IS NOT NULL
      AND course_id IN (
          SELECT course_id
          FROM courses
          WHERE department = 'Mathematics'
      );

    IF SQL%FOUND THEN
        DBMS_OUTPUT.PUT_LINE(SQL%ROWCOUNT || ' enrollment(s) marked as Completed');
    ELSE
        DBMS_OUTPUT.PUT_LINE('No enrollments updated');
    END IF;

    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/


-- ===========================================
-- TASK B2: Implicit Cursor Attributes - SQL%NOTFOUND
-- Student: Ineza Daniella (ID: 26897) & Joyeuse Umutoniwase (ID: 28817)
-- ===========================================
-- Approach & Logic:
-- 1. Declares variables v_student_id and v_course_id with %TYPE.
-- 2. Executes a DELETE from ENROLLMENTS matching both variables.
-- 3. Evaluates SQL%NOTFOUND:
--      - If TRUE, prints 'No enrollment found for student X in course Y'.
--      - If FALSE, prints 'Enrollment removed'.
-- 4. Rolls back changes at the end of each run.
-- 5. Run 1 tests student 1050 in course 999 (non-existent -> triggers SQL%NOTFOUND).
-- 6. Run 2 tests student 1050 in course 105 (existing -> successfully deleted and rolled back).
--
-- Technical Explanation Comment (SQL%ISOPEN):
-- Why does SQL%ISOPEN always return FALSE?
-- In Oracle PL/SQL, implicit cursors are managed entirely by the SQL engine. The database
-- opens the implicit cursor automatically when executing an SQL DML statement (INSERT,
-- UPDATE, DELETE) or SELECT INTO, executes it, and automatically closes the cursor before
-- returning control back to the PL/SQL procedural runtime. Consequently, by the time PL/SQL
-- executes the next instruction to inspect SQL%ISOPEN, the underlying cursor is already
-- closed. Therefore, SQL%ISOPEN is guaranteed to evaluate to FALSE at all times.
-- ===========================================

-- Run 1: Student 1050 in Course 999 (Non-existent course)
DECLARE
    v_student_id enrollments.student_id%TYPE := 1050;
    v_course_id  enrollments.course_id%TYPE := 999;
BEGIN
    DELETE FROM enrollments
    WHERE student_id = v_student_id
      AND course_id = v_course_id;

    IF SQL%NOTFOUND THEN
        DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id || ' in course ' || v_course_id);
    ELSE
        DBMS_OUTPUT.PUT_LINE('Enrollment removed');
    END IF;

    ROLLBACK;
    -- Note: COMMIT would have made no difference here since 0 rows were affected.
END;
/

-- Run 2: Student 1050 in Course 105 (Existing enrollment)
DECLARE
    v_student_id enrollments.student_id%TYPE := 1050;
    v_course_id  enrollments.course_id%TYPE := 105;
BEGIN
    DELETE FROM enrollments
    WHERE student_id = v_student_id
      AND course_id = v_course_id;

    IF SQL%NOTFOUND THEN
        DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id || ' in course ' || v_course_id);
    ELSE
        DBMS_OUTPUT.PUT_LINE('Enrollment removed');
    END IF;

    ROLLBACK;
    -- Note: If COMMIT were used, student 1050's enrollment in course 105 would be permanently deleted.
    -- ROLLBACK restores the record to maintain database consistency.
END;
/


-- ============================================================================
-- SECTION C: EXPLICIT CURSORS AND CURSOR ATTRIBUTES (20 pts)
-- ============================================================================

-- ===========================================
-- TASK C1: Explicit Cursor with OPEN, FETCH, CLOSE and %ROWTYPE
-- Student: Ineza Daniella (ID: 26897) & Joyeuse Umutoniwase (ID: 28817)
-- ===========================================
-- Approach & Logic:
-- 1. Declares explicit cursor c_cohort selecting student_id, full name, email,
--    and GPA for students enrolled on DATE '2024-09-01', ordered by GPA DESC.
-- 2. Uses c_cohort%ROWTYPE to define a record variable holding the retrieved row.
-- 3. Opens the cursor, uses a basic LOOP with FETCH and EXIT WHEN %NOTFOUND.
-- 4. Computes total students and cohort average GPA procedurally inside the loop
--    (summing GPA and dividing by count; does NOT use the SQL AVG function).
-- 5. Formats output as: "[count]. [Full Name] ([student_id]) | [email] | GPA [x.x]".
-- 6. Closes the cursor after the loop.
-- 7. Includes an EXCEPTION block ensuring the cursor is safely closed if an unexpected
--    runtime error occurs while the cursor is open.
-- ===========================================

DECLARE
    CURSOR c_cohort IS
        SELECT student_id,
               first_name || ' ' || last_name AS full_name,
               email,
               gpa
        FROM students
        WHERE enrollment_date = DATE '2024-09-01'
        ORDER BY gpa DESC;

    v_rec       c_cohort%ROWTYPE;
    v_count     NUMBER := 0;
    v_sum_gpa   NUMBER := 0;
    v_avg_gpa   NUMBER := 0;
BEGIN
    OPEN c_cohort;
    LOOP
        FETCH c_cohort INTO v_rec;
        EXIT WHEN c_cohort%NOTFOUND;

        v_count := v_count + 1;
        v_sum_gpa := v_sum_gpa + v_rec.gpa;

        DBMS_OUTPUT.PUT_LINE(v_count || '. ' || v_rec.full_name || 
                             ' (' || v_rec.student_id || ') | ' || 
                             v_rec.email || ' | GPA ' || 
                             TO_CHAR(v_rec.gpa, 'FM9.0'));
    END LOOP;
    CLOSE c_cohort;

    IF v_count > 0 THEN
        v_avg_gpa := ROUND(v_sum_gpa / v_count, 2);
    END IF;

    DBMS_OUTPUT.PUT_LINE('--------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Total Students: ' || v_count);
    DBMS_OUTPUT.PUT_LINE('Cohort Average GPA: ' || TO_CHAR(v_avg_gpa, 'FM9.00'));

EXCEPTION
    WHEN OTHERS THEN
        IF c_cohort%ISOPEN THEN
            CLOSE c_cohort;
        END IF;
        RAISE;
END;
/


-- ===========================================
-- TASK C2: Explicit Cursor Attributes Lifecycle (%ISOPEN, %ROWCOUNT)
-- Student: Ineza Daniella (ID: 26897) & Joyeuse Umutoniwase (ID: 28817)
-- ===========================================
-- Approach & Logic:
-- 1. Declares explicit cursor c_emp returning employees ordered by salary DESC.
-- 2. Tests %ISOPEN before opening (evaluates to FALSE).
-- 3. Opens the cursor and tests %ISOPEN again (evaluates to TRUE).
-- 4. In a basic LOOP, fetches rows and uses c_emp%ROWCOUNT both to display the rank
--    number and to exit the loop once exactly 5 rows have been fetched.
-- 5. Prints the value of c_emp%ROWCOUNT immediately after the loop (displays 5).
-- 6. Closes the cursor and tests %ISOPEN a third time (evaluates to FALSE).
-- 7. Implements exception handling to guarantee closure of the cursor on error.
--
-- Technical Explanation Comment (%ROWCOUNT Behavior):
-- Why is %ROWCOUNT after the loop not the total number of employees in the table?
-- In Oracle PL/SQL, %ROWCOUNT on an explicit cursor tracks the cumulative number of rows
-- fetched so far into the active PL/SQL private work area by FETCH statements. It does NOT
-- reflect the total number of rows matching the query in the underlying table. Because the
-- loop deliberately stopped fetching after row 5 (EXIT WHEN c_emp%ROWCOUNT = 5), exactly
-- 5 rows were retrieved, so %ROWCOUNT returned 5. To reflect the total table row count (40),
-- the program would have had to continue fetching rows until %NOTFOUND evaluated to TRUE.
-- ===========================================

DECLARE
    CURSOR c_emp IS
        SELECT employee_id, first_name || ' ' || last_name AS full_name, job_title, salary
        FROM employees
        ORDER BY salary DESC;

    v_emp_rec c_emp%ROWTYPE;
BEGIN
    -- State 1: Before OPEN
    DBMS_OUTPUT.PUT_LINE('1. Cursor state before OPEN: ' || 
                         CASE WHEN c_emp%ISOPEN THEN 'OPEN (TRUE)' ELSE 'CLOSED (FALSE)' END);

    OPEN c_emp;

    -- State 2: After OPEN
    DBMS_OUTPUT.PUT_LINE('2. Cursor state after OPEN: ' || 
                         CASE WHEN c_emp%ISOPEN THEN 'OPEN (TRUE)' ELSE 'CLOSED (FALSE)' END);

    DBMS_OUTPUT.PUT_LINE('--- Top 5 Earners ---');
    LOOP
        FETCH c_emp INTO v_emp_rec;
        EXIT WHEN c_emp%NOTFOUND;

        DBMS_OUTPUT.PUT_LINE(c_emp%ROWCOUNT || '. ' || v_emp_rec.full_name || 
                             ' | ' || v_emp_rec.job_title || 
                             ' | Salary: $' || TO_CHAR(v_emp_rec.salary, 'FM999,990.00'));

        EXIT WHEN c_emp%ROWCOUNT = 5;
    END LOOP;

    -- ROWCOUNT value after loop termination
    DBMS_OUTPUT.PUT_LINE('3. Value of %ROWCOUNT after loop: ' || c_emp%ROWCOUNT);

    CLOSE c_emp;

    -- State 3: After CLOSE
    DBMS_OUTPUT.PUT_LINE('4. Cursor state after CLOSE: ' || 
                         CASE WHEN c_emp%ISOPEN THEN 'OPEN (TRUE)' ELSE 'CLOSED (FALSE)' END);

EXCEPTION
    WHEN OTHERS THEN
        IF c_emp%ISOPEN THEN
            CLOSE c_emp;
        END IF;
        RAISE;
END;
/


-- ============================================================================
-- SECTION D: CURSOR FOR LOOPS AND CURSORS WITH PARAMETERS (20 pts)
-- ============================================================================

-- ===========================================
-- TASK D1: Parameterized Cursor with Cursor FOR Loop - Course Roster
-- Student: Ineza Daniella (ID: 26897) & Joyeuse Umutoniwase (ID: 28817)
-- ===========================================
-- Approach & Logic:
-- 1. Declares cursor c_roster parameterized with p_course_id.
-- 2. Retrieves student full name, score, and grade from ENROLLMENTS joined with STUDENTS.
-- 3. Orders results by score DESC with NULLS LAST (ensuring ungraded students appear at the end).
-- 4. Iterates across courses 101, 103, and 110 using a course array.
-- 5. For each course, looks up the course title and executes a cursor FOR loop.
-- 6. Inside the loop, displays score or 'Not graded' when NULL, and computes
--    the count of students, count of graded students, and average graded score.
-- 7. If no students are enrolled, outputs 'No students enrolled'.
-- 8. The cursor FOR loop handles OPEN, FETCH, and CLOSE automatically.
-- ===========================================

DECLARE
    CURSOR c_roster (p_course_id courses.course_id%TYPE) IS
        SELECT s.first_name || ' ' || s.last_name AS full_name,
               e.score,
               e.grade
        FROM enrollments e
        JOIN students s ON e.student_id = s.student_id
        WHERE e.course_id = p_course_id
        ORDER BY e.score DESC NULLS LAST;

    TYPE t_course_arr IS VARRAY(3) OF courses.course_id%TYPE;
    v_courses          t_course_arr := t_course_arr(101, 103, 110);
    v_course_id        courses.course_id%TYPE;
    v_course_name      courses.course_name%TYPE;
    v_total_students   NUMBER;
    v_graded_students  NUMBER;
    v_sum_score        NUMBER;
BEGIN
    FOR i IN 1 .. v_courses.COUNT LOOP
        v_course_id := v_courses(i);

        SELECT course_name
        INTO v_course_name
        FROM courses
        WHERE course_id = v_course_id;

        DBMS_OUTPUT.PUT_LINE('====================================================');
        DBMS_OUTPUT.PUT_LINE('COURSE ROSTER: ' || v_course_name || ' (ID: ' || v_course_id || ')');
        DBMS_OUTPUT.PUT_LINE('====================================================');

        v_total_students := 0;
        v_graded_students := 0;
        v_sum_score := 0;

        FOR rec IN c_roster(v_course_id) LOOP
            v_total_students := v_total_students + 1;

            IF rec.score IS NOT NULL THEN
                v_graded_students := v_graded_students + 1;
                v_sum_score := v_sum_score + rec.score;
                DBMS_OUTPUT.PUT_LINE('  ' || RPAD(rec.full_name, 22) || 
                                     ' | Score: ' || LPAD(TO_CHAR(rec.score, 'FM990.0'), 5) || 
                                     ' | Grade: ' || rec.grade);
            ELSE
                DBMS_OUTPUT.PUT_LINE('  ' || RPAD(rec.full_name, 22) || 
                                     ' | Score: Not graded | Grade: ' || NVL(rec.grade, 'None'));
            END IF;
        END LOOP;

        IF v_total_students = 0 THEN
            DBMS_OUTPUT.PUT_LINE('  No students enrolled');
        ELSE
            DBMS_OUTPUT.PUT_LINE('----------------------------------------------------');
            DBMS_OUTPUT.PUT_LINE('  Enrolled Students : ' || v_total_students);
            DBMS_OUTPUT.PUT_LINE('  Graded Students   : ' || v_graded_students);
            IF v_graded_students > 0 THEN
                DBMS_OUTPUT.PUT_LINE('  Average Score     : ' || 
                                     TO_CHAR(ROUND(v_sum_score / v_graded_students, 2), 'FM990.00'));
            ELSE
                DBMS_OUTPUT.PUT_LINE('  Average Score     : N/A');
            END IF;
        END IF;
        DBMS_OUTPUT.NEW_LINE;
    END LOOP;
END;
/


-- ===========================================
-- TASK D2: Nested Cursor FOR Loops with Two Parameters - Staff Above Dept Average
-- Student: Ineza Daniella (ID: 26897) & Joyeuse Umutoniwase (ID: 28817)
-- ===========================================
-- Approach & Logic:
-- 1. Outer cursor FOR loop iterates through all records in DEPARTMENTS.
-- 2. For each department, computes its average salary and staff count from EMPLOYEES.
-- 3. If a department has no staff (e.g., English), outputs 'No staff in this department'.
-- 4. Otherwise, invokes an inner parameterized cursor c_above_avg with two arguments:
--      - p_department (department name)
--      - p_min_salary (the department's calculated average salary)
-- 5. Inner cursor FOR loop iterates over staff earning strictly more than p_min_salary.
-- 6. Computes how far each employee's salary exceeds the department average (salary - average).
-- 7. Tracks the total count of above-average employees across all departments (22 employees).
-- ===========================================

DECLARE
    CURSOR c_dept IS
        SELECT department_name
        FROM departments
        ORDER BY department_name;

    CURSOR c_above_avg (
        p_department employees.department%TYPE,
        p_min_salary NUMBER
    ) IS
        SELECT first_name || ' ' || last_name AS full_name,
               job_title,
               salary
        FROM employees
        WHERE department = p_department
          AND salary > p_min_salary
        ORDER BY salary DESC;

    v_avg_salary        NUMBER;
    v_dept_emp_count    NUMBER;
    v_diff              NUMBER;
    v_above_count_dept  NUMBER;
    v_total_above_count NUMBER := 0;
BEGIN
    FOR d IN c_dept LOOP
        SELECT COUNT(*), NVL(AVG(salary), 0)
        INTO v_dept_emp_count, v_avg_salary
        FROM employees
        WHERE department = d.department_name;

        DBMS_OUTPUT.PUT_LINE('====================================================');
        DBMS_OUTPUT.PUT_LINE('Department: ' || d.department_name);

        IF v_dept_emp_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('  No staff in this department');
        ELSE
            DBMS_OUTPUT.PUT_LINE('  Department Average Salary: $' || TO_CHAR(ROUND(v_avg_salary, 2), 'FM999,990.00'));
            DBMS_OUTPUT.PUT_LINE('  Staff Earning Above Average:');
            
            v_above_count_dept := 0;
            FOR emp IN c_above_avg(d.department_name, v_avg_salary) LOOP
                v_above_count_dept := v_above_count_dept + 1;
                v_total_above_count := v_total_above_count + 1;
                v_diff := emp.salary - v_avg_salary;

                DBMS_OUTPUT.PUT_LINE('    * ' || RPAD(emp.full_name, 18) || 
                                     ' | ' || RPAD(emp.job_title, 22) || 
                                     ' | Salary: $' || LPAD(TO_CHAR(emp.salary, 'FM999,990.00'), 10) || 
                                     ' | Above Avg: +$' || LPAD(TO_CHAR(ROUND(v_diff, 2), 'FM999,990.00'), 10));
            END LOOP;

            IF v_above_count_dept = 0 THEN
                DBMS_OUTPUT.PUT_LINE('    (None earning above average)');
            END IF;
        END IF;
        DBMS_OUTPUT.NEW_LINE;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('----------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Total employees listed across all departments: ' || v_total_above_count);
END;
/


-- ============================================================================
-- SECTION E: CURSOR VARIABLES (REF CURSORS) (10 pts)
-- ============================================================================

-- ===========================================
-- TASK E1: Dynamic SYS_REFCURSOR - One Cursor, Three Reports
-- Student: Ineza Daniella (ID: 26897) & Joyeuse Umutoniwase (ID: 28817)
-- ===========================================
-- Approach & Logic:
-- 1. Declares a cursor variable rc_students of type SYS_REFCURSOR.
-- 2. Uses conditional IF/ELSIF branching on v_report to associate rc_students with
--    three distinct SQL queries, all sharing identical column signatures:
--    (student_id, full name, GPA, enrollment_date):
--      - 'HONOURS'   : GPA >= 3.7, ordered by GPA DESC (17 rows).
--      - 'PROBATION' : GPA < 3.0, ordered by GPA ASC (8 rows).
--      - 'NEW_INTAKE': enrollment_date >= DATE '2024-09-01', ordered by date DESC (12 rows).
--      - Else        : Outputs 'Unknown report type' without opening the cursor.
-- 3. Processes active reports through ONE common FETCH loop.
-- 4. Displays rc_students%ROWCOUNT after the loop and cleanly closes the cursor.
-- 5. Implements exception handling to close rc_students if open on failure.
-- Note: Executed and verified for all 4 test cases ('HONOURS', 'PROBATION', 'NEW_INTAKE', 'INVALID').
-- ===========================================

-- Test Case 1: HONOURS
DECLARE
    rc_students      SYS_REFCURSOR;
    v_report         VARCHAR2(30) := 'HONOURS';
    v_student_id     students.student_id%TYPE;
    v_full_name      VARCHAR2(101);
    v_gpa            students.gpa%TYPE;
    v_enroll_date    students.enrollment_date%TYPE;
BEGIN
    IF v_report = 'HONOURS' THEN
        OPEN rc_students FOR
            SELECT student_id, first_name || ' ' || last_name AS full_name, gpa, enrollment_date
            FROM students
            WHERE gpa >= 3.7
            ORDER BY gpa DESC;
    ELSIF v_report = 'PROBATION' THEN
        OPEN rc_students FOR
            SELECT student_id, first_name || ' ' || last_name AS full_name, gpa, enrollment_date
            FROM students
            WHERE gpa < 3.0
            ORDER BY gpa ASC;
    ELSIF v_report = 'NEW_INTAKE' THEN
        OPEN rc_students FOR
            SELECT student_id, first_name || ' ' || last_name AS full_name, gpa, enrollment_date
            FROM students
            WHERE enrollment_date >= DATE '2024-09-01'
            ORDER BY enrollment_date DESC, student_id ASC;
    ELSE
        DBMS_OUTPUT.PUT_LINE('Unknown report type: ' || v_report);
    END IF;

    IF rc_students%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('=== Report: ' || v_report || ' ===');
        LOOP
            FETCH rc_students INTO v_student_id, v_full_name, v_gpa, v_enroll_date;
            EXIT WHEN rc_students%NOTFOUND;
            DBMS_OUTPUT.PUT_LINE(RPAD(v_student_id, 6) || ' | ' || 
                                 RPAD(v_full_name, 20) || ' | GPA: ' || 
                                 TO_CHAR(v_gpa, 'FM9.00') || ' | Enrolled: ' || 
                                 TO_CHAR(v_enroll_date, 'YYYY-MM-DD'));
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('Total Rows Fetched (%ROWCOUNT): ' || rc_students%ROWCOUNT);
        CLOSE rc_students;
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        IF rc_students%ISOPEN THEN
            CLOSE rc_students;
        END IF;
        RAISE;
END;
/

-- Test Case 2: PROBATION
DECLARE
    rc_students      SYS_REFCURSOR;
    v_report         VARCHAR2(30) := 'PROBATION';
    v_student_id     students.student_id%TYPE;
    v_full_name      VARCHAR2(101);
    v_gpa            students.gpa%TYPE;
    v_enroll_date    students.enrollment_date%TYPE;
BEGIN
    IF v_report = 'HONOURS' THEN
        OPEN rc_students FOR
            SELECT student_id, first_name || ' ' || last_name AS full_name, gpa, enrollment_date
            FROM students
            WHERE gpa >= 3.7
            ORDER BY gpa DESC;
    ELSIF v_report = 'PROBATION' THEN
        OPEN rc_students FOR
            SELECT student_id, first_name || ' ' || last_name AS full_name, gpa, enrollment_date
            FROM students
            WHERE gpa < 3.0
            ORDER BY gpa ASC;
    ELSIF v_report = 'NEW_INTAKE' THEN
        OPEN rc_students FOR
            SELECT student_id, first_name || ' ' || last_name AS full_name, gpa, enrollment_date
            FROM students
            WHERE enrollment_date >= DATE '2024-09-01'
            ORDER BY enrollment_date DESC, student_id ASC;
    ELSE
        DBMS_OUTPUT.PUT_LINE('Unknown report type: ' || v_report);
    END IF;

    IF rc_students%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('=== Report: ' || v_report || ' ===');
        LOOP
            FETCH rc_students INTO v_student_id, v_full_name, v_gpa, v_enroll_date;
            EXIT WHEN rc_students%NOTFOUND;
            DBMS_OUTPUT.PUT_LINE(RPAD(v_student_id, 6) || ' | ' || 
                                 RPAD(v_full_name, 20) || ' | GPA: ' || 
                                 TO_CHAR(v_gpa, 'FM9.00') || ' | Enrolled: ' || 
                                 TO_CHAR(v_enroll_date, 'YYYY-MM-DD'));
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('Total Rows Fetched (%ROWCOUNT): ' || rc_students%ROWCOUNT);
        CLOSE rc_students;
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        IF rc_students%ISOPEN THEN
            CLOSE rc_students;
        END IF;
        RAISE;
END;
/

-- Test Case 3: NEW_INTAKE
DECLARE
    rc_students      SYS_REFCURSOR;
    v_report         VARCHAR2(30) := 'NEW_INTAKE';
    v_student_id     students.student_id%TYPE;
    v_full_name      VARCHAR2(101);
    v_gpa            students.gpa%TYPE;
    v_enroll_date    students.enrollment_date%TYPE;
BEGIN
    IF v_report = 'HONOURS' THEN
        OPEN rc_students FOR
            SELECT student_id, first_name || ' ' || last_name AS full_name, gpa, enrollment_date
            FROM students
            WHERE gpa >= 3.7
            ORDER BY gpa DESC;
    ELSIF v_report = 'PROBATION' THEN
        OPEN rc_students FOR
            SELECT student_id, first_name || ' ' || last_name AS full_name, gpa, enrollment_date
            FROM students
            WHERE gpa < 3.0
            ORDER BY gpa ASC;
    ELSIF v_report = 'NEW_INTAKE' THEN
        OPEN rc_students FOR
            SELECT student_id, first_name || ' ' || last_name AS full_name, gpa, enrollment_date
            FROM students
            WHERE enrollment_date >= DATE '2024-09-01'
            ORDER BY enrollment_date DESC, student_id ASC;
    ELSE
        DBMS_OUTPUT.PUT_LINE('Unknown report type: ' || v_report);
    END IF;

    IF rc_students%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('=== Report: ' || v_report || ' ===');
        LOOP
            FETCH rc_students INTO v_student_id, v_full_name, v_gpa, v_enroll_date;
            EXIT WHEN rc_students%NOTFOUND;
            DBMS_OUTPUT.PUT_LINE(RPAD(v_student_id, 6) || ' | ' || 
                                 RPAD(v_full_name, 20) || ' | GPA: ' || 
                                 TO_CHAR(v_gpa, 'FM9.00') || ' | Enrolled: ' || 
                                 TO_CHAR(v_enroll_date, 'YYYY-MM-DD'));
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('Total Rows Fetched (%ROWCOUNT): ' || rc_students%ROWCOUNT);
        CLOSE rc_students;
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        IF rc_students%ISOPEN THEN
            CLOSE rc_students;
        END IF;
        RAISE;
END;
/

-- Test Case 4: Any Other Value (Invalid Case)
DECLARE
    rc_students      SYS_REFCURSOR;
    v_report         VARCHAR2(30) := 'SPECIAL_SCHOLARSHIP';
    v_student_id     students.student_id%TYPE;
    v_full_name      VARCHAR2(101);
    v_gpa            students.gpa%TYPE;
    v_enroll_date    students.enrollment_date%TYPE;
BEGIN
    IF v_report = 'HONOURS' THEN
        OPEN rc_students FOR
            SELECT student_id, first_name || ' ' || last_name AS full_name, gpa, enrollment_date
            FROM students
            WHERE gpa >= 3.7
            ORDER BY gpa DESC;
    ELSIF v_report = 'PROBATION' THEN
        OPEN rc_students FOR
            SELECT student_id, first_name || ' ' || last_name AS full_name, gpa, enrollment_date
            FROM students
            WHERE gpa < 3.0
            ORDER BY gpa ASC;
    ELSIF v_report = 'NEW_INTAKE' THEN
        OPEN rc_students FOR
            SELECT student_id, first_name || ' ' || last_name AS full_name, gpa, enrollment_date
            FROM students
            WHERE enrollment_date >= DATE '2024-09-01'
            ORDER BY enrollment_date DESC, student_id ASC;
    ELSE
        DBMS_OUTPUT.PUT_LINE('Unknown report type: ' || v_report);
    END IF;

    IF rc_students%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('=== Report: ' || v_report || ' ===');
        LOOP
            FETCH rc_students INTO v_student_id, v_full_name, v_gpa, v_enroll_date;
            EXIT WHEN rc_students%NOTFOUND;
            DBMS_OUTPUT.PUT_LINE(RPAD(v_student_id, 6) || ' | ' || 
                                 RPAD(v_full_name, 20) || ' | GPA: ' || 
                                 TO_CHAR(v_gpa, 'FM9.00') || ' | Enrolled: ' || 
                                 TO_CHAR(v_enroll_date, 'YYYY-MM-DD'));
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('Total Rows Fetched (%ROWCOUNT): ' || rc_students%ROWCOUNT);
        CLOSE rc_students;
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        IF rc_students%ISOPEN THEN
            CLOSE rc_students;
        END IF;
        RAISE;
END;
/


-- ============================================================================
-- SECTION F: FOR UPDATE AND WHERE CURRENT OF (10 pts)
-- ============================================================================

-- ===========================================
-- TASK F1: Course 101 Score Curve with FOR UPDATE and WHERE CURRENT OF
-- Student: Ineza Daniella (ID: 26897) & Joyeuse Umutoniwase (ID: 28817)
-- ===========================================
-- Approach & Logic:
-- 1. Declares explicit cursor c_curve selecting graded enrollments in course 101
--    with score < 80, using FOR UPDATE OF score, grade.
-- 2. Uses a cursor FOR loop to iterate through qualifying rows.
-- 3. Adds 3 bonus points capped at 100 via LEAST(rec.score + 3, 100).
-- 4. Re-evaluates letter grade using the Assignment 2 scale:
--      - 90+: 'A', 80-89.99: 'B', 70-79.99: 'C', 60-69.99: 'D', Below 60: 'F'.
-- 5. Performs targeted positioned update via UPDATE enrollments ... WHERE CURRENT OF c_curve.
-- 6. Prints each change: "Student [id]: [old_score] ([old_grade]) -> [new_score] ([new_grade])".
-- 7. Concludes with ROLLBACK to leave the database in its original state.
--
-- Concurrency & Locking Mechanics Comment:
-- What does FOR UPDATE protect against?
-- FOR UPDATE issues exclusive row-level locks on all records fetched by the query. This
-- guarantees serializability and protects against lost updates, dirty reads, and race
-- conditions caused by concurrent transactions attempting to modify or delete the same
-- enrollment records while this cursor is reading and calculating the curved scores.
--
-- When are the row locks released?
-- The row locks acquired by FOR UPDATE are held continuously for the life of the transaction
-- and are released ONLY when an explicit COMMIT or ROLLBACK statement is executed by the session.
-- Closing the cursor does NOT release the row locks.
--
-- Impact of COMMIT vs ROLLBACK:
-- If COMMIT had been issued instead of ROLLBACK, the curved scores (Student 1008: 78.5->81.5 B,
-- Student 1040: 72.5->75.5 C, and Student 1046: 75.0->78.0 C) would have been permanently
-- saved to the database. ROLLBACK undoes these modifications to maintain baseline schema state.
-- ===========================================

DECLARE
    CURSOR c_curve IS
        SELECT enrollment_id, student_id, score, grade
        FROM enrollments
        WHERE course_id = 101
          AND score IS NOT NULL
          AND score < 80
        FOR UPDATE OF score, grade;

    v_new_score    enrollments.score%TYPE;
    v_new_grade    enrollments.grade%TYPE;
    v_curved_count NUMBER := 0;
BEGIN
    FOR rec IN c_curve LOOP
        v_new_score := LEAST(rec.score + 3, 100);

        IF v_new_score >= 90 THEN
            v_new_grade := 'A';
        ELSIF v_new_score >= 80 THEN
            v_new_grade := 'B';
        ELSIF v_new_score >= 70 THEN
            v_new_grade := 'C';
        ELSIF v_new_score >= 60 THEN
            v_new_grade := 'D';
        ELSE
            v_new_grade := 'F';
        END IF;

        UPDATE enrollments
        SET score = v_new_score,
            grade = v_new_grade
        WHERE CURRENT OF c_curve;

        v_curved_count := v_curved_count + 1;

        DBMS_OUTPUT.PUT_LINE('Student ' || rec.student_id || ': ' || 
                             rec.score || ' (' || rec.grade || ') -> ' || 
                             v_new_score || ' (' || v_new_grade || ')');
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('----------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Total enrollments curved: ' || v_curved_count);

    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Changes rolled back successfully.');
END;
/


-- ============================================================================
-- SECTION G: COMBINED CHALLENGE (15 pts)
-- ============================================================================

-- ===========================================
-- TASK G1: Computer Science Course Performance Report
-- Student: Ineza Daniella (ID: 26897) & Joyeuse Umutoniwase (ID: 28817)
-- ===========================================
-- Approach & Logic:
-- 1. Outer cursor c_cs_courses: Explicit cursor with OPEN, FETCH, CLOSE returning
--    all Computer Science courses ordered by course_code ASC.
-- 2. Inner cursor c_enrollments: Parameterized cursor (p_course_id) processed via a cursor
--    FOR loop returning student name and score for that specific course.
-- 3. In-memory PL/SQL collection (t_student_list): Stores student scores locally during the
--    inner cursor loop.
-- 4. In-loop procedural aggregation: All figures (enrolled students, graded count, min score,
--    max score, sum of scores, and average score) are computed purely procedurally inside the
--    loops WITHOUT any separate SQL aggregate query (SUM, AVG, MIN, MAX).
-- 5. Course performance labeling via CASE:
--      - Average score >= 85: 'Strong'
--      - Average score 75 to 84.99: 'Satisfactory'
--      - Average score < 75: 'Needs Attention'
--      - No graded enrollments: 'No results yet'
-- 6. Below-average student identification: Iterates through the in-memory student collection
--    comparing each student's score against the computed course average.
-- 7. Comprehensive summary: After processing all courses, prints total courses processed (10),
--    the course achieving the highest average score (CS501 - Machine Learning at 93.75),
--    and the grand total of students scoring below their course average (26 students).
-- 8. Exception handling: Explicitly checks c_cs_courses%ISOPEN and closes it on error.
-- ===========================================

DECLARE
    CURSOR c_cs_courses IS
        SELECT course_id, course_code, course_name, instructor, max_students
        FROM courses
        WHERE department = 'Computer Science'
        ORDER BY course_code ASC;

    CURSOR c_enrollments (p_course_id courses.course_id%TYPE) IS
        SELECT s.first_name || ' ' || s.last_name AS student_name,
               e.score
        FROM enrollments e
        JOIN students s ON e.student_id = s.student_id
        WHERE e.course_id = p_course_id;

    TYPE r_student_entry IS RECORD (
        student_name VARCHAR2(101),
        score        NUMBER(5,2)
    );
    TYPE t_student_list IS TABLE OF r_student_entry INDEX BY PLS_INTEGER;
    v_students          t_student_list;

    v_course            c_cs_courses%ROWTYPE;
    
    -- Course loop variables
    v_enrolled_count    NUMBER;
    v_graded_count      NUMBER;
    v_sum_score         NUMBER;
    v_min_score         NUMBER;
    v_max_score         NUMBER;
    v_avg_score         NUMBER;
    v_label             VARCHAR2(30);
    v_below_in_course   NUMBER;

    -- Global summary variables
    v_courses_processed     NUMBER := 0;
    v_highest_avg_course    VARCHAR2(100) := 'None';
    v_highest_avg_score     NUMBER := -1;
    v_total_below_students  NUMBER := 0;

BEGIN
    OPEN c_cs_courses;
    LOOP
        FETCH c_cs_courses INTO v_course;
        EXIT WHEN c_cs_courses%NOTFOUND;

        v_courses_processed := v_courses_processed + 1;
        
        -- Reset course-level counters and storage
        v_enrolled_count  := 0;
        v_graded_count    := 0;
        v_sum_score       := 0;
        v_min_score       := NULL;
        v_max_score       := NULL;
        v_avg_score       := 0;
        v_below_in_course := 0;
        v_students.DELETE;

        -- Inner cursor with parameter processed via cursor FOR loop
        FOR rec IN c_enrollments(v_course.course_id) LOOP
            v_enrolled_count := v_enrolled_count + 1;
            IF rec.score IS NOT NULL THEN
                v_graded_count := v_graded_count + 1;
                v_sum_score := v_sum_score + rec.score;

                IF v_min_score IS NULL OR rec.score < v_min_score THEN
                    v_min_score := rec.score;
                END IF;

                IF v_max_score IS NULL OR rec.score > v_max_score THEN
                    v_max_score := rec.score;
                END IF;

                v_students(v_graded_count).student_name := rec.student_name;
                v_students(v_graded_count).score        := rec.score;
            END IF;
        END LOOP;

        -- Performance Label via CASE
        IF v_graded_count = 0 THEN
            v_label := 'No results yet';
            v_avg_score := 0;
        ELSE
            v_avg_score := ROUND(v_sum_score / v_graded_count, 2);
            CASE 
                WHEN v_avg_score >= 85.0 THEN
                    v_label := 'Strong';
                WHEN v_avg_score >= 75.0 THEN
                    v_label := 'Satisfactory';
                ELSE
                    v_label := 'Needs Attention';
            END CASE;

            -- Track course with highest average
            IF v_avg_score > v_highest_avg_score THEN
                v_highest_avg_score  := v_avg_score;
                v_highest_avg_course := v_course.course_code || ' - ' || v_course.course_name;
            END IF;
        END IF;

        -- Print Course Details
        DBMS_OUTPUT.PUT_LINE('======================================================================');
        DBMS_OUTPUT.PUT_LINE('Course: ' || v_course.course_code || ' - ' || v_course.course_name);
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_course.instructor);
        DBMS_OUTPUT.PUT_LINE('Enrollment: ' || v_enrolled_count || ' / ' || v_course.max_students || ' students' ||
                             ' | Graded: ' || v_graded_count);
        
        IF v_graded_count > 0 THEN
            DBMS_OUTPUT.PUT_LINE('Scores    : Min: ' || TO_CHAR(v_min_score, 'FM990.0') || 
                                 ' | Max: ' || TO_CHAR(v_max_score, 'FM990.0') || 
                                 ' | Avg: ' || TO_CHAR(v_avg_score, 'FM990.00') ||
                                 ' | Status: ' || v_label);
            
            -- Students scoring below course average
            DBMS_OUTPUT.PUT_LINE('Students scoring below course average (' || TO_CHAR(v_avg_score, 'FM990.00') || '):');
            FOR j IN 1 .. v_students.COUNT LOOP
                IF v_students(j).score < v_avg_score THEN
                    v_below_in_course      := v_below_in_course + 1;
                    v_total_below_students := v_total_below_students + 1;
                    DBMS_OUTPUT.PUT_LINE('   - ' || RPAD(v_students(j).student_name, 22) || 
                                         ' : Score ' || TO_CHAR(v_students(j).score, 'FM990.0'));
                END IF;
            END LOOP;

            IF v_below_in_course = 0 THEN
                DBMS_OUTPUT.PUT_LINE('   (No students scored below average)');
            END IF;
        ELSE
            DBMS_OUTPUT.PUT_LINE('Status    : ' || v_label);
        END IF;

    END LOOP;
    CLOSE c_cs_courses;

    -- Summary after all courses
    DBMS_OUTPUT.PUT_LINE('======================================================================');
    DBMS_OUTPUT.PUT_LINE('COMPUTER SCIENCE DEPARTMENT SUMMARY:');
    DBMS_OUTPUT.PUT_LINE('Total Courses Processed        : ' || v_courses_processed);
    DBMS_OUTPUT.PUT_LINE('Course with Highest Average    : ' || v_highest_avg_course || ' (' || TO_CHAR(v_highest_avg_score, 'FM990.00') || ')');
    DBMS_OUTPUT.PUT_LINE('Total Below-Average Students   : ' || v_total_below_students);
    DBMS_OUTPUT.PUT_LINE('======================================================================');

EXCEPTION
    WHEN OTHERS THEN
        IF c_cs_courses%ISOPEN THEN
            CLOSE c_cs_courses;
        END IF;
        RAISE;
END;
/
