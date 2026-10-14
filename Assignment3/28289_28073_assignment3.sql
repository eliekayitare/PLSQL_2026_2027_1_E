-- ###########################################################################
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 3: Cursors and Advanced Data Processing (Group Assignment)
-- Students: Kavumbagu Nicolas (28289) and Keza Edwina (28073)
-- Schema  : lecturer @ XEPDB1  (STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, DEPARTMENTS)
--
-- HOW TO RUN: open this file in SQL Developer and press F5 (Run Script).
--
-- NOTE ON IDs: the blocks use the IDs written in the brief (courses 101-115, course 105,
-- student 1050, ...). On a fresh lab database those rows exist. On the database used for
-- the screenshots the sequences had been used before, so the same rows are stored under
-- other IDs (courses 121-135, students 1061-1110). Blocks that look up a missing ID
-- print a "not found" line instead of failing. See the Challenges in the README/report.
-- ###########################################################################

SET SERVEROUTPUT ON SIZE UNLIMITED



-- ===========================================
-- TASK A1: SQL Recap - Students with an average score of 85 or above
-- Student: Kavumbagu Nicolas, Keza Edwina | ID: 28289, 28073
-- ===========================================
-- Approach: join STUDENTS to ENROLLMENTS, keep only graded rows (score IS NOT NULL),
-- group per student, keep groups with AVG >= 85 using HAVING (a filter on the
-- aggregated value, so it cannot go in WHERE), and rank with the analytic RANK().
-- RANK() is evaluated after GROUP BY / HAVING, so it ranks the surviving students.
SELECT s.first_name || ' ' || s.last_name AS full_name,
COUNT(e.score) AS graded_courses,
ROUND(AVG(e.score), 1) AS avg_score,
MAX(e.score) AS highest_score,
RANK() OVER (ORDER BY ROUND(AVG(e.score), 1) DESC) AS score_rank
FROM   students s
JOIN   enrollments e ON e.student_id = s.student_id
WHERE  e.score IS NOT NULL
GROUP  BY s.student_id, s.first_name, s.last_name
HAVING AVG(e.score) >= 85
ORDER  BY score_rank, full_name;


-- ===========================================
-- TASK A2: PL/SQL Fundamentals - Course demand report (no cursors)
-- Student: Kavumbagu Nicolas, Keza Edwina | ID: 28289, 28073
-- ===========================================
-- Approach: numeric FOR loop over course_id 101 to 115. Each pass runs two SELECT INTO
-- statements (course data, then enrollment count), computes the fill rate, labels
-- it with CASE and counts the labels with IF / ELSIF. A course ID that does not exist
-- raises NO_DATA_FOUND, which is caught inside the loop so the other courses still print.
DECLARE
  v_code      courses.course_code%TYPE;
  v_credits   courses.credits%TYPE;
  v_max       courses.max_students%TYPE;
  v_enrolled  NUMBER;
  v_fill      NUMBER;            -- exact fill rate, used for the label
  v_label     VARCHAR2(20);
  v_low       NUMBER := 0;
  v_moderate  NUMBER := 0;
  v_high      NUMBER := 0;
BEGIN
  FOR i IN 101 .. 115 LOOP
   BEGIN
    SELECT course_code, credits, max_students
    INTO   v_code, v_credits, v_max
    FROM   courses
    WHERE  course_id = i;

    SELECT COUNT(*) INTO v_enrolled
    FROM   enrollments
    WHERE  course_id = i;

    v_fill := v_enrolled / v_max * 100;

    -- label from the exact value, so 19.96 is still "Low Demand" even though it prints as 20.0
    v_label := CASE
                 WHEN v_fill < 20 THEN 'Low Demand'
                 WHEN v_fill < 50 THEN 'Moderate Demand'
                 ELSE 'High Demand'
               END;

    IF v_label = 'Low Demand' THEN
      v_low := v_low + 1;
    ELSIF v_label = 'Moderate Demand' THEN
      v_moderate := v_moderate + 1;
    ELSE
      v_high := v_high + 1;
    END IF;

    DBMS_OUTPUT.PUT_LINE(RPAD(v_code, 9) || ' | Credits: ' || v_credits
      || ' | Enrolled: ' || LPAD(v_enrolled, 2) || '/' || LPAD(v_max, 2)
      || ' | Fill rate: ' || LPAD(TO_CHAR(ROUND(v_fill, 1), 'FM990.0'), 5) || '%'
      || ' | ' || v_label);
   EXCEPTION
     WHEN NO_DATA_FOUND THEN
       DBMS_OUTPUT.PUT_LINE('Course ' || i || ' not found in COURSES');
   END;
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('-----------------------------------------');
  DBMS_OUTPUT.PUT_LINE('Low Demand courses     : ' || v_low);
  DBMS_OUTPUT.PUT_LINE('Moderate Demand courses: ' || v_moderate);
  DBMS_OUTPUT.PUT_LINE('High Demand courses    : ' || v_high);
END;
/


-- ===========================================
-- TASK B1: Implicit Cursor - SQL%FOUND and SQL%ROWCOUNT
-- Student: Kavumbagu Nicolas, Keza Edwina | ID: 28289, 28073
-- ===========================================
-- Approach: one UPDATE; the Mathematics courses are found with a subquery on
-- COURSES.department, so no course ID is typed. SQL%ROWCOUNT is copied into a
-- variable on the very next line, because every later SQL statement would
-- overwrite the implicit cursor attributes.
DECLARE
  v_rows NUMBER;
BEGIN
  UPDATE enrollments
  SET    status = 'Completed'
  WHERE  score IS NOT NULL
  AND    course_id IN (SELECT course_id FROM courses WHERE department = 'Mathematics');

  v_rows := SQL%ROWCOUNT;

  IF SQL%FOUND THEN
    DBMS_OUTPUT.PUT_LINE(v_rows || ' enrollment(s) marked as Completed');
  ELSE
    DBMS_OUTPUT.PUT_LINE('No enrollments updated');
  END IF;

  -- COMMIT would have made the new status permanent for every user and released the
  -- row locks. We want the lab data unchanged, so we undo the change instead.
  ROLLBACK;
  DBMS_OUTPUT.PUT_LINE('Changes rolled back');
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE;
END;
/


-- ===========================================
-- TASK B2 (Run 1): SQL%NOTFOUND - enrollment that does not exist
-- Student: Kavumbagu Nicolas, Keza Edwina | ID: 28289, 28073
-- ===========================================
-- Run 1: student 1050 with course 999 (a course that does not exist).
DECLARE
  v_student_id enrollments.student_id%TYPE;
  v_course_id  enrollments.course_id%TYPE;
BEGIN
  v_student_id := 1050;
  v_course_id  := 999;

  DELETE FROM enrollments
  WHERE  student_id = v_student_id
  AND    course_id  = v_course_id;

  IF SQL%NOTFOUND THEN
    DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id
                         || ' in course ' || v_course_id);
  ELSE
    DBMS_OUTPUT.PUT_LINE('Enrollment removed');
  END IF;

  -- Why SQL%ISOPEN is always FALSE: Oracle opens the implicit cursor, runs the
  -- statement and closes the cursor automatically before control returns to our
  -- code, so by the time we can test the attribute the cursor is already closed.
  IF SQL%ISOPEN THEN
    DBMS_OUTPUT.PUT_LINE('SQL%ISOPEN = TRUE');
  ELSE
    DBMS_OUTPUT.PUT_LINE('SQL%ISOPEN = FALSE');
  END IF;

  -- COMMIT would have made the delete permanent; ROLLBACK keeps the lab data intact.
  ROLLBACK;
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE;
END;
/

-- ===========================================
-- TASK B2 (Run 2): SQL%NOTFOUND - enrollment that exists
-- Student: Kavumbagu Nicolas, Keza Edwina | ID: 28289, 28073
-- ===========================================
-- Run 2: same block as run 1 but with student 1050 and course 105.
DECLARE
  v_student_id enrollments.student_id%TYPE;
  v_course_id  enrollments.course_id%TYPE;
BEGIN
  v_student_id := 1050;
  v_course_id  := 105;

  DELETE FROM enrollments
  WHERE  student_id = v_student_id
  AND    course_id  = v_course_id;

  IF SQL%NOTFOUND THEN
    DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id
                         || ' in course ' || v_course_id);
  ELSE
    DBMS_OUTPUT.PUT_LINE('Enrollment removed');
  END IF;

  -- SQL%ISOPEN is FALSE here too (see run 1): the implicit cursor is closed by Oracle.
  IF SQL%ISOPEN THEN
    DBMS_OUTPUT.PUT_LINE('SQL%ISOPEN = TRUE');
  ELSE
    DBMS_OUTPUT.PUT_LINE('SQL%ISOPEN = FALSE');
  END IF;

  -- COMMIT would have made the delete permanent; ROLLBACK brings the row back.
  ROLLBACK;
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE;
END;
/


-- ===========================================
-- TASK C1: Explicit Cursor with OPEN-FETCH-CLOSE and %ROWTYPE
-- Student: Kavumbagu Nicolas, Keza Edwina | ID: 28289, 28073
-- ===========================================
-- Approach: the four required columns are selected in the cursor; the full name is an
-- alias so the %ROWTYPE record gets a field called full_name. The cohort average is
-- built inside the loop (running sum / running count) instead of calling AVG.
DECLARE
  CURSOR c_cohort IS
    SELECT student_id,
           first_name || ' ' || last_name AS full_name,
           email,
           gpa
    FROM   students
    WHERE  enrollment_date = DATE '2024-09-01'
    ORDER  BY gpa DESC, student_id;

  v_row     c_cohort%ROWTYPE;
  v_total   NUMBER := 0;
  v_gpa_sum NUMBER := 0;
BEGIN
  OPEN c_cohort;
  LOOP
    FETCH c_cohort INTO v_row;
    EXIT WHEN c_cohort%NOTFOUND;

    v_total   := v_total + 1;
    v_gpa_sum := v_gpa_sum + v_row.gpa;

    DBMS_OUTPUT.PUT_LINE(v_total || '. ' || v_row.full_name || ' (' || v_row.student_id
                         || ') | ' || v_row.email
                         || ' | GPA ' || TO_CHAR(v_row.gpa, 'FM0.0'));
  END LOOP;
  CLOSE c_cohort;

  DBMS_OUTPUT.PUT_LINE('Total students in the cohort: ' || v_total);
  IF v_total > 0 THEN
    DBMS_OUTPUT.PUT_LINE('Average GPA of the cohort: '
                         || TO_CHAR(ROUND(v_gpa_sum / v_total, 2), 'FM0.00'));
  ELSE
    DBMS_OUTPUT.PUT_LINE('Average GPA of the cohort: no students');
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    -- an explicit cursor must never stay open after an error
    IF c_cohort%ISOPEN THEN
      CLOSE c_cohort;
    END IF;
    RAISE;
END;
/


-- ===========================================
-- TASK C2: Cursor Attributes (%ISOPEN, %ROWCOUNT, %NOTFOUND)
-- Student: Kavumbagu Nicolas, Keza Edwina | ID: 28289, 28073
-- ===========================================
-- Approach: %ROWCOUNT is the only counter. It numbers each printed line and it ends the
-- loop (EXIT WHEN %ROWCOUNT = 5). %NOTFOUND still protects the loop in case the table
-- had fewer than 5 rows.
DECLARE
  CURSOR c_emp IS
    SELECT employee_id, first_name, last_name, job_title, salary
    FROM   employees
    ORDER  BY salary DESC, employee_id;

  v_emp c_emp%ROWTYPE;

  PROCEDURE show_state(p_when VARCHAR2) IS
  BEGIN
    IF c_emp%ISOPEN THEN
      DBMS_OUTPUT.PUT_LINE('Cursor state ' || p_when || ': OPEN');
    ELSE
      DBMS_OUTPUT.PUT_LINE('Cursor state ' || p_when || ': CLOSED');
    END IF;
  END show_state;
BEGIN
  show_state('before OPEN');
  OPEN c_emp;
  show_state('after OPEN');

  LOOP
    FETCH c_emp INTO v_emp;
    EXIT WHEN c_emp%NOTFOUND;

    DBMS_OUTPUT.PUT_LINE(c_emp%ROWCOUNT || '. ' || v_emp.first_name || ' ' || v_emp.last_name
                         || ' (' || v_emp.job_title || ') - salary '
                         || TO_CHAR(v_emp.salary, 'FM999,999.00'));

    EXIT WHEN c_emp%ROWCOUNT = 5;
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('%ROWCOUNT after the loop: ' || c_emp%ROWCOUNT);
  -- %ROWCOUNT counts the rows FETCHED SO FAR by this cursor, not the rows the query
  -- could return. We stopped after 5 fetches, so it is 5 even though EMPLOYEES has 40 rows.
  CLOSE c_emp;
  show_state('after CLOSE');
EXCEPTION
  WHEN OTHERS THEN
    IF c_emp%ISOPEN THEN
      CLOSE c_emp;
    END IF;
    RAISE;
END;
/


-- ===========================================
-- TASK D1: Parameterised Cursor + Cursor FOR Loop - Course Roster
-- Student: Kavumbagu Nicolas, Keza Edwina | ID: 28289, 28073
-- ===========================================
-- Approach: one cursor with the parameter p_course_id; a small local procedure runs a
-- cursor FOR loop with it and prints the roster of courses 101, 103 and 110.
-- ORDER BY score DESC NULLS LAST puts ungraded students at the bottom. A course ID
-- that does not exist prints a "not found" line.
DECLARE
CURSOR c_roster (p_course_id courses.course_id%TYPE) IS
SELECT s.first_name || ' ' || s.last_name AS full_name,
e.score,
e.grade
FROM enrollments e
JOIN students s ON s.student_id = e.student_id
WHERE e.course_id = p_course_id
ORDER  BY e.score DESC NULLS LAST, s.last_name, s.first_name;

PROCEDURE print_roster(p_course_id courses.course_id%TYPE) IS
v_course_name courses.course_name%TYPE;
v_students NUMBER := 0;
v_graded NUMBER := 0;
v_score_sum NUMBER := 0;
BEGIN
SELECT course_name
INTO v_course_name
FROM courses
WHERE course_id = p_course_id;

DBMS_OUTPUT.PUT_LINE('=== ' || v_course_name || ' (course ' || p_course_id || ') ===');
FOR r IN c_roster(p_course_id) LOOP
v_students := v_students + 1;
IF r.score IS NULL THEN
DBMS_OUTPUT.PUT_LINE('  ' || RPAD(r.full_name, 20) || ' Not graded');
ELSE
v_graded    := v_graded + 1;
v_score_sum := v_score_sum + r.score;
DBMS_OUTPUT.PUT_LINE('  ' || RPAD(r.full_name, 20) || ' '
|| LPAD(TO_CHAR(r.score, 'FM990.0'), 5) || ' (' || r.grade || ')');
END IF;
END LOOP;
IF v_students = 0 THEN
DBMS_OUTPUT.PUT_LINE('  No students enrolled');
ELSIF v_graded = 0 THEN
DBMS_OUTPUT.PUT_LINE('  Students: ' || v_students || ' | Graded: 0 | Average: no graded scores');
ELSE
DBMS_OUTPUT.PUT_LINE('  Students: ' || v_students || ' | Graded: ' || v_graded
|| ' | Average of graded scores: ' || TO_CHAR(ROUND(v_score_sum / v_graded, 1), 'FM990.0'));
END IF;
DBMS_OUTPUT.PUT_LINE(' ');
EXCEPTION
WHEN NO_DATA_FOUND THEN
DBMS_OUTPUT.PUT_LINE('Course ' || p_course_id || ' not found in COURSES');
END print_roster;
BEGIN
print_roster(101);
print_roster(103);
print_roster(110);
END;
/


-- ===========================================
-- TASK D2: Nested Cursors with Two Parameters - Staff above their department average
-- Student: Kavumbagu Nicolas, Keza Edwina | ID: 28289, 28073
-- ===========================================
-- Approach: the outer cursor FOR loop walks DEPARTMENTS. For each department one query
-- gets the head-count and the average salary (EMPLOYEES stores the department NAME in
-- its department column). That average is then passed as p_min_salary to the second
-- cursor, together with p_department.
DECLARE
CURSOR c_dept IS
SELECT department_id, department_name
FROM departments
ORDER BY department_id;

CURSOR c_above (p_department employees.department%TYPE,
p_min_salary employees.salary%TYPE) IS
SELECT first_name || ' ' || last_name AS full_name,
salary
FROM employees
WHERE department = p_department
AND salary > p_min_salary
ORDER BY salary DESC, employee_id;

v_staff NUMBER;
v_avg NUMBER;
v_listed NUMBER;
v_total NUMBER := 0;
BEGIN
FOR d IN c_dept LOOP
SELECT COUNT(*), AVG(salary)
INTO v_staff, v_avg
FROM employees
WHERE department = d.department_name;

DBMS_OUTPUT.PUT_LINE('=== ' || d.department_name || ' ===');

IF v_staff = 0 THEN
DBMS_OUTPUT.PUT_LINE('  No staff in this department');
ELSE
DBMS_OUTPUT.PUT_LINE('  Average salary: ' || TO_CHAR(v_avg, 'FM999,990.00')
|| ' (' || v_staff || ' staff)');
v_listed := 0;
FOR e IN c_above(d.department_name, v_avg) LOOP
v_listed := v_listed + 1;
DBMS_OUTPUT.PUT_LINE('  ' || RPAD(e.full_name, 18) || ' salary '
|| LPAD(TO_CHAR(e.salary, 'FM999,990.00'), 10) || ' | above average by ' 
|| TO_CHAR(e.salary - v_avg, 'FM999,990.00'));
END LOOP;
IF v_listed = 0 THEN
DBMS_OUTPUT.PUT_LINE('  Nobody earns more than the department average');
END IF;
v_total := v_total + v_listed;
END IF;
END LOOP;

DBMS_OUTPUT.PUT_LINE('Total employees listed across all departments: ' || v_total);
END;
/


-- ===========================================
-- TASK E1 (run 1 of 4): HONOURS report (GPA 3.7 or above)
-- Student: Kavumbagu Nicolas, Keza Edwina | ID: 28289, 28073
-- ===========================================
-- The same block is run four times. Only the value of the substitution variable
-- report_type changes (HONOURS, PROBATION, NEW_INTAKE and an unknown value), which is
-- the value assigned to v_report. Each run is a copy of the block under its own header.
-- Approach: one SYS_REFCURSOR is opened FOR a different query depending on v_report, then
-- one common loop fetches and prints whatever was opened. The fetched rows go into a record
-- type whose fields use %TYPE. An unknown report type never opens the cursor, so the
-- fetch loop is guarded with %ISOPEN. %ROWCOUNT is read before CLOSE.
DEFINE report_type = HONOURS
DECLARE
TYPE t_student IS RECORD (
student_id students.student_id%TYPE,
full_name VARCHAR2(101),
gpa students.gpa%TYPE,
enrollment_date students.enrollment_date%TYPE);
v_row t_student;
v_cur SYS_REFCURSOR;
v_report VARCHAR2(20) := UPPER('&report_type');
BEGIN
DBMS_OUTPUT.PUT_LINE('Report requested: ' || v_report);

IF v_report = 'HONOURS' THEN
OPEN v_cur FOR
SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
FROM students
WHERE  gpa >= 3.7
ORDER BY gpa DESC, student_id;
ELSIF v_report = 'PROBATION' THEN
OPEN v_cur FOR
SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
FROM students
WHERE gpa < 3.0
ORDER  BY gpa ASC, student_id;
ELSIF v_report = 'NEW_INTAKE' THEN
OPEN v_cur FOR
SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
FROM students
WHERE  enrollment_date >= DATE '2024-09-01'
ORDER  BY enrollment_date DESC, student_id;
ELSE
DBMS_OUTPUT.PUT_LINE('Unknown report type');
END IF;

IF v_cur%ISOPEN THEN
LOOP
FETCH v_cur INTO v_row;
EXIT WHEN v_cur%NOTFOUND;
DBMS_OUTPUT.PUT_LINE(v_cur%ROWCOUNT || '. ' || v_row.student_id || ' | '
|| RPAD(v_row.full_name, 18) || ' | GPA '
|| TO_CHAR(v_row.gpa, 'FM0.0') || ' | enrolled '
|| TO_CHAR(v_row.enrollment_date, 'YYYY-MM-DD'));
END LOOP;
DBMS_OUTPUT.PUT_LINE('Rows returned: ' || v_cur%ROWCOUNT);
CLOSE v_cur;
END IF;
EXCEPTION
WHEN OTHERS THEN
IF v_cur%ISOPEN THEN
CLOSE v_cur;
END IF;
RAISE;
END;
/


-- ===========================================
-- TASK E1 (run 2 of 4): PROBATION report (GPA below 3.0)
-- Student: Kavumbagu Nicolas, Keza Edwina | ID: 28289, 28073
-- ===========================================
-- Approach: one SYS_REFCURSOR is opened FOR a different query depending on v_report, then
-- one common loop fetches and prints whatever was opened. The fetched rows go into a record
-- type whose fields use %TYPE. An unknown report type never opens the cursor, so the
-- fetch loop is guarded with %ISOPEN. %ROWCOUNT is read before CLOSE.
DEFINE report_type = PROBATION
DECLARE
  TYPE t_student IS RECORD (
    student_id      students.student_id%TYPE,
    full_name       VARCHAR2(101),
    gpa             students.gpa%TYPE,
    enrollment_date students.enrollment_date%TYPE
  );
  v_row    t_student;
  v_cur    SYS_REFCURSOR;
  v_report VARCHAR2(20) := UPPER('&report_type');
BEGIN
  DBMS_OUTPUT.PUT_LINE('Report requested: ' || v_report);

  IF v_report = 'HONOURS' THEN
    OPEN v_cur FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM   students
      WHERE  gpa >= 3.7
      ORDER  BY gpa DESC, student_id;
  ELSIF v_report = 'PROBATION' THEN
    OPEN v_cur FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM   students
      WHERE  gpa < 3.0
      ORDER  BY gpa ASC, student_id;
  ELSIF v_report = 'NEW_INTAKE' THEN
    OPEN v_cur FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM   students
      WHERE  enrollment_date >= DATE '2024-09-01'
      ORDER  BY enrollment_date DESC, student_id;
  ELSE
    DBMS_OUTPUT.PUT_LINE('Unknown report type');
  END IF;

  IF v_cur%ISOPEN THEN
    LOOP
      FETCH v_cur INTO v_row;
      EXIT WHEN v_cur%NOTFOUND;
      DBMS_OUTPUT.PUT_LINE(v_cur%ROWCOUNT || '. ' || v_row.student_id || ' | '
                           || RPAD(v_row.full_name, 18) || ' | GPA '
                           || TO_CHAR(v_row.gpa, 'FM0.0') || ' | enrolled '
                           || TO_CHAR(v_row.enrollment_date, 'YYYY-MM-DD'));
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('Rows returned: ' || v_cur%ROWCOUNT);
    CLOSE v_cur;
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    IF v_cur%ISOPEN THEN
      CLOSE v_cur;
    END IF;
    RAISE;
END;
/


-- ===========================================
-- TASK E1 (run 3 of 4): NEW_INTAKE report (enrolled on or after 2024-09-01)
-- Student: Kavumbagu Nicolas, Keza Edwina | ID: 28289, 28073
-- ===========================================
-- Approach: one SYS_REFCURSOR is opened FOR a different query depending on v_report, then
-- one common loop fetches and prints whatever was opened. The fetched rows go into a record
-- type whose fields use %TYPE. An unknown report type never opens the cursor, so the
-- fetch loop is guarded with %ISOPEN. %ROWCOUNT is read before CLOSE.
DEFINE report_type = NEW_INTAKE
DECLARE
  TYPE t_student IS RECORD (
    student_id      students.student_id%TYPE,
    full_name       VARCHAR2(101),
    gpa             students.gpa%TYPE,
    enrollment_date students.enrollment_date%TYPE
  );
  v_row    t_student;
  v_cur    SYS_REFCURSOR;
  v_report VARCHAR2(20) := UPPER('&report_type');
BEGIN
  DBMS_OUTPUT.PUT_LINE('Report requested: ' || v_report);

  IF v_report = 'HONOURS' THEN
    OPEN v_cur FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM   students
      WHERE  gpa >= 3.7
      ORDER  BY gpa DESC, student_id;
  ELSIF v_report = 'PROBATION' THEN
    OPEN v_cur FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM   students
      WHERE  gpa < 3.0
      ORDER  BY gpa ASC, student_id;
  ELSIF v_report = 'NEW_INTAKE' THEN
    OPEN v_cur FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM   students
      WHERE  enrollment_date >= DATE '2024-09-01'
      ORDER  BY enrollment_date DESC, student_id;
  ELSE
    DBMS_OUTPUT.PUT_LINE('Unknown report type');
  END IF;

  IF v_cur%ISOPEN THEN
    LOOP
      FETCH v_cur INTO v_row;
      EXIT WHEN v_cur%NOTFOUND;
      DBMS_OUTPUT.PUT_LINE(v_cur%ROWCOUNT || '. ' || v_row.student_id || ' | '
                           || RPAD(v_row.full_name, 18) || ' | GPA '
                           || TO_CHAR(v_row.gpa, 'FM0.0') || ' | enrolled '
                           || TO_CHAR(v_row.enrollment_date, 'YYYY-MM-DD'));
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('Rows returned: ' || v_cur%ROWCOUNT);
    CLOSE v_cur;
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    IF v_cur%ISOPEN THEN
      CLOSE v_cur;
    END IF;
    RAISE;
END;
/


-- ===========================================
-- TASK E1 (run 4 of 4): unknown report type (cursor is never opened)
-- Student: Kavumbagu Nicolas, Keza Edwina | ID: 28289, 28073
-- ===========================================
-- Approach: one SYS_REFCURSOR is opened FOR a different query depending on v_report, then
-- one common loop fetches and prints whatever was opened. The fetched rows go into a record
-- type whose fields use %TYPE. An unknown report type never opens the cursor, so the
-- fetch loop is guarded with %ISOPEN. %ROWCOUNT is read before CLOSE.
DEFINE report_type = ARCHIVE
DECLARE
  TYPE t_student IS RECORD (
    student_id      students.student_id%TYPE,
    full_name       VARCHAR2(101),
    gpa             students.gpa%TYPE,
    enrollment_date students.enrollment_date%TYPE
  );
  v_row    t_student;
  v_cur    SYS_REFCURSOR;
  v_report VARCHAR2(20) := UPPER('&report_type');
BEGIN
  DBMS_OUTPUT.PUT_LINE('Report requested: ' || v_report);

  IF v_report = 'HONOURS' THEN
    OPEN v_cur FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM   students
      WHERE  gpa >= 3.7
      ORDER  BY gpa DESC, student_id;
  ELSIF v_report = 'PROBATION' THEN
    OPEN v_cur FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM   students
      WHERE  gpa < 3.0
      ORDER  BY gpa ASC, student_id;
  ELSIF v_report = 'NEW_INTAKE' THEN
    OPEN v_cur FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM   students
      WHERE  enrollment_date >= DATE '2024-09-01'
      ORDER  BY enrollment_date DESC, student_id;
  ELSE
    DBMS_OUTPUT.PUT_LINE('Unknown report type');
  END IF;

  IF v_cur%ISOPEN THEN
    LOOP
      FETCH v_cur INTO v_row;
      EXIT WHEN v_cur%NOTFOUND;
      DBMS_OUTPUT.PUT_LINE(v_cur%ROWCOUNT || '. ' || v_row.student_id || ' | '
                           || RPAD(v_row.full_name, 18) || ' | GPA '
                           || TO_CHAR(v_row.gpa, 'FM0.0') || ' | enrolled '
                           || TO_CHAR(v_row.enrollment_date, 'YYYY-MM-DD'));
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('Rows returned: ' || v_cur%ROWCOUNT);
    CLOSE v_cur;
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    IF v_cur%ISOPEN THEN
      CLOSE v_cur;
    END IF;
    RAISE;
END;
/


-- ===========================================
-- TASK F1: FOR UPDATE OF and WHERE CURRENT OF - Score curve for Introduction to Programming
-- Student: Kavumbagu Nicolas, Keza Edwina | ID: 28289, 28073
-- ===========================================
-- Approach: the cursor selects the graded course-101 enrollments below 80 and locks them with FOR UPDATE OF score, grade. The cursor
-- FOR loop adds 3 points (LEAST caps at 100), recalculates the letter with the
-- Assignment 2 scale and updates the row the cursor is on with WHERE CURRENT OF.
DECLARE
  CURSOR c_curve IS
    SELECT enrollment_id, student_id, score, grade
    FROM   enrollments
    WHERE  score IS NOT NULL
    AND    score < 80
    AND    course_id = 101
    ORDER  BY enrollment_id
    FOR UPDATE OF score, grade;

  v_new_score enrollments.score%TYPE;
  v_new_grade enrollments.grade%TYPE;
  v_curved    NUMBER := 0;
BEGIN
  FOR r IN c_curve LOOP
    v_new_score := LEAST(r.score + 3, 100);

    v_new_grade := CASE
                     WHEN v_new_score >= 90 THEN 'A'
                     WHEN v_new_score >= 80 THEN 'B'
                     WHEN v_new_score >= 70 THEN 'C'
                     WHEN v_new_score >= 60 THEN 'D'
                     ELSE 'F'
                   END;

    UPDATE enrollments
    SET    score = v_new_score,
           grade = v_new_grade
    WHERE  CURRENT OF c_curve;

    v_curved := v_curved + 1;
    DBMS_OUTPUT.PUT_LINE('Student ' || r.student_id || ': '
                         || TO_CHAR(r.score, 'FM990.0') || ' (' || r.grade || ') -> '
                         || TO_CHAR(v_new_score, 'FM990.0') || ' (' || v_new_grade || ')');
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('Enrollments curved: ' || v_curved);

  -- COMMIT would have saved the curved scores and released the locks; ROLLBACK undoes them.
  ROLLBACK;
  DBMS_OUTPUT.PUT_LINE('Changes rolled back');

  -- FOR UPDATE locks every selected row when the cursor is opened. It protects against
  -- another session changing (or deleting) those rows between our SELECT and our UPDATE,
  -- so the curve is applied to the values we just read (no lost update). The locks are
  -- released only when the transaction ends, i.e. at COMMIT or ROLLBACK (not at CLOSE).
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE;
END;
/


-- ===========================================
-- TASK G1: Combined Challenge - Computer Science Course Performance Report
-- Student: Kavumbagu Nicolas, Keza Edwina | ID: 28289, 28073
-- ===========================================
-- Approach: an explicit outer cursor (OPEN / FETCH / CLOSE) walks the Computer Science
-- courses in course_code order. For each course the parameterised inner cursor c_enr is
-- read twice with a cursor FOR loop: pass 1 gathers count, graded, min, max and sum; the
-- average is only known after pass 1, so pass 2 lists the students below it. No aggregate
-- query is used, every figure is calculated inside the loops.
DECLARE
  CURSOR c_course IS
    SELECT course_id, course_code, course_name, instructor, max_students
    FROM   courses
    WHERE  department = 'Computer Science'
    ORDER  BY course_code;

  v_course c_course%ROWTYPE;

  CURSOR c_enr (p_course_id courses.course_id%TYPE) IS
    SELECT s.first_name || ' ' || s.last_name AS full_name,
           e.score
    FROM   enrollments e
    JOIN   students s ON s.student_id = e.student_id
    WHERE  e.course_id = p_course_id
    ORDER  BY e.score DESC NULLS LAST, s.last_name;

  v_enrolled   NUMBER;
  v_graded     NUMBER;
  v_min_score  NUMBER;
  v_max_score  NUMBER;
  v_sum        NUMBER;
  v_avg        NUMBER;
  v_label      VARCHAR2(20);
  v_below      NUMBER;
  v_names      VARCHAR2(4000);

  v_courses    NUMBER := 0;
  v_total_below NUMBER := 0;
  v_best_avg   NUMBER;
  v_best_code  courses.course_code%TYPE;
  v_best_name  courses.course_name%TYPE;
BEGIN
  OPEN c_course;
  LOOP
    FETCH c_course INTO v_course;
    EXIT WHEN c_course%NOTFOUND;

    v_courses   := v_courses + 1;
    v_enrolled  := 0;
    v_graded    := 0;
    v_min_score := NULL;
    v_max_score := NULL;
    v_sum       := 0;
    v_avg       := NULL;
    v_below     := 0;
    v_names     := NULL;

    -- pass 1: count, graded, min, max, sum
    FOR r IN c_enr(v_course.course_id) LOOP
      v_enrolled := v_enrolled + 1;
      IF r.score IS NOT NULL THEN
        v_graded := v_graded + 1;
        v_sum    := v_sum + r.score;
        IF v_min_score IS NULL OR r.score < v_min_score THEN
          v_min_score := r.score;
        END IF;
        IF v_max_score IS NULL OR r.score > v_max_score THEN
          v_max_score := r.score;
        END IF;
      END IF;
    END LOOP;

    IF v_graded > 0 THEN
      v_avg := v_sum / v_graded;
    END IF;

    v_label := CASE
                 WHEN v_graded = 0 THEN 'No results yet'
                 WHEN v_avg >= 85  THEN 'Strong'
                 WHEN v_avg >= 75  THEN 'Satisfactory'
                 ELSE 'Needs Attention'
               END;

    -- pass 2: students strictly below the course average (ungraded students are skipped)
    IF v_graded > 0 THEN
      FOR r IN c_enr(v_course.course_id) LOOP
        IF r.score IS NOT NULL AND r.score < v_avg THEN
          v_below := v_below + 1;
          IF v_names IS NULL THEN
            v_names := r.full_name || ' (' || TO_CHAR(r.score, 'FM990.0') || ')';
          ELSE
            v_names := v_names || ', ' || r.full_name || ' (' || TO_CHAR(r.score, 'FM990.0') || ')';
          END IF;
        END IF;
      END LOOP;
    END IF;

    v_total_below := v_total_below + v_below;

    -- remember the course with the highest average (first one wins a tie)
    IF v_avg IS NOT NULL AND (v_best_avg IS NULL OR v_avg > v_best_avg) THEN
      v_best_avg  := v_avg;
      v_best_code := v_course.course_code;
      v_best_name := v_course.course_name;
    END IF;

    DBMS_OUTPUT.PUT_LINE('=== ' || v_course.course_code || ' - ' || v_course.course_name || ' ===');
    DBMS_OUTPUT.PUT_LINE('  Instructor : ' || v_course.instructor);
    DBMS_OUTPUT.PUT_LINE('  Enrolled   : ' || v_enrolled || ' of ' || v_course.max_students
                         || ' | Graded: ' || v_graded);
    IF v_graded > 0 THEN
      DBMS_OUTPUT.PUT_LINE('  Scores     : min ' || TO_CHAR(v_min_score, 'FM990.0')
                           || ' | max ' || TO_CHAR(v_max_score, 'FM990.0')
                           || ' | average ' || TO_CHAR(ROUND(v_avg, 2), 'FM990.00'));
    ELSE
      DBMS_OUTPUT.PUT_LINE('  Scores     : none graded yet');
    END IF;
    DBMS_OUTPUT.PUT_LINE('  Label      : ' || v_label);
    IF v_below = 0 THEN
      DBMS_OUTPUT.PUT_LINE('  Below average: none');
    ELSE
      DBMS_OUTPUT.PUT_LINE('  Below average (' || v_below || '): ' || v_names);
    END IF;
  END LOOP;
  CLOSE c_course;

  DBMS_OUTPUT.PUT_LINE('=========== SUMMARY ===========');
  DBMS_OUTPUT.PUT_LINE('Courses processed          : ' || v_courses);
  IF v_best_avg IS NULL THEN
    DBMS_OUTPUT.PUT_LINE('Highest average            : no graded course');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Highest average            : ' || v_best_code || ' - ' || v_best_name
                         || ' (' || TO_CHAR(ROUND(v_best_avg, 2), 'FM990.00') || ')');
  END IF;
  DBMS_OUTPUT.PUT_LINE('Below-average students found: ' || v_total_below);
EXCEPTION
  WHEN OTHERS THEN
    IF c_course%ISOPEN THEN
      CLOSE c_course;
    END IF;
    RAISE;
END;
/
