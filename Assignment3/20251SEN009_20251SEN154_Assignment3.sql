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

