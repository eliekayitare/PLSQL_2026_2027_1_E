-- ============================================
-- TASK A1: SQL Recap - Graded Students Ranked by Average
-- Student: Obay Eljinaid | ID: 28801
-- ============================================
-- Lists every student with at least one graded enrollment,
-- keeps only those averaging 85 or above, and ranks them.
SELECT s.first_name || ' ' || s.last_name      AS full_name,       -- full name from two columns
       COUNT(e.score)                          AS graded_courses,  -- number of graded enrollments
       ROUND(AVG(e.score), 1)                  AS avg_score,       -- average, 1 decimal place
       MAX(e.score)                            AS highest_score,   -- best score
       RANK() OVER (ORDER BY AVG(e.score) DESC) AS avg_rank        -- rank 1 = highest average
FROM   students s
JOIN   enrollments e ON e.student_id = s.student_id
WHERE  e.score IS NOT NULL                     -- row filter: graded enrollments only
GROUP  BY s.student_id, s.first_name, s.last_name  -- one group per student
HAVING AVG(e.score) >= 85                      -- group filter: runs after aggregation
ORDER  BY avg_rank, full_name;














-- ============================================
-- TASK A2: PL/SQL Fundamentals - Course Fill Rate (no cursors)
-- Student: Obay Eljinaid | ID: 28801
-- ============================================
-- Chapter 2 approach: a numeric FOR loop over course_id 101..115,
-- with SELECT INTO fetching one row per iteration.
SET SERVEROUTPUT ON

DECLARE
  -- %TYPE keeps each variable in sync with its table column
  v_code      courses.course_code%TYPE;
  v_credits   courses.credits%TYPE;
  v_max       courses.max_students%TYPE;
  v_enrolled  PLS_INTEGER;          -- result of COUNT(*), not a table column
  v_fill      NUMBER;               -- fill rate in percent
  v_label     VARCHAR2(20);
  -- one counter per demand label
  v_low       PLS_INTEGER := 0;
  v_moderate  PLS_INTEGER := 0;
  v_high      PLS_INTEGER := 0;
BEGIN
  FOR i IN 101 .. 115 LOOP
    -- inner block so a missing course_id does not stop the whole loop
    BEGIN
      -- exactly one row per course_id, so SELECT INTO is safe here
      SELECT course_code, credits, max_students
      INTO   v_code, v_credits, v_max
      FROM   courses
      WHERE  course_id = i;

      -- COUNT always returns one row (0 when nobody is enrolled)
      SELECT COUNT(*)
      INTO   v_enrolled
      FROM   enrollments
      WHERE  course_id = i;

      -- fill rate is calculated, not typed in
      v_fill := ROUND(v_enrolled / v_max * 100, 1);

      -- searched CASE picks the label from the fill rate
      v_label := CASE
                   WHEN v_fill < 20 THEN 'Low Demand'
                   WHEN v_fill < 50 THEN 'Moderate Demand'
                   ELSE 'High Demand'
                 END;

      -- IF statements keep the count for each label
      IF v_label = 'Low Demand' THEN
        v_low := v_low + 1;
      ELSIF v_label = 'Moderate Demand' THEN
        v_moderate := v_moderate + 1;
      ELSE
        v_high := v_high + 1;
      END IF;

      DBMS_OUTPUT.PUT_LINE(v_code || ' | Credits: ' || v_credits ||
                           ' | Fill rate: ' || TO_CHAR(v_fill, 'FM990.0') ||
                           '% | ' || v_label);
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Course ' || i || ' not found');
    END;
  END LOOP;

  -- totals after the loop
  DBMS_OUTPUT.PUT_LINE('------------------------------');
  DBMS_OUTPUT.PUT_LINE('Low Demand:      ' || v_low);
  DBMS_OUTPUT.PUT_LINE('Moderate Demand: ' || v_moderate);
  DBMS_OUTPUT.PUT_LINE('High Demand:     ' || v_high);
END;
/






-- ============================================
-- TASK B1: Implicit Cursor - SQL%ROWCOUNT and SQL%FOUND
-- Student: Obay Eljinaid | ID: 28801
-- ============================================
-- Marks every graded enrollment in Mathematics courses as 'Completed'
-- with one UPDATE, then reports the result using implicit cursor attributes.
SET SERVEROUTPUT ON

BEGIN
  -- The subquery finds the Mathematics courses by department name,
  -- so no course IDs are typed in.
  UPDATE enrollments
  SET    status = 'Completed'
  WHERE  score IS NOT NULL
  AND    course_id IN (SELECT course_id
                       FROM   courses
                       WHERE  department = 'Mathematics');

  -- Oracle opens an implicit cursor (named SQL) for every DML statement.
  -- Its attributes describe the MOST RECENT statement, so they must be
  -- read immediately after the UPDATE, before any other SQL runs.
  IF SQL%FOUND THEN
    -- SQL%ROWCOUNT = number of rows the UPDATE changed
    DBMS_OUTPUT.PUT_LINE(SQL%ROWCOUNT || ' enrollment(s) marked as Completed');
  ELSE
    DBMS_OUTPUT.PUT_LINE('No enrollments updated');
  END IF;

  -- ROLLBACK undoes the UPDATE so the lab data stays unchanged.
  -- COMMIT here would have made the status changes permanent and
  -- visible to other sessions, and they could no longer be undone.
  ROLLBACK;
  DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/













-- ============================================
-- TASK B2: Implicit Cursor - SQL%NOTFOUND (Run 1: course 999)
-- Student: Obay Eljinaid | ID: 28801
-- ============================================
-- Deletes the enrollment that matches a student and a course, and uses
-- SQL%NOTFOUND to detect the case where nothing was deleted.
SET SERVEROUTPUT ON

DECLARE
  -- %TYPE ties the variables to the enrollments columns
  v_student_id  enrollments.student_id%TYPE := 1050;
  v_course_id   enrollments.course_id%TYPE  := 999;  
BEGIN
  DELETE FROM enrollments
  WHERE  student_id = v_student_id
  AND    course_id  = v_course_id;

  -- A DELETE that matches no rows is NOT an error (no NO_DATA_FOUND),
  -- so SQL%NOTFOUND is the way to find out that nothing was removed.
  IF SQL%NOTFOUND THEN
    DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id ||
                         ' in course ' || v_course_id);
  ELSE
    DBMS_OUTPUT.PUT_LINE('Enrollment removed');
  END IF;

  -- SQL%ISOPEN always returns FALSE: Oracle opens the implicit cursor,
  -- runs the statement and closes it automatically before control returns
  -- to our code, so by the time we can test it, it is already closed.

  -- ROLLBACK restores the deleted row so the lab data stays intact.
  -- COMMIT would have removed the enrollment permanently.
  ROLLBACK;
END;
/











-- ============================================
-- TASK B2: Implicit Cursor - SQL%NOTFOUND (Run 2: course 105)
-- Student: Obay Eljinaid | ID: 28801
-- ============================================
-- Same block as Run 1, this time with a course the student is enrolled in,
-- so the DELETE finds a row and the ELSE branch runs.
SET SERVEROUTPUT ON

DECLARE
  -- %TYPE ties the variables to the enrollments columns
  v_student_id  enrollments.student_id%TYPE := 1050;
  v_course_id   enrollments.course_id%TYPE  := 105;
BEGIN
  DELETE FROM enrollments
  WHERE  student_id = v_student_id
  AND    course_id  = v_course_id;

  -- A DELETE that matches no rows is NOT an error (no NO_DATA_FOUND),
  -- so SQL%NOTFOUND is the way to find out that nothing was removed.
  IF SQL%NOTFOUND THEN
    DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id ||
                         ' in course ' || v_course_id);
  ELSE
    DBMS_OUTPUT.PUT_LINE('Enrollment removed');
  END IF;

  -- SQL%ISOPEN always returns FALSE: Oracle opens the implicit cursor,
  -- runs the statement and closes it automatically before control returns
  -- to our code, so by the time we can test it, it is already closed.

  -- ROLLBACK restores the deleted row so the lab data stays intact.
  -- COMMIT would have removed the enrollment permanently.
  ROLLBACK;
END;
/











-- ============================================
-- TASK C1: Explicit Cursor with OPEN-FETCH-CLOSE and %ROWTYPE
-- Student: Obay Eljinaid | ID: 28801
-- ============================================
-- Lists the 2024-09-01 cohort ordered by GPA (highest first), then prints
-- the number of students and the cohort's average GPA.
SET SERVEROUTPUT ON

DECLARE
  -- Explicit cursor: the query is only defined here, it runs at OPEN
  CURSOR c_cohort IS
    SELECT student_id,
           first_name || ' ' || last_name AS full_name,
           email,
           gpa
    FROM   students
    WHERE  enrollment_date = DATE '2024-09-01'
    ORDER  BY gpa DESC;

  -- One record whose fields match the cursor's columns exactly
  r_student  c_cohort%ROWTYPE;

  v_total    PLS_INTEGER := 0;   -- number of students fetched
  v_gpa_sum  NUMBER      := 0;   -- running total of GPA, for the average
BEGIN
  OPEN c_cohort;                 -- runs the query and builds the result set

  LOOP
    FETCH c_cohort INTO r_student;      -- reads the next row into the record
    EXIT WHEN c_cohort%NOTFOUND;        -- leave when the last FETCH got no row

    -- counter and running sum are updated inside the loop (no AVG used)
    v_total   := v_total + 1;
    v_gpa_sum := v_gpa_sum + r_student.gpa;

    DBMS_OUTPUT.PUT_LINE(v_total || '. ' || r_student.full_name ||
                         ' (' || r_student.student_id || ') | ' ||
                         r_student.email ||
                         ' | GPA ' || TO_CHAR(r_student.gpa, 'FM0.0'));
  END LOOP;

  CLOSE c_cohort;                -- releases the cursor's memory

  DBMS_OUTPUT.PUT_LINE('------------------------------');
  DBMS_OUTPUT.PUT_LINE('Total students: ' || v_total);

  -- guard against dividing by zero when the cohort is empty
  IF v_total > 0 THEN
    DBMS_OUTPUT.PUT_LINE('Cohort average GPA: ' ||
                         TO_CHAR(v_gpa_sum / v_total, 'FM0.00'));
  ELSE
    DBMS_OUTPUT.PUT_LINE('No students in this cohort');
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    -- if an error happened while the cursor was open, close it before leaving
    IF c_cohort%ISOPEN THEN
      CLOSE c_cohort;
    END IF;
    DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
END;
/











-- ============================================
-- TASK C2: Cursor Attributes - %ISOPEN and %ROWCOUNT
-- Student: Obay Eljinaid | ID: 28801
-- ============================================
-- Prints the top 5 earners, using %ROWCOUNT both to number the lines and
-- to stop the loop, and shows the cursor state at three points with %ISOPEN.
SET SERVEROUTPUT ON

DECLARE
  CURSOR c_emp IS
    SELECT first_name || ' ' || last_name AS full_name,
           job_title,
           salary
    FROM   employees
    ORDER  BY salary DESC NULLS LAST;   -- highest salary first

  r_emp  c_emp%ROWTYPE;
BEGIN
  -- State 1: declared but not opened yet, so %ISOPEN is FALSE
  DBMS_OUTPUT.PUT_LINE('Before OPEN:  cursor is ' ||
                       CASE WHEN c_emp%ISOPEN THEN 'OPEN' ELSE 'CLOSED' END);

  OPEN c_emp;

  -- State 2: after OPEN, %ISOPEN is TRUE
  DBMS_OUTPUT.PUT_LINE('After OPEN:   cursor is ' ||
                       CASE WHEN c_emp%ISOPEN THEN 'OPEN' ELSE 'CLOSED' END);
  DBMS_OUTPUT.PUT_LINE('--- Top 5 earners ---');

  LOOP
    FETCH c_emp INTO r_emp;
    EXIT WHEN c_emp%NOTFOUND;           -- safety: table has fewer than 5 rows

    -- %ROWCOUNT = rows fetched so far, so it numbers the line (no counter variable)
    DBMS_OUTPUT.PUT_LINE(c_emp%ROWCOUNT || '. ' || r_emp.full_name ||
                         ' | ' || r_emp.job_title ||
                         ' | Salary: ' || TO_CHAR(r_emp.salary, 'FM999,999,990.00'));

    EXIT WHEN c_emp%ROWCOUNT >= 5;      -- the same attribute stops the loop
  END LOOP;

  -- %ROWCOUNT after the loop is 5, not the number of employees in the table:
  -- it counts only the rows FETCHED so far from this cursor. We stopped
  -- fetching after 5 rows, so the remaining employees were never fetched
  -- and are not counted. It would equal the table size only if we had
  -- fetched every row.
  DBMS_OUTPUT.PUT_LINE('%ROWCOUNT after the loop: ' || c_emp%ROWCOUNT);

  CLOSE c_emp;

  -- State 3: after CLOSE, %ISOPEN is FALSE again
  DBMS_OUTPUT.PUT_LINE('After CLOSE:  cursor is ' ||
                       CASE WHEN c_emp%ISOPEN THEN 'OPEN' ELSE 'CLOSED' END);
EXCEPTION
  WHEN OTHERS THEN
    -- close the cursor if an error left it open
    IF c_emp%ISOPEN THEN
      CLOSE c_emp;
    END IF;
    DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
END;
/











-- ============================================
-- TASK D1: Course Roster - Cursor with a Parameter + Cursor FOR Loop
-- Student: Obay Eljinaid | ID: 28801
-- ============================================
-- Prints a roster for courses 101, 103 and 110. One parameterized cursor
-- is reused for all three courses.
SET SERVEROUTPUT ON

DECLARE
  -- The parameter lets the same cursor return a different course each time
  CURSOR c_roster (p_course_id courses.course_id%TYPE) IS
    SELECT s.first_name || ' ' || s.last_name AS full_name,
           e.score,
           e.grade
    FROM   enrollments e
    JOIN   students s ON s.student_id = e.student_id
    WHERE  e.course_id = p_course_id
    ORDER  BY e.score DESC NULLS LAST;   -- highest first, ungraded at the end

  -- The three course IDs given in the task statement
  v_course_ids   SYS.ODCINUMBERLIST := SYS.ODCINUMBERLIST(101, 103, 110);

  v_course_name  courses.course_name%TYPE;
  v_students     PLS_INTEGER;   -- students on the roster
  v_graded       PLS_INTEGER;   -- students with a score
  v_score_sum    NUMBER;        -- total of graded scores, for the average
BEGIN
  FOR i IN 1 .. v_course_ids.COUNT LOOP
    -- course_id is the key, so this returns exactly one row
    SELECT course_name
    INTO   v_course_name
    FROM   courses
    WHERE  course_id = v_course_ids(i);

    DBMS_OUTPUT.PUT_LINE('=== ' || v_course_name ||
                         ' (Course ' || v_course_ids(i) || ') ===');

    -- reset the totals for each course
    v_students  := 0;
    v_graded    := 0;
    v_score_sum := 0;

    -- Cursor FOR loop: OPEN, FETCH, the %NOTFOUND exit and CLOSE are all
    -- done automatically, and r_row is declared implicitly as %ROWTYPE
    FOR r_row IN c_roster(v_course_ids(i)) LOOP
      v_students := v_students + 1;

      IF r_row.score IS NULL THEN
        DBMS_OUTPUT.PUT_LINE('  ' || r_row.full_name || ' | Not graded');
      ELSE
        v_graded    := v_graded + 1;
        v_score_sum := v_score_sum + r_row.score;
        DBMS_OUTPUT.PUT_LINE('  ' || r_row.full_name || ' | Score: ' ||
                             TO_CHAR(r_row.score, 'FM990.0') ||
                             ' | Grade: ' || r_row.grade);
      END IF;
    END LOOP;

    -- the loop body never ran, so the course has no enrollments
    IF v_students = 0 THEN
      DBMS_OUTPUT.PUT_LINE('  No students enrolled');
    ELSE
      DBMS_OUTPUT.PUT_LINE('  Students: ' || v_students ||
                           ' | Graded: ' || v_graded);
      -- average only when there is at least one graded score
      IF v_graded > 0 THEN
        DBMS_OUTPUT.PUT_LINE('  Average of graded scores: ' ||
                             TO_CHAR(v_score_sum / v_graded, 'FM990.0'));
      ELSE
        DBMS_OUTPUT.PUT_LINE('  Average of graded scores: N/A');
      END IF;
    END IF;

    DBMS_OUTPUT.PUT_LINE('');   -- blank line between courses
  END LOOP;
END;
/













-- ============================================
-- TASK D2: Staff Above Their Department Average - Nested Cursors
-- Student: Obay Eljinaid | ID: 28801
-- ============================================
-- Outer cursor FOR loop walks the departments. For each one, the average
-- salary is calculated and passed to an inner cursor with two parameters,
-- which returns the employees earning more than that average.
SET SERVEROUTPUT ON

DECLARE
  -- Outer cursor: every department
  CURSOR c_dept IS
    SELECT department_name
    FROM   departments
    ORDER  BY department_name;

  -- Inner cursor: two parameters, department and salary threshold
  CURSOR c_staff (p_department  employees.department%TYPE,
                  p_min_salary  employees.salary%TYPE) IS
    SELECT first_name || ' ' || last_name AS full_name,
           salary
    FROM   employees
    WHERE  department = p_department
    AND    salary     > p_min_salary
    ORDER  BY salary DESC;

  v_avg_salary  employees.salary%TYPE;  -- department average
  v_staff       PLS_INTEGER;            -- employees in the department
  v_listed      PLS_INTEGER;            -- listed for the current department
  v_total       PLS_INTEGER := 0;       -- listed across all departments
BEGIN
  FOR r_dept IN c_dept LOOP
    DBMS_OUTPUT.PUT_LINE('=== ' || r_dept.department_name || ' ===');

    -- Aggregates without GROUP BY always return exactly one row,
    -- so SELECT INTO is safe. The average is calculated, not typed in.
    SELECT AVG(salary), COUNT(*)
    INTO   v_avg_salary, v_staff
    FROM   employees
    WHERE  department = r_dept.department_name;

    IF v_staff = 0 THEN
      -- AVG is NULL here, so there is nothing to compare against
      DBMS_OUTPUT.PUT_LINE('  No staff in this department');
    ELSE
      DBMS_OUTPUT.PUT_LINE('  Average salary: ' ||
                           TO_CHAR(v_avg_salary, 'FM999,999,990.00'));
      v_listed := 0;

      -- The department name and its average are passed as the two parameters
      FOR r_emp IN c_staff(r_dept.department_name, v_avg_salary) LOOP
        v_listed := v_listed + 1;
        DBMS_OUTPUT.PUT_LINE('  ' || r_emp.full_name ||
                             ' | Salary: ' ||
                             TO_CHAR(r_emp.salary, 'FM999,999,990.00') ||
                             ' | Above average by: ' ||
                             TO_CHAR(r_emp.salary - v_avg_salary, 'FM999,999,990.00'));
      END LOOP;

      -- e.g. a one-person department: nobody can be above their own average
      IF v_listed = 0 THEN
        DBMS_OUTPUT.PUT_LINE('  No employees above the average');
      END IF;

      v_total := v_total + v_listed;
    END IF;

    DBMS_OUTPUT.PUT_LINE('');
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('Total employees listed across all departments: ' || v_total);
END;
/















-- ============================================
-- TASK E1: Cursor Variable (SYS_REFCURSOR) - One Cursor, Three Reports
-- Student: Obay Eljinaid | ID: 28801
-- ============================================
-- A cursor variable is not tied to one query: the query is chosen at
-- run time with OPEN ... FOR. One common loop then prints any of the reports.
-- Run 4 times, changing v_report: 'HONOURS', 'PROBATION', 'NEW_INTAKE', 'XYZ'
SET SERVEROUTPUT ON

DECLARE
  v_report   VARCHAR2(20) := 'HONOURS';   -- <== change this for each run

  c_report   SYS_REFCURSOR;               -- the cursor variable

  -- All three queries return the same four columns, so one record
  -- (built from %TYPE fields) can receive a row from any of them
  TYPE t_student_rec IS RECORD (
    student_id       students.student_id%TYPE,
    full_name        VARCHAR2(101),        -- first_name + space + last_name
    gpa              students.gpa%TYPE,
    enrollment_date  students.enrollment_date%TYPE
  );
  r_student  t_student_rec;
BEGIN
  -- Choose which query the cursor variable is opened for
  IF v_report = 'HONOURS' THEN
    OPEN c_report FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM   students
      WHERE  gpa >= 3.7
      ORDER  BY gpa DESC;                  -- highest GPA first
  ELSIF v_report = 'PROBATION' THEN
    OPEN c_report FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM   students
      WHERE  gpa < 3.0
      ORDER  BY gpa ASC;                   -- lowest GPA first
  ELSIF v_report = 'NEW_INTAKE' THEN
    OPEN c_report FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM   students
      WHERE  enrollment_date >= DATE '2024-09-01'
      ORDER  BY enrollment_date DESC;      -- most recent first
  ELSE
    -- unknown value: the cursor is never opened
    DBMS_OUTPUT.PUT_LINE('Unknown report type');
  END IF;

  -- Only fetch if one of the branches above actually opened the cursor
  IF c_report%ISOPEN THEN
    DBMS_OUTPUT.PUT_LINE('=== ' || v_report || ' REPORT ===');

    -- One common loop, whichever query was opened
    LOOP
      FETCH c_report INTO r_student;
      EXIT WHEN c_report%NOTFOUND;

      DBMS_OUTPUT.PUT_LINE(r_student.student_id || ' | ' ||
                           r_student.full_name || ' | GPA ' ||
                           TO_CHAR(r_student.gpa, 'FM0.00') || ' | Enrolled ' ||
                           TO_CHAR(r_student.enrollment_date, 'YYYY-MM-DD'));
    END LOOP;

    -- %ROWCOUNT must be read before CLOSE
    DBMS_OUTPUT.PUT_LINE('Rows returned: ' || c_report%ROWCOUNT);

    CLOSE c_report;
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    -- close the cursor variable if an error left it open
    IF c_report%ISOPEN THEN
      CLOSE c_report;
    END IF;
    DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
END;
/












-- ============================================
-- TASK F1: Score Curve for Course 101 - FOR UPDATE and WHERE CURRENT OF
-- Student: Obay Eljinaid | ID: 28801
-- ============================================
-- Adds 3 points (capped at 100) to every graded score below 80 in
-- course 101 and recalculates the letter grade.
SET SERVEROUTPUT ON

DECLARE
  -- FOR UPDATE locks the selected rows as soon as the cursor is opened.
  -- It protects against another session changing or deleting these rows
  -- between the moment we fetch them and the moment we update them
  -- (a "lost update"). Other sessions that try to modify them must wait.
  -- The row locks are released only when the transaction ends, that is
  -- at COMMIT or ROLLBACK - not when the cursor is closed.
  CURSOR c_curve IS
    SELECT student_id, score, grade
    FROM   enrollments
    WHERE  course_id = 101
    AND    score IS NOT NULL          -- graded enrollments only
    AND    score < 80
    FOR UPDATE OF score, grade;

  v_new_score  enrollments.score%TYPE;
  v_new_grade  enrollments.grade%TYPE;
  v_curved     PLS_INTEGER := 0;      -- number of enrollments curved
BEGIN
  -- Cursor FOR loop: opens, fetches and closes the cursor automatically
  FOR r_enr IN c_curve LOOP
    -- 3 extra points, never above 100
    v_new_score := LEAST(r_enr.score + 3, 100);

    -- grade scale from Assignment 2
    v_new_grade := CASE
                     WHEN v_new_score >= 90 THEN 'A'
                     WHEN v_new_score >= 80 THEN 'B'
                     WHEN v_new_score >= 70 THEN 'C'
                     WHEN v_new_score >= 60 THEN 'D'
                     ELSE 'F'
                   END;

    -- WHERE CURRENT OF updates exactly the row the cursor is on now,
    -- so there is no need to repeat the student_id / course_id condition
    UPDATE enrollments
    SET    score = v_new_score,
           grade = v_new_grade
    WHERE  CURRENT OF c_curve;

    v_curved := v_curved + 1;

    DBMS_OUTPUT.PUT_LINE('Student ' || r_enr.student_id || ': ' ||
                         TO_CHAR(r_enr.score, 'FM990.0') ||
                         ' (' || r_enr.grade || ') -> ' ||
                         TO_CHAR(v_new_score, 'FM990.0') ||
                         ' (' || v_new_grade || ')');
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('Enrollments curved: ' || v_curved);

  -- ROLLBACK undoes every update and releases the row locks, so the lab
  -- data stays unchanged. COMMIT would have made the curved scores and
  -- grades permanent (and would also have released the locks).
  ROLLBACK;
  DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/












-- ============================================
-- TASK G1: Computer Science Course Performance Report
-- Student: Obay Eljinaid | ID: 28801
-- ============================================
-- Outer cursor: explicit OPEN / FETCH / CLOSE over the Computer Science
-- courses. Inner cursor: parameterized, processed with a cursor FOR loop.
-- Every figure is computed inside the loops - no aggregate query is used.
SET SERVEROUTPUT ON

DECLARE
  -- Outer cursor: Computer Science courses in course_code order
  CURSOR c_course IS
    SELECT course_id, course_code, course_name, instructor, max_students
    FROM   courses
    WHERE  department = 'Computer Science'
    ORDER  BY course_code;

  -- Inner cursor: the enrollments of one course
  CURSOR c_enr (p_course_id courses.course_id%TYPE) IS
    SELECT s.first_name || ' ' || s.last_name AS full_name,
           e.score
    FROM   enrollments e
    JOIN   students s ON s.student_id = e.student_id
    WHERE  e.course_id = p_course_id
    ORDER  BY e.score DESC NULLS LAST;

  r_course  c_course%ROWTYPE;

  -- per-course figures (reset for every course)
  v_enrolled  PLS_INTEGER;
  v_graded    PLS_INTEGER;
  v_sum       NUMBER;
  v_min       enrollments.score%TYPE;
  v_max       enrollments.score%TYPE;
  v_avg       NUMBER;
  v_label     VARCHAR2(20);
  v_below     PLS_INTEGER;            -- below-average students in this course

  -- summary figures (kept across all courses)
  v_courses      PLS_INTEGER := 0;
  v_total_below  PLS_INTEGER := 0;
  v_best_avg     NUMBER;              -- highest course average so far
  v_best_course  VARCHAR2(120);       -- its code and name
BEGIN
  DBMS_OUTPUT.PUT_LINE('===== COMPUTER SCIENCE COURSE PERFORMANCE REPORT =====');

  OPEN c_course;
  LOOP
    FETCH c_course INTO r_course;
    EXIT WHEN c_course%NOTFOUND;

    -- reset the per-course figures
    v_enrolled := 0;
    v_graded   := 0;
    v_sum      := 0;
    v_min      := NULL;
    v_max      := NULL;
    v_avg      := NULL;

    -- Pass 1: count, sum, minimum and maximum for this course
    FOR r_enr IN c_enr(r_course.course_id) LOOP
      v_enrolled := v_enrolled + 1;

      IF r_enr.score IS NOT NULL THEN
        v_graded := v_graded + 1;
        v_sum    := v_sum + r_enr.score;

        -- first graded score, or a new lowest / highest
        IF v_min IS NULL OR r_enr.score < v_min THEN
          v_min := r_enr.score;
        END IF;
        IF v_max IS NULL OR r_enr.score > v_max THEN
          v_max := r_enr.score;
        END IF;
      END IF;
    END LOOP;

    -- the average only exists when something is graded
    IF v_graded > 0 THEN
      v_avg := v_sum / v_graded;
    END IF;

    -- label the course by its average
    v_label := CASE
                 WHEN v_graded = 0 THEN 'No results yet'
                 WHEN v_avg >= 85  THEN 'Strong'
                 WHEN v_avg >= 75  THEN 'Satisfactory'
                 ELSE 'Needs Attention'
               END;

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE(r_course.course_code || ' - ' || r_course.course_name);
    DBMS_OUTPUT.PUT_LINE('  Instructor: ' || r_course.instructor);
    DBMS_OUTPUT.PUT_LINE('  Enrolled:   ' || v_enrolled || ' / ' || r_course.max_students);
    DBMS_OUTPUT.PUT_LINE('  Graded:     ' || v_graded);

    IF v_graded > 0 THEN
      DBMS_OUTPUT.PUT_LINE('  Min: ' || TO_CHAR(v_min, 'FM990.0') ||
                           ' | Max: ' || TO_CHAR(v_max, 'FM990.0') ||
                           ' | Average: ' || TO_CHAR(v_avg, 'FM990.0'));
    END IF;

    DBMS_OUTPUT.PUT_LINE('  Label:      ' || v_label);

    -- Pass 2: the average is only known after pass 1, so the same cursor
    -- is opened again to list the students scoring below it
    v_below := 0;
    IF v_graded > 0 THEN
      DBMS_OUTPUT.PUT_LINE('  Below course average:');
      FOR r_enr IN c_enr(r_course.course_id) LOOP
        IF r_enr.score < v_avg THEN       -- NULL scores never pass this test
          v_below := v_below + 1;
          DBMS_OUTPUT.PUT_LINE('    - ' || r_enr.full_name ||
                               ' (' || TO_CHAR(r_enr.score, 'FM990.0') || ')');
        END IF;
      END LOOP;

      IF v_below = 0 THEN
        DBMS_OUTPUT.PUT_LINE('    None');
      END IF;

      -- keep track of the course with the highest average
      IF v_best_avg IS NULL OR v_avg > v_best_avg THEN
        v_best_avg    := v_avg;
        v_best_course := r_course.course_code || ' - ' || r_course.course_name;
      END IF;
    END IF;

    v_total_below := v_total_below + v_below;
  END LOOP;

  -- %ROWCOUNT = number of courses fetched; must be read before CLOSE
  v_courses := c_course%ROWCOUNT;
  CLOSE c_course;

  -- summary
  DBMS_OUTPUT.PUT_LINE('');
  DBMS_OUTPUT.PUT_LINE('===== SUMMARY =====');
  DBMS_OUTPUT.PUT_LINE('Courses processed: ' || v_courses);
  IF v_best_avg IS NOT NULL THEN
    DBMS_OUTPUT.PUT_LINE('Highest average:   ' || v_best_course ||
                         ' (' || TO_CHAR(v_best_avg, 'FM990.0') || ')');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Highest average:   no graded courses');
  END IF;
  DBMS_OUTPUT.PUT_LINE('Below-average students found: ' || v_total_below);
EXCEPTION
  WHEN OTHERS THEN
    -- the explicit outer cursor must be closed if an error left it open
    -- (the inner cursor FOR loop closes itself automatically)
    IF c_course%ISOPEN THEN
      CLOSE c_course;
    END IF;
    DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
END;
/