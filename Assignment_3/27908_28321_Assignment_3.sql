-- INSY 8311 - Database Development with PL/SQL
-- Assignment 3: Cursors and Advanced Data Processing
-- Names: SINGIZWA Benitha 27908 & SEBATWARE Bonny 28321

-- Section A: Recap of Previous Chapters
-- ==================================================================================
-- TASK A1: SQL - Graded Student Performance
-- Student: SINGIZWA Benitha 27908 | ID: 27908 & SEBATWARE Bonny 28321 | ID: 28321
-- ===================================================================================
-- Aggregate only graded enrollments, then filter averages with HAVING.
-- RANK assigns equal ranks to students with equal average scores.

SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS full_name,
       COUNT(e.score) AS graded_courses,
       ROUND(AVG(e.score), 1) AS average_score,
       MAX(e.score) AS highest_score,
       RANK() OVER (ORDER BY AVG(e.score) DESC) AS score_rank
FROM students s
JOIN enrollments e ON e.student_id = s.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name
HAVING AVG(e.score) >= 85
ORDER BY score_rank, full_name;

-- ===================================================================================
-- TASK A2: PL/SQL Fundamentals - Course Fill Rates (no cursors)
-- Student: SINGIZWA Benitha 27908 | ID: 27908 & SEBATWARE Bonny 28321 | ID: 28321
-- ===================================================================================
-- This deliberately uses SELECT INTO once per course as required.
DECLARE
  v_course_code courses.course_code%TYPE;
  v_credits courses.credits%TYPE;
  v_max_students courses.max_students%TYPE;
  v_enrolled NUMBER;
  v_fill_rate NUMBER;
  v_label VARCHAR2(30);
  v_low NUMBER := 0;
  v_moderate NUMBER := 0;
  v_high NUMBER := 0;
BEGIN
  FOR i IN 101..115 LOOP
    SELECT course_code, credits, max_students
      INTO v_course_code, v_credits, v_max_students
      FROM courses WHERE course_id = i;

    SELECT COUNT(*) INTO v_enrolled
      FROM enrollments WHERE course_id = i;

    v_fill_rate := CASE WHEN NVL(v_max_students,0) = 0 THEN 0
                        ELSE ROUND(v_enrolled / v_max_students * 100, 1) END;
    v_label := CASE WHEN v_fill_rate < 20 THEN 'Low Demand'
                    WHEN v_fill_rate < 50 THEN 'Moderate Demand'
                    ELSE 'High Demand' END;
    IF v_label = 'Low Demand' THEN v_low := v_low + 1;
    ELSIF v_label = 'Moderate Demand' THEN v_moderate := v_moderate + 1;
    ELSE v_high := v_high + 1;
    END IF;
    DBMS_OUTPUT.PUT_LINE(v_course_code || ' | Credits: ' || v_credits ||
      ' | Enrolled: ' || v_enrolled || ' | Fill rate: ' ||
      TO_CHAR(v_fill_rate, 'FM990.0') || '% | ' || v_label);
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('Low Demand courses: ' || v_low);
  DBMS_OUTPUT.PUT_LINE('Moderate Demand courses: ' || v_moderate);
  DBMS_OUTPUT.PUT_LINE('High Demand courses: ' || v_high);
END;
/

--Section B: Implicit Cursors 
-- ================================================================================
-- TASK B1: Implicit Cursor - SQL%FOUND and SQL%ROWCOUNT
-- Student: SINGIZWA Benitha 27908 | ID: 27908 & SEBATWARE Bonny 28321 | ID: 28321
-- =================================================================================
-- One UPDATE identifies Mathematics courses by department, not hard-coded IDs.
DECLARE
BEGIN
  UPDATE enrollments
     SET status = 'Completed'
   WHERE score IS NOT NULL
     AND course_id IN (SELECT course_id FROM courses
                        WHERE department = 'Mathematics');
  IF SQL%FOUND THEN
    DBMS_OUTPUT.PUT_LINE(SQL%ROWCOUNT || ' enrollment(s) marked as Completed');
  ELSE
    DBMS_OUTPUT.PUT_LINE('No enrollments updated');
  END IF;
  -- COMMIT would permanently save this change; ROLLBACK preserves lab data.
  ROLLBACK;
  DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/
-- ===================================================================================
-- TASK B2a: Implicit Cursor - SQL%NOTFOUND (no matching enrollment)
-- Student: SINGIZWA Benitha 27908 | ID: 27908 & SEBATWARE Bonny 28321 | ID: 28321
-- ===================================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED;
SET LINESIZE 220;
SET PAGESIZE 100;
DECLARE
  v_student_id enrollments.student_id%TYPE := 1050;
  v_course_id enrollments.course_id%TYPE := 999;
BEGIN
  DELETE FROM enrollments
   WHERE student_id = v_student_id AND course_id = v_course_id;
  IF SQL%NOTFOUND THEN
    DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id ||
                         ' in course ' || v_course_id);
  ELSE
    DBMS_OUTPUT.PUT_LINE('Enrollment removed');
  END IF;
  -- SQL%ISOPEN is always FALSE for an implicit cursor: Oracle manages its lifecycle.
  -- COMMIT would make the deletion permanent; ROLLBACK restores the lab data.
  ROLLBACK;
END;
/
-- ===========================================
-- TASK B2b: Implicit Cursor - SQL%NOTFOUND (matching enrollment)
-- Student: SINGIZWA Benitha | ID: 27908 & SEBATWARE Bonny | ID: 28321
-- ===========================================
DECLARE
  v_student_id enrollments.student_id%TYPE := 1050;
  v_course_id enrollments.course_id%TYPE := 105;
BEGIN
  DELETE FROM enrollments
   WHERE student_id = v_student_id AND course_id = v_course_id;
  IF SQL%NOTFOUND THEN
    DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id ||
                         ' in course ' || v_course_id);
  ELSE
    DBMS_OUTPUT.PUT_LINE('Enrollment removed');
  END IF;
  -- SQL%ISOPEN is always FALSE for an implicit cursor: Oracle manages its lifecycle.
  -- COMMIT would make the deletion permanent; ROLLBACK restores the lab data.
  ROLLBACK;
END;
/
--Section C: Explicit Cursors and Cursor Attributes 
-- ===============================================================================
-- TASK C1: Explicit Cursor with OPEN-FETCH-CLOSE and %ROWTYPE
-- Student: SINGIZWA Benitha | ID: 27908 & SEBATWARE Bonny | ID: 28321
-- ===============================================================================
DECLARE
  CURSOR c_cohort IS
    SELECT student_id, first_name || ' ' || last_name AS full_name, email, gpa
      FROM students
     WHERE enrollment_date = DATE '2024-09-01'
     ORDER BY gpa DESC NULLS LAST;
  v_student c_cohort%ROWTYPE;
  v_count NUMBER := 0;
  v_gpa_sum NUMBER := 0;
BEGIN
  OPEN c_cohort;
  LOOP
    FETCH c_cohort INTO v_student;
    EXIT WHEN c_cohort%NOTFOUND;
    v_count := v_count + 1;
    v_gpa_sum := v_gpa_sum + NVL(v_student.gpa, 0);
    DBMS_OUTPUT.PUT_LINE(v_count || '. ' || v_student.full_name || ' (' ||
      v_student.student_id || ') | ' || NVL(v_student.email, 'No email') ||
      ' | GPA ' || TO_CHAR(v_student.gpa, 'FM990.0'));
  END LOOP;
  CLOSE c_cohort;
  DBMS_OUTPUT.PUT_LINE('Total students: ' || v_count);
  IF v_count > 0 THEN
    DBMS_OUTPUT.PUT_LINE('Cohort average GPA: ' ||
      TO_CHAR(ROUND(v_gpa_sum / v_count, 2), 'FM990.00'));
  ELSE
    DBMS_OUTPUT.PUT_LINE('Cohort average GPA: N/A');
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    IF c_cohort%ISOPEN THEN CLOSE c_cohort; END IF;
    RAISE;
END;
/
-- ===================================================================
-- TASK C2: Explicit Cursor Attributes
-- Student: SINGIZWA Benitha | ID: 27908 & SEBATWARE Bonny | ID: 28321
-- ===================================================================
DECLARE
  CURSOR c_emp IS
    SELECT employee_id,
           first_name || ' ' || last_name AS full_name,
           job_title,
           salary
    FROM   employees
    ORDER BY salary DESC, employee_id;      -- highest salary first
 
  r_emp c_emp%ROWTYPE;
 
  -- helper: BOOLEAN cannot be concatenated directly
  FUNCTION f_state(p_open BOOLEAN) RETURN VARCHAR2 IS
  BEGIN
    IF p_open THEN RETURN 'OPEN (TRUE)'; ELSE RETURN 'CLOSED (FALSE)'; END IF;
  END f_state;
BEGIN
  DBMS_OUTPUT.PUT_LINE('1) Before OPEN : ' || f_state(c_emp%ISOPEN));
  OPEN c_emp;
  DBMS_OUTPUT.PUT_LINE('2) After OPEN  : ' || f_state(c_emp%ISOPEN));
 
  LOOP
    FETCH c_emp INTO r_emp;
    EXIT WHEN c_emp%NOTFOUND;                          -- safety: table smaller than 5 rows
    DBMS_OUTPUT.PUT_LINE(c_emp%ROWCOUNT || '. ' || r_emp.full_name
      || ' (' || r_emp.job_title || ') | Salary '
      || TO_CHAR(r_emp.salary, 'FM999,990.00'));
    EXIT WHEN c_emp%ROWCOUNT >= 5;                     -- stop after the top 5 earners
  END LOOP;
 
  DBMS_OUTPUT.PUT_LINE('Rows fetched (%ROWCOUNT after loop): ' || c_emp%ROWCOUNT);
  CLOSE c_emp;
  DBMS_OUTPUT.PUT_LINE('3) After CLOSE : ' || f_state(c_emp%ISOPEN));
EXCEPTION
  WHEN OTHERS THEN
    IF c_emp%ISOPEN THEN CLOSE c_emp; END IF;
    DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
    RAISE;
END;
/
-- Section D: Cursor FOR Loops and Cursors with Parameters
-- ===================================================================
-- TASK D1: Parameterized Cursor FOR Course Rosters
-- Student: SINGIZWA Benitha | ID: 27908 & SEBATWARE Bonny | ID: 28321
-- ===================================================================
DECLARE
  CURSOR c_roster(p_course_id courses.course_id%TYPE) IS
    SELECT s.first_name || ' ' || s.last_name AS full_name, e.score, e.grade
      FROM enrollments e
      JOIN students s ON s.student_id = e.student_id
     WHERE e.course_id = p_course_id
     ORDER BY e.score DESC NULLS LAST, full_name;
  v_course_name courses.course_name%TYPE;
  v_students NUMBER;
  v_graded NUMBER;
  v_sum NUMBER;
  v_found NUMBER;
BEGIN
  FOR course_rec IN (SELECT course_id, course_name
                       FROM courses WHERE course_id IN (101,103,110)
                      ORDER BY course_id) LOOP
    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'Course: ' || course_rec.course_name ||
                         ' (ID ' || course_rec.course_id || ')');
    v_students := 0; v_graded := 0; v_sum := 0; v_found := 0;
    FOR student_rec IN c_roster(course_rec.course_id) LOOP
      v_found := v_found + 1;
      v_students := v_students + 1;
      IF student_rec.score IS NULL THEN
        DBMS_OUTPUT.PUT_LINE('  ' || student_rec.full_name || ' | Not graded');
      ELSE
        v_graded := v_graded + 1;
        v_sum := v_sum + student_rec.score;
        DBMS_OUTPUT.PUT_LINE('  ' || student_rec.full_name || ' | Score: ' ||
          student_rec.score || ' | Grade: ' || NVL(student_rec.grade, 'N/A'));
      END IF;
    END LOOP;
    IF v_found = 0 THEN DBMS_OUTPUT.PUT_LINE('No students enrolled'); END IF;
    DBMS_OUTPUT.PUT_LINE('Students: ' || v_students || ' | Graded: ' || v_graded);
    IF v_graded > 0 THEN
      DBMS_OUTPUT.PUT_LINE('Average graded score: ' || ROUND(v_sum/v_graded, 2));
    ELSE
      DBMS_OUTPUT.PUT_LINE('Average graded score: N/A');
    END IF;
  END LOOP;
END;
/

-- ===================================================================
-- TASK D2: Staff Above Their Department Average
-- Student: SINGIZWA Benitha | ID: 27908 & SEBATWARE Bonny | ID: 28321
-- ===================================================================
DECLARE
  CURSOR c_above(p_department departments.department_name%TYPE,
                 p_min_salary employees.salary%TYPE) IS
    SELECT employee_id, first_name, last_name, salary
      FROM employees
     WHERE department = p_department AND salary > p_min_salary
     ORDER BY salary DESC;
  v_avg_salary NUMBER;
  v_total NUMBER := 0;
  v_staff_in_dept NUMBER;
BEGIN
  FOR d IN (SELECT department_name FROM departments ORDER BY department_name) LOOP
    SELECT AVG(salary), COUNT(*) INTO v_avg_salary, v_staff_in_dept
      FROM employees WHERE department = d.department_name;
    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'Department: ' || d.department_name ||
      ' | Average salary: ' || NVL(TO_CHAR(ROUND(v_avg_salary,2)), 'N/A'));
    IF v_staff_in_dept = 0 THEN
      DBMS_OUTPUT.PUT_LINE('No staff in this department');
    ELSE
      DECLARE v_listed NUMBER := 0;
      BEGIN
        FOR e IN c_above(d.department_name, v_avg_salary) LOOP
          v_listed := v_listed + 1;
          v_total := v_total + 1;
          DBMS_OUTPUT.PUT_LINE('  ' || e.first_name || ' ' || e.last_name ||
            ' | Salary: ' || e.salary || ' | Above average by: ' ||
            ROUND(e.salary - v_avg_salary, 2));
        END LOOP;
        IF v_listed = 0 THEN
          DBMS_OUTPUT.PUT_LINE('No employees earn above the department average');
        END IF;
      END;
    END IF;
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('Total employees listed: ' || v_total);
END;
/
-- Section E: Cursor Variables 
-- ===================================================================
-- TASK E1a: SYS_REFCURSOR - HONOURS report
-- Student: SINGIZWA Benitha | ID: 27908 & SEBATWARE Bonny | ID: 28321
-- ===================================================================
DECLARE
  -- Record that matches the shared column list of all four queries
  TYPE t_student_rec IS RECORD (
    student_id      students.student_id%TYPE,
    full_name       VARCHAR2(101),   -- first_name || ' ' || last_name has no column to anchor %TYPE on
    gpa             students.gpa%TYPE,
    enrollment_date students.enrollment_date%TYPE
  );
  v_cur    SYS_REFCURSOR;                -- the cursor variable
  v_row    t_student_rec;                -- receives each fetched row
  v_report VARCHAR2(20) := 'HONOURS';   -- HONOURS | PROBATION | NEW_INTAKE | anything else
BEGIN
  DBMS_OUTPUT.PUT_LINE('Report requested: ' || v_report);
 
  -- Choose which query the cursor variable is opened for
  IF v_report = 'HONOURS' THEN
    OPEN v_cur FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM   students
      WHERE  gpa >= 3.7
      ORDER BY gpa DESC, student_id;
  ELSIF v_report = 'PROBATION' THEN
    OPEN v_cur FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM   students
      WHERE  gpa < 3.0
      ORDER BY gpa ASC, student_id;
  ELSIF v_report = 'NEW_INTAKE' THEN
    OPEN v_cur FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM   students
      WHERE  enrollment_date >= DATE '2024-09-01'
      ORDER BY enrollment_date DESC, student_id;
  ELSE
    DBMS_OUTPUT.PUT_LINE('Unknown report type');   -- cursor is NOT opened
  END IF;
 
  -- One common loop for all reports (skipped when the cursor was never opened)
  IF v_cur%ISOPEN THEN
    LOOP
      FETCH v_cur INTO v_row;
      EXIT WHEN v_cur%NOTFOUND;
      DBMS_OUTPUT.PUT_LINE(v_cur%ROWCOUNT || '. ' || v_row.full_name
        || ' (' || v_row.student_id || ') | GPA ' || TO_CHAR(v_row.gpa, 'FM0.0')
        || ' | Enrolled ' || TO_CHAR(v_row.enrollment_date, 'YYYY-MM-DD'));
    END LOOP;
    -- %ROWCOUNT on the cursor variable = rows fetched so far = rows in this report
    DBMS_OUTPUT.PUT_LINE('Rows in report: ' || v_cur%ROWCOUNT);
    CLOSE v_cur;
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    IF v_cur%ISOPEN THEN CLOSE v_cur; END IF;   -- never leave a cursor open on error
    DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
    RAISE;
END;
/
-- ================================================================================
-- TASK E1 (run 2 of 4): Cursor Variable (SYS_REFCURSOR) - report type 'PROBATION'
-- Student: SINGIZWA Benitha | ID: 27908 & SEBATWARE Bonny | ID: 28321
-- ===================================================================================
DECLARE
  -- Record that matches the shared column list of all four queries
  TYPE t_student_rec IS RECORD (
    student_id      students.student_id%TYPE,
    full_name       VARCHAR2(101),   -- first_name || ' ' || last_name has no column to anchor %TYPE on
    gpa             students.gpa%TYPE,
    enrollment_date students.enrollment_date%TYPE
  );
  v_cur    SYS_REFCURSOR;                -- the cursor variable
  v_row    t_student_rec;                -- receives each fetched row
  v_report VARCHAR2(20) := 'PROBATION';   -- HONOURS | PROBATION | NEW_INTAKE | anything else
BEGIN
  DBMS_OUTPUT.PUT_LINE('Report requested: ' || v_report);
 
  -- Choose which query the cursor variable is opened for
  IF v_report = 'HONOURS' THEN
    OPEN v_cur FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM   students
      WHERE  gpa >= 3.7
      ORDER BY gpa DESC, student_id;
  ELSIF v_report = 'PROBATION' THEN
    OPEN v_cur FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM   students
      WHERE  gpa < 3.0
      ORDER BY gpa ASC, student_id;
  ELSIF v_report = 'NEW_INTAKE' THEN
    OPEN v_cur FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM   students
      WHERE  enrollment_date >= DATE '2024-09-01'
      ORDER BY enrollment_date DESC, student_id;
  ELSE
    DBMS_OUTPUT.PUT_LINE('Unknown report type');   -- cursor is NOT opened
  END IF;
 
  -- One common loop for all reports (skipped when the cursor was never opened)
  IF v_cur%ISOPEN THEN
    LOOP
      FETCH v_cur INTO v_row;
      EXIT WHEN v_cur%NOTFOUND;
      DBMS_OUTPUT.PUT_LINE(v_cur%ROWCOUNT || '. ' || v_row.full_name
        || ' (' || v_row.student_id || ') | GPA ' || TO_CHAR(v_row.gpa, 'FM0.0')
        || ' | Enrolled ' || TO_CHAR(v_row.enrollment_date, 'YYYY-MM-DD'));
    END LOOP;
    -- %ROWCOUNT on the cursor variable = rows fetched so far = rows in this report
    DBMS_OUTPUT.PUT_LINE('Rows in report: ' || v_cur%ROWCOUNT);
    CLOSE v_cur;
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    IF v_cur%ISOPEN THEN CLOSE v_cur; END IF;   -- never leave a cursor open on error
    DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
    RAISE;
END;
/
-- =================================================================================
-- TASK E1 (run 3 of 4): Cursor Variable (SYS_REFCURSOR) - report type 'NEW_INTAKE'
-- Student: SINGIZWA Benitha | ID: 27908 & SEBATWARE Bonny | ID: 28321
-- =================================================================================
DECLARE
  -- Record that matches the shared column list of all four queries
  TYPE t_student_rec IS RECORD (
    student_id      students.student_id%TYPE,
    full_name       VARCHAR2(101),   -- first_name || ' ' || last_name has no column to anchor %TYPE on
    gpa             students.gpa%TYPE,
    enrollment_date students.enrollment_date%TYPE
  );
  v_cur    SYS_REFCURSOR;                -- the cursor variable
  v_row    t_student_rec;                -- receives each fetched row
  v_report VARCHAR2(20) := 'NEW_INTAKE';   -- HONOURS | PROBATION | NEW_INTAKE | anything else
BEGIN
  DBMS_OUTPUT.PUT_LINE('Report requested: ' || v_report);
 
  -- Choose which query the cursor variable is opened for
  IF v_report = 'HONOURS' THEN
    OPEN v_cur FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM   students
      WHERE  gpa >= 3.7
      ORDER BY gpa DESC, student_id;
  ELSIF v_report = 'PROBATION' THEN
    OPEN v_cur FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM   students
      WHERE  gpa < 3.0
      ORDER BY gpa ASC, student_id;
  ELSIF v_report = 'NEW_INTAKE' THEN
    OPEN v_cur FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM   students
      WHERE  enrollment_date >= DATE '2024-09-01'
      ORDER BY enrollment_date DESC, student_id;
  ELSE
    DBMS_OUTPUT.PUT_LINE('Unknown report type');   -- cursor is NOT opened
  END IF;
 
  -- One common loop for all reports (skipped when the cursor was never opened)
  IF v_cur%ISOPEN THEN
    LOOP
      FETCH v_cur INTO v_row;
      EXIT WHEN v_cur%NOTFOUND;
      DBMS_OUTPUT.PUT_LINE(v_cur%ROWCOUNT || '. ' || v_row.full_name
        || ' (' || v_row.student_id || ') | GPA ' || TO_CHAR(v_row.gpa, 'FM0.0')
        || ' | Enrolled ' || TO_CHAR(v_row.enrollment_date, 'YYYY-MM-DD'));
    END LOOP;
    -- %ROWCOUNT on the cursor variable = rows fetched so far = rows in this report
    DBMS_OUTPUT.PUT_LINE('Rows in report: ' || v_cur%ROWCOUNT);
    CLOSE v_cur;
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    IF v_cur%ISOPEN THEN CLOSE v_cur; END IF;   -- never leave a cursor open on error
    DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
    RAISE;
END;
/
-- ===============================================================================
-- TASK E1 (run 4 of 4): Cursor Variable (SYS_REFCURSOR) - report type 'UNKNOWN'
-- Student: SINGIZWA Benitha | ID: 27908 & SEBATWARE Bonny | ID: 28321
-- ===============================================================================
DECLARE
  -- Record that matches the shared column list of all four queries
  TYPE t_student_rec IS RECORD (
    student_id      students.student_id%TYPE,
    full_name       VARCHAR2(101),   -- first_name || ' ' || last_name has no column to anchor %TYPE on
    gpa             students.gpa%TYPE,
    enrollment_date students.enrollment_date%TYPE
  );
  v_cur    SYS_REFCURSOR;                -- the cursor variable
  v_row    t_student_rec;                -- receives each fetched row
  v_report VARCHAR2(20) := 'UNKNOWN';   -- HONOURS | PROBATION | NEW_INTAKE | anything else
BEGIN
  DBMS_OUTPUT.PUT_LINE('Report requested: ' || v_report);
 
  -- Choose which query the cursor variable is opened for
  IF v_report = 'HONOURS' THEN
    OPEN v_cur FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM   students
      WHERE  gpa >= 3.7
      ORDER BY gpa DESC, student_id;
  ELSIF v_report = 'PROBATION' THEN
    OPEN v_cur FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM   students
      WHERE  gpa < 3.0
      ORDER BY gpa ASC, student_id;
  ELSIF v_report = 'NEW_INTAKE' THEN
    OPEN v_cur FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM   students
      WHERE  enrollment_date >= DATE '2024-09-01'
      ORDER BY enrollment_date DESC, student_id;
  ELSE
    DBMS_OUTPUT.PUT_LINE('Unknown report type');   -- cursor is NOT opened
  END IF;
 
  -- One common loop for all reports (skipped when the cursor was never opened)
  IF v_cur%ISOPEN THEN
    LOOP
      FETCH v_cur INTO v_row;
      EXIT WHEN v_cur%NOTFOUND;
      DBMS_OUTPUT.PUT_LINE(v_cur%ROWCOUNT || '. ' || v_row.full_name
        || ' (' || v_row.student_id || ') | GPA ' || TO_CHAR(v_row.gpa, 'FM0.0')
        || ' | Enrolled ' || TO_CHAR(v_row.enrollment_date, 'YYYY-MM-DD'));
    END LOOP;
    -- %ROWCOUNT on the cursor variable = rows fetched so far = rows in this report
    DBMS_OUTPUT.PUT_LINE('Rows in report: ' || v_cur%ROWCOUNT);
    CLOSE v_cur;
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    IF v_cur%ISOPEN THEN CLOSE v_cur; END IF;   -- never leave a cursor open on error
    DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
    RAISE;
END;
/
-- Section F: FOR UPDATE and WHERE CURRENT OF 
-- ================================================================================
-- TASK F1: FOR UPDATE and WHERE CURRENT OF - Score Curve
-- Student: SINGIZWA Benitha | ID: 27908 & SEBATWARE Bonny | ID: 28321
-- =================================================================================
DECLARE
  CURSOR c_curve IS
    SELECT enrollment_id, student_id, score, grade
    FROM   enrollments
    WHERE  course_id = 101
    AND    score IS NOT NULL
    AND    score < 80
    ORDER BY score, student_id
    FOR UPDATE OF score, grade;
 
  v_new_score enrollments.score%TYPE;
  v_new_grade enrollments.grade%TYPE;
  v_curved    PLS_INTEGER := 0;
BEGIN
  FOR r IN c_curve LOOP
    v_new_score := LEAST(r.score + 3, 100);          -- +3 points, never above 100
    v_new_grade := CASE                              -- scale from Assignment 2
                     WHEN v_new_score >= 90 THEN 'A'
                     WHEN v_new_score >= 80 THEN 'B'
                     WHEN v_new_score >= 70 THEN 'C'
                     WHEN v_new_score >= 60 THEN 'D'
                     ELSE 'F'
                   END;
 
    UPDATE enrollments
    SET    score = v_new_score,
           grade = v_new_grade
    WHERE CURRENT OF c_curve;                        -- the row the cursor is positioned on
 
    v_curved := v_curved + 1;
    DBMS_OUTPUT.PUT_LINE('Student ' || r.student_id || ': '
      || TO_CHAR(r.score, 'FM990.0') || ' (' || r.grade || ') -> '
      || TO_CHAR(v_new_score, 'FM990.0') || ' (' || v_new_grade || ')');
  END LOOP;
 
  DBMS_OUTPUT.PUT_LINE('Enrollments curved: ' || v_curved);
 
  -- COMMIT would have saved the curve and released the row locks.
  -- ROLLBACK undoes the curve (and releases the locks) so the lab data is unchanged.
  ROLLBACK;
  DBMS_OUTPUT.PUT_LINE('Changes rolled back');
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;                                        -- also releases the locks
    DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
    RAISE;
END;
/
-- Section G: Combined Challenge 
-- ==========================================================================
-- TASK G1: Combined Challenge - Computer Science Performance Report
-- Student: SINGIZWA Benitha | ID: 27908 & SEBATWARE Bonny | ID: 28321
-- ==========================================================================


DECLARE
  CURSOR c_courses IS
    SELECT course_id, course_code, course_name, instructor, max_students
    FROM   courses
    WHERE  department = 'Computer Science'
    ORDER BY course_code;
 
  CURSOR c_enroll (p_course_id enrollments.course_id%TYPE) IS
    SELECT s.first_name || ' ' || s.last_name AS full_name,
           e.score
    FROM   enrollments e
    JOIN   students s ON s.student_id = e.student_id
    WHERE  e.course_id = p_course_id
    ORDER BY s.last_name, s.first_name;
 
  r_course     c_courses%ROWTYPE;
 
  -- per-course figures (reset for every course)
  v_enrolled   PLS_INTEGER;
  v_graded     PLS_INTEGER;
  v_sum        NUMBER;
  v_min        NUMBER;
  v_max        NUMBER;
  v_avg        NUMBER;
  v_label      VARCHAR2(20);
  v_names      VARCHAR2(4000);
  v_below      PLS_INTEGER;
 
  -- figures for the final summary
  v_courses_done PLS_INTEGER := 0;
  v_total_below  PLS_INTEGER := 0;
  v_best_avg     NUMBER;
  v_best_course  VARCHAR2(200);
BEGIN
  OPEN c_courses;
  LOOP
    FETCH c_courses INTO r_course;
    EXIT WHEN c_courses%NOTFOUND;
 
    v_enrolled := 0;  v_graded := 0;  v_sum := 0;
    v_min := NULL;    v_max := NULL;  v_avg := NULL;
    v_names := NULL;  v_below := 0;
 
    -- PASS 1: count enrolled/graded, track min, max and sum
    FOR r IN c_enroll(r_course.course_id) LOOP
      v_enrolled := v_enrolled + 1;
      IF r.score IS NOT NULL THEN
        v_graded := v_graded + 1;
        v_sum    := v_sum + r.score;
        IF v_min IS NULL OR r.score < v_min THEN v_min := r.score; END IF;
        IF v_max IS NULL OR r.score > v_max THEN v_max := r.score; END IF;
      END IF;
    END LOOP;
 
    IF v_graded > 0 THEN
      v_avg := v_sum / v_graded;
    END IF;
 
    v_label := CASE
                 WHEN v_graded = 0  THEN 'No results yet'
                 WHEN v_avg >= 85   THEN 'Strong'
                 WHEN v_avg >= 75   THEN 'Satisfactory'
                 ELSE 'Needs Attention'
               END;
 
    -- PASS 2: students whose score is below the course average
    IF v_graded > 0 THEN
      FOR r IN c_enroll(r_course.course_id) LOOP
        IF r.score IS NOT NULL AND r.score < v_avg THEN
          v_below := v_below + 1;
          IF v_names IS NOT NULL THEN v_names := v_names || ', '; END IF;
          v_names := v_names || r.full_name || ' (' || TO_CHAR(r.score, 'FM990.0') || ')';
        END IF;
      END LOOP;
    END IF;
 
    -- Report for this course
    DBMS_OUTPUT.PUT_LINE('=== ' || r_course.course_code || ' - ' || r_course.course_name || ' ===');
    DBMS_OUTPUT.PUT_LINE('  Instructor : ' || r_course.instructor);
    DBMS_OUTPUT.PUT_LINE('  Enrolled   : ' || v_enrolled || ' of ' || r_course.max_students || ' places');
    DBMS_OUTPUT.PUT_LINE('  Graded     : ' || v_graded);
    IF v_graded > 0 THEN
      DBMS_OUTPUT.PUT_LINE('  Scores     : min ' || TO_CHAR(v_min, 'FM990.0')
        || ' | max ' || TO_CHAR(v_max, 'FM990.0')
        || ' | avg ' || TO_CHAR(v_avg, 'FM990.00'));
    ELSE
      DBMS_OUTPUT.PUT_LINE('  Scores     : n/a');
    END IF;
    DBMS_OUTPUT.PUT_LINE('  Label      : ' || v_label);
    DBMS_OUTPUT.PUT_LINE('  Below average (' || v_below || '): '
      || NVL(v_names, 'none'));
    DBMS_OUTPUT.PUT_LINE(' ');
 
    -- Update the summary figures
    v_courses_done := v_courses_done + 1;
    v_total_below  := v_total_below + v_below;
    IF v_avg IS NOT NULL AND (v_best_avg IS NULL OR v_avg > v_best_avg) THEN
      v_best_avg    := v_avg;
      v_best_course := r_course.course_code || ' - ' || r_course.course_name;
    END IF;
  END LOOP;
  CLOSE c_courses;
 
  DBMS_OUTPUT.PUT_LINE('=========== SUMMARY ===========');
  DBMS_OUTPUT.PUT_LINE('Courses processed        : ' || v_courses_done);
  IF v_best_avg IS NOT NULL THEN
    DBMS_OUTPUT.PUT_LINE('Highest average course   : ' || v_best_course
      || ' (' || TO_CHAR(v_best_avg, 'FM990.00') || ')');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Highest average course   : n/a (no graded scores)');
  END IF;
  DBMS_OUTPUT.PUT_LINE('Below-average students   : ' || v_total_below);
EXCEPTION
  WHEN OTHERS THEN
    IF c_courses%ISOPEN THEN CLOSE c_courses; END IF;   -- close the outer cursor on error
    DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
    RAISE;
END;
/
