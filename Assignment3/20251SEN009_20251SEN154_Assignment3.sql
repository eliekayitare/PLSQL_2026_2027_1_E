/* =========================================================================================
   ADVENTIST UNIVERSITY OF CENTRAL AFRICA (AUCA)
   Department of Information Technology
   Course Code & Name: INSY 8311 – Database Development with PL/SQL
   Assignment 3      : Cursors and Advanced Data Processing (Group Assignment)
   
   Student 1 Name    : Dufitimana Arsene Johnkelly
   Student 1 ID      : 20251SEN009
   
   Student 2 Name    : Alexis MUGABE
   Student 2 ID      : 20251SEN154
   
   Branch Name       : 20251SEN009_20251SEN154_Assignment3
========================================================================================= */

SET SERVEROUTPUT ON;

-- =========================================================================================
-- SECTION A: RECAP OF PREVIOUS CHAPTERS
-- =========================================================================================

-- ===========================================
-- TASK A1: Top Academic Performers (SQL Query)
-- ===========================================
/*
 * Purpose & Logic:
 * - Query lists students with at least one graded enrollment (score IS NOT NULL).
 * - Aggregates graded courses, calculates the average score (rounded to 1 decimal place),
 *   and identifies the highest score achieved.
 * - Filters to retain only students with an average score of 85 or above using HAVING.
 * - Applies RANK() window analytic function over average score in descending order.
 * - Orders results by rank and full name.
 * - Returns exactly 28 students from the schema.
 */
SELECT 
    s.first_name || ' ' || s.last_name AS full_name,
    COUNT(e.score) AS graded_courses,
    ROUND(AVG(e.score), 1) AS average_score,
    MAX(e.score) AS highest_score,
    RANK() OVER (ORDER BY AVG(e.score) DESC) AS rank
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name
HAVING AVG(e.score) >= 85
ORDER BY rank;

-- ===========================================
-- TASK A2: PL/SQL Fundamentals (No Cursors)
-- ===========================================
/*
 * Purpose & Logic:
 * - Iterates through course_id values 101 to 115 using a numeric FOR loop.
 * - Uses SELECT INTO with variables declared using %TYPE to retrieve course details
 *   and current enrollment count in a single query per iteration.
 * - Computes the course fill rate: (enrolled / max_students) * 100 rounded to 1 decimal place.
 * - Evaluates fill rate using a CASE statement to categorize demand:
 *     * Fill rate < 20%           : 'Low Demand'
 *     * Fill rate 20% to < 50%    : 'Moderate Demand'
 *     * Fill rate >= 50%          : 'High Demand'
 * - Uses IF statements to maintain category tallies and outputs final summary counts.
 *
 * Performance Note:
 * This approach executes 15 separate queries (one per loop iteration), causing repetitive
 * PL/SQL-to-SQL context switches. A cursor FOR loop or explicit cursor joining COURSES and
 * ENROLLMENTS in a single SQL query would fetch all 15 courses much more efficiently.
 */
DECLARE
    v_course_code   courses.course_code%TYPE;
    v_credits       courses.credits%TYPE;
    v_max_students  courses.max_students%TYPE;
    v_enrolled      courses.max_students%TYPE;
    v_fill_rate     NUMBER(5,1);
    v_label         VARCHAR2(20);
    v_low_count     NUMBER := 0;
    v_mod_count     NUMBER := 0;
    v_high_count    NUMBER := 0;
BEGIN
    FOR v_course_id IN 101..115 LOOP
        SELECT c.course_code, 
               c.credits, 
               c.max_students, 
               COUNT(e.enrollment_id)
        INTO v_course_code, 
             v_credits, 
             v_max_students, 
             v_enrolled
        FROM courses c
        LEFT JOIN enrollments e ON c.course_id = e.course_id
        WHERE c.course_id = v_course_id
        GROUP BY c.course_code, c.credits, c.max_students;
        
        v_fill_rate := ROUND((v_enrolled / v_max_students) * 100, 1);
        
        v_label := CASE 
            WHEN v_fill_rate < 20 THEN 'Low Demand'
            WHEN v_fill_rate < 50 THEN 'Moderate Demand'
            ELSE 'High Demand'
        END;
        
        IF v_label = 'Low Demand' THEN
            v_low_count := v_low_count + 1;
        ELSIF v_label = 'Moderate Demand' THEN
            v_mod_count := v_mod_count + 1;
        ELSE
            v_high_count := v_high_count + 1;
        END IF;
        
        DBMS_OUTPUT.PUT_LINE('Course: ' || RPAD(v_course_code, 8) || 
                             ' | Credits: ' || v_credits || 
                             ' | Enrolled: ' || LPAD(v_enrolled, 2) || '/' || LPAD(v_max_students, 2) || 
                             ' | Fill Rate: ' || LPAD(TO_CHAR(v_fill_rate, 'FM990.0'), 5) || '%' || 
                             ' | Status: ' || v_label);
    END LOOP;
    
    DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('SUMMARY COUNTS:');
    DBMS_OUTPUT.PUT_LINE('  Low Demand Courses     : ' || v_low_count);
    DBMS_OUTPUT.PUT_LINE('  Moderate Demand Courses: ' || v_mod_count);
    DBMS_OUTPUT.PUT_LINE('  High Demand Courses    : ' || v_high_count);
END;
/



-- =========================================================================================
-- SECTION B: IMPLICIT CURSORS
-- =========================================================================================

-- ===========================================
-- TASK B1: SQL%ROWCOUNT and SQL%FOUND
-- ===========================================
/*
 * Purpose & Logic:
 * - Updates the status of all graded enrollments (score IS NOT NULL) in courses offered
 *   by the Mathematics department to 'Completed' via a single UPDATE statement.
 * - Uses a subquery on COURSES.department to identify relevant course IDs dynamically.
 * - Tests SQL%FOUND and SQL%ROWCOUNT immediately after the UPDATE to report results.
 * - Ends with ROLLBACK to maintain database state integrity.
 *
 * Impact of COMMIT vs. ROLLBACK:
 * If COMMIT had been executed instead of ROLLBACK, the status update (Active -> Completed)
 * for these 8 enrollments would have been permanently written to disk, modifying the baseline
 * dataset and affecting subsequent tests and lab evaluations.
 */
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
-- TASK B2: SQL%NOTFOUND
-- ===========================================
/*
 * Purpose & Logic:
 * - Declares variables v_student_id and v_course_id.
 * - Executes a DELETE statement against ENROLLMENTS matching both IDs.
 * - Uses SQL%NOTFOUND to detect if zero rows were affected, printing the required message.
 * - Ends each run with ROLLBACK.
 *
 * Why SQL%ISOPEN Always Returns FALSE:
 * Oracle automatically opens, executes, and immediately closes implicit cursors associated
 * with DML statements (INSERT, UPDATE, DELETE) and SELECT INTO queries. By the time execution
 * reaches the subsequent PL/SQL statement, Oracle has already closed the implicit cursor.
 * Therefore, SQL%ISOPEN always evaluates to FALSE.
 *
 * Run 1: Student 1050, Course 999 (Non-existent course -> SQL%NOTFOUND is TRUE)
 * Run 2: Student 1050, Course 105 (Existing enrollment -> SQL%NOTFOUND is FALSE)
 */

-- Run 1: Student 1050 and Course 999
DECLARE
    v_student_id enrollments.student_id%TYPE := 1050;
    v_course_id  enrollments.course_id%TYPE  := 999;
BEGIN
    DELETE FROM enrollments
    WHERE student_id = v_student_id
      AND course_id  = v_course_id;
      
    IF SQL%NOTFOUND THEN
        DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id || ' in course ' || v_course_id);
    ELSE
        DBMS_OUTPUT.PUT_LINE('Enrollment removed');
    END IF;
    
    ROLLBACK;
END;
/

-- Run 2: Student 1050 and Course 105
DECLARE
    v_student_id enrollments.student_id%TYPE := 1050;
    v_course_id  enrollments.course_id%TYPE  := 105;
BEGIN
    DELETE FROM enrollments
    WHERE student_id = v_student_id
      AND course_id  = v_course_id;
      
    IF SQL%NOTFOUND THEN
        DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id || ' in course ' || v_course_id);
    ELSE
        DBMS_OUTPUT.PUT_LINE('Enrollment removed');
    END IF;
    
    ROLLBACK;
END;
/


-- =========================================================================================
-- SECTION C: EXPLICIT CURSORS AND CURSOR ATTRIBUTES
-- =========================================================================================

-- ===========================================
-- TASK C1: Explicit Cursor with OPEN-FETCH-CLOSE
-- ===========================================
/*
 * Purpose & Logic:
 * - Declares an explicit cursor returning student_id, full name, email, and GPA for
 *   all students enrolled on 2024-09-01, ordered by GPA descending.
 * - Declares a record variable using cursor_name%ROWTYPE.
 * - Uses an explicit OPEN, basic LOOP with FETCH and EXIT WHEN cur_cohort%NOTFOUND, and CLOSE.
 * - Computes total student count and cohort average GPA manually inside the loop (without AVG).
 * - Includes an EXCEPTION block ensuring the cursor is closed if an unexpected error occurs.
 */
DECLARE
    CURSOR cur_cohort IS
        SELECT student_id,
               first_name || ' ' || last_name AS full_name,
               email,
               gpa
        FROM students
        WHERE enrollment_date = DATE '2024-09-01'
        ORDER BY gpa DESC;
        
    v_student_rec cur_cohort%ROWTYPE;
    v_total_count NUMBER := 0;
    v_sum_gpa     NUMBER := 0;
    v_avg_gpa     NUMBER := 0;
BEGIN
    OPEN cur_cohort;
    LOOP
        FETCH cur_cohort INTO v_student_rec;
        EXIT WHEN cur_cohort%NOTFOUND;
        
        v_total_count := v_total_count + 1;
        v_sum_gpa     := v_sum_gpa + v_student_rec.gpa;
        
        DBMS_OUTPUT.PUT_LINE(v_total_count || '. ' || 
                             v_student_rec.full_name || ' (' || 
                             v_student_rec.student_id || ') | ' || 
                             v_student_rec.email || ' | GPA ' || 
                             TO_CHAR(v_student_rec.gpa, 'FM990.00'));
    END LOOP;
    CLOSE cur_cohort;
    
    IF v_total_count > 0 THEN
        v_avg_gpa := ROUND(v_sum_gpa / v_total_count, 2);
    END IF;
    
    DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Total Students: ' || v_total_count);
    DBMS_OUTPUT.PUT_LINE('Cohort Average GPA: ' || TO_CHAR(v_avg_gpa, 'FM990.00'));
EXCEPTION
    WHEN OTHERS THEN
        IF cur_cohort%ISOPEN THEN
            CLOSE cur_cohort;
        END IF;
        RAISE;
END;
/



-- ===========================================
-- TASK C2: Cursor Attributes (%ISOPEN, %ROWCOUNT)
-- ===========================================
/*
 * Purpose & Logic:
 * - Declares an explicit cursor over EMPLOYEES ordered by salary descending.
 * - Verifies %ISOPEN before opening (FALSE), opens cursor, and verifies %ISOPEN again (TRUE).
 * - Fetches rows and stops after top 5 earners, utilizing %ROWCOUNT both to number lines
 *   and to trigger loop exit (EXIT WHEN cur_emp%ROWCOUNT = 5).
 * - Prints the value of %ROWCOUNT while cursor is still open after loop.
 * - Closes cursor and prints %ISOPEN a third time (FALSE).
 * - Exception block closes cursor safely if an error occurs.
 *
 * Why %ROWCOUNT After Loop Is Not the Number of Employees in Table:
 * The %ROWCOUNT attribute reflects the cumulative count of rows fetched so far by active
 * FETCH calls on that specific cursor, NOT the total row count of the table or query result set.
 * Because the loop terminated after fetching 5 rows, only 5 rows were fetched, making
 * %ROWCOUNT equal to 5 (even though the EMPLOYEES table contains 40 rows).
 */
DECLARE
    CURSOR cur_emp IS
        SELECT employee_id,
               first_name || ' ' || last_name AS full_name,
               job_title,
               salary
        FROM employees
        ORDER BY salary DESC;
        
    v_emp_rec cur_emp%ROWTYPE;
BEGIN
    -- Check 1: Cursor state before OPEN
    DBMS_OUTPUT.PUT_LINE('Cursor state before OPEN: %ISOPEN = ' || 
                         CASE WHEN cur_emp%ISOPEN THEN 'TRUE' ELSE 'FALSE' END);
                         
    OPEN cur_emp;
    
    -- Check 2: Cursor state after OPEN
    DBMS_OUTPUT.PUT_LINE('Cursor state after OPEN : %ISOPEN = ' || 
                         CASE WHEN cur_emp%ISOPEN THEN 'TRUE' ELSE 'FALSE' END);
    DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------');
    
    LOOP
        FETCH cur_emp INTO v_emp_rec;
        EXIT WHEN cur_emp%NOTFOUND;
        
        DBMS_OUTPUT.PUT_LINE(cur_emp%ROWCOUNT || '. ' || 
                             RPAD(v_emp_rec.full_name, 18) || ' | ' || 
                             RPAD(v_emp_rec.job_title, 24) || ' | Salary: $' || 
                             TO_CHAR(v_emp_rec.salary, 'FM999,990.00'));
                             
        EXIT WHEN cur_emp%ROWCOUNT = 5;
    END LOOP;
    
    DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------');
    -- %ROWCOUNT printed before cursor closure
    DBMS_OUTPUT.PUT_LINE('Value of %ROWCOUNT after loop: ' || cur_emp%ROWCOUNT);
    
    CLOSE cur_emp;
    
    -- Check 3: Cursor state after CLOSE
    DBMS_OUTPUT.PUT_LINE('Cursor state after CLOSE: %ISOPEN = ' || 
                         CASE WHEN cur_emp%ISOPEN THEN 'TRUE' ELSE 'FALSE' END);
EXCEPTION
    WHEN OTHERS THEN
        IF cur_emp%ISOPEN THEN
            CLOSE cur_emp;
        END IF;
        RAISE;
END;
/



-- =========================================================================================
-- SECTION D: CURSOR FOR LOOPS AND CURSORS WITH PARAMETERS
-- =========================================================================================

-- ===========================================
-- TASK D1: Course Roster with Parameterized Cursor
-- ===========================================
/*
 * Purpose & Logic:
 * - Declares a cursor with parameter p_course_id returning student full name, score,
 *   and grade, ordered by score descending (NULLS LAST).
 * - Iterates through courses 101, 103, and 110 using a cursor FOR loop.
 * - Prints a header with course name and ID.
 * - Uses an inner cursor FOR loop to process students for each course:
 *     * Displays student score and grade, or 'Not graded' if score IS NULL.
 *     * Tracks total enrolled students, graded count, and total score.
 * - Calculates and prints average score of graded enrollments.
 * - Handles empty courses with 'No students enrolled' if applicable.
 */
DECLARE
    CURSOR cur_roster (p_course_id courses.course_id%TYPE) IS
        SELECT s.first_name || ' ' || s.last_name AS full_name,
               e.score,
               e.grade
        FROM enrollments e
        JOIN students s ON e.student_id = s.student_id
        WHERE e.course_id = p_course_id
        ORDER BY e.score DESC NULLS LAST;
        
    CURSOR cur_courses IS
        SELECT course_id, course_name
        FROM courses
        WHERE course_id IN (101, 103, 110)
        ORDER BY CASE course_id 
                    WHEN 101 THEN 1 
                    WHEN 103 THEN 2 
                    WHEN 110 THEN 3 
                 END;

    v_total_students  NUMBER;
    v_graded_students NUMBER;
    v_sum_score       NUMBER;
    v_avg_score       NUMBER;
BEGIN
    FOR c_rec IN cur_courses LOOP
        DBMS_OUTPUT.PUT_LINE('============================================================');
        DBMS_OUTPUT.PUT_LINE('Course: ' || c_rec.course_name || ' (ID: ' || c_rec.course_id || ')');
        DBMS_OUTPUT.PUT_LINE('============================================================');
        
        v_total_students  := 0;
        v_graded_students := 0;
        v_sum_score       := 0;
        
        FOR r_rec IN cur_roster(c_rec.course_id) LOOP
            v_total_students := v_total_students + 1;
            
            IF r_rec.score IS NOT NULL THEN
                v_graded_students := v_graded_students + 1;
                v_sum_score       := v_sum_score + r_rec.score;
                DBMS_OUTPUT.PUT_LINE('  ' || LPAD(v_total_students, 2) || '. ' || 
                                     RPAD(r_rec.full_name, 18) || ' | Score: ' || 
                                     LPAD(TO_CHAR(r_rec.score, 'FM990.0'), 5) || 
                                     ' | Grade: ' || r_rec.grade);
            ELSE
                DBMS_OUTPUT.PUT_LINE('  ' || LPAD(v_total_students, 2) || '. ' || 
                                     RPAD(r_rec.full_name, 18) || ' | Score: Not graded | Grade: N/A');
            END IF;
        END LOOP;
        
        IF v_total_students = 0 THEN
            DBMS_OUTPUT.PUT_LINE('  No students enrolled');
        ELSE
            DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------');
            DBMS_OUTPUT.PUT_LINE('  Total Students Enrolled : ' || v_total_students);
            DBMS_OUTPUT.PUT_LINE('  Total Graded Students   : ' || v_graded_students);
            IF v_graded_students > 0 THEN
                v_avg_score := ROUND(v_sum_score / v_graded_students, 1);
                DBMS_OUTPUT.PUT_LINE('  Average Graded Score    : ' || TO_CHAR(v_avg_score, 'FM990.0'));
            ELSE
                DBMS_OUTPUT.PUT_LINE('  Average Graded Score    : N/A (no graded students)');
            END IF;
        END IF;
        DBMS_OUTPUT.PUT_LINE(' ');
    END LOOP;
END;
/



-- ===========================================
-- TASK D2: Staff Above Their Department Average
-- ===========================================
/*
 * Purpose & Logic:
 * - Outer cursor FOR loop iterates through all records in DEPARTMENTS.
 * - For each department, computes staff count and average salary.
 * - If department has no staff, displays 'No staff in this department'.
 * - If department has staff, opens an inner cursor with two parameters:
 *   (p_department, p_min_salary) passing the department name and average salary.
 * - Lists all employees earning more than the department average, showing their salary
 *   and how much they exceed the department average.
 * - At completion, prints the grand total of employees listed across all departments (22).
 */
DECLARE
    CURSOR cur_dept IS
        SELECT department_name
        FROM departments
        ORDER BY department_id;
        
    CURSOR cur_staff_above (
        p_department employees.department%TYPE,
        p_min_salary employees.salary%TYPE
    ) IS
        SELECT first_name || ' ' || last_name AS full_name,
               salary
        FROM employees
        WHERE department = p_department
          AND salary > p_min_salary
        ORDER BY salary DESC;

    v_avg_salary        employees.salary%TYPE;
    v_dept_staff_count  NUMBER;
    v_above_count       NUMBER;
    v_total_listed      NUMBER := 0;
BEGIN
    FOR d_rec IN cur_dept LOOP
        DBMS_OUTPUT.PUT_LINE('============================================================');
        DBMS_OUTPUT.PUT_LINE('Department: ' || d_rec.department_name);
        
        SELECT COUNT(*), AVG(salary)
        INTO v_dept_staff_count, v_avg_salary
        FROM employees
        WHERE department = d_rec.department_name;
        
        IF v_dept_staff_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('  No staff in this department');
        ELSE
            DBMS_OUTPUT.PUT_LINE('  Department Staff Count: ' || v_dept_staff_count || 
                                 ' | Average Salary: $' || TO_CHAR(ROUND(v_avg_salary, 2), 'FM999,990.00'));
            DBMS_OUTPUT.PUT_LINE('  Staff earning above department average:');
            
            v_above_count := 0;
            FOR e_rec IN cur_staff_above(d_rec.department_name, v_avg_salary) LOOP
                v_above_count  := v_above_count + 1;
                v_total_listed := v_total_listed + 1;
                DBMS_OUTPUT.PUT_LINE('    * ' || RPAD(e_rec.full_name, 18) || 
                                     ' | Salary: $' || TO_CHAR(e_rec.salary, 'FM999,990.00') || 
                                     ' | Above Avg: +$' || TO_CHAR(ROUND(e_rec.salary - v_avg_salary, 2), 'FM999,990.00'));
            END LOOP;
            
            IF v_above_count = 0 THEN
                DBMS_OUTPUT.PUT_LINE('    (No staff members earn strictly above the department average)');
            END IF;
        END IF;
        DBMS_OUTPUT.PUT_LINE(' ');
    END LOOP;
    
    DBMS_OUTPUT.PUT_LINE('============================================================');
    DBMS_OUTPUT.PUT_LINE('Total employees listed across all departments: ' || v_total_listed);
    DBMS_OUTPUT.PUT_LINE('============================================================');
END;
/
