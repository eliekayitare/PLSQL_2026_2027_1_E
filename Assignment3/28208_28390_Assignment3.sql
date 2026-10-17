SET SERVEROUTPUT ON

-- ===============================================================
-- TASK A1: Top students with plain SQL
-- Student: Munyemana Umuhoza Delice Christella | ID: 28208
-- Student: Ihimbazwe Gisele | ID: 28390
-- ===============================================================
-- We only look at graded enrollments (score which is not null) and group them by student.
-- HAVING keeps the students whose average is 85 or more.
-- RANK() gives each student a position by average score (ties share a rank).

SELECT s.first_name || ' ' || s.last_name       AS full_name,    
       COUNT(e.course_id)                       AS graded_courses,  
       ROUND(AVG(e.score), 1)                   AS avg_score,       
       MAX(e.score)                             AS highest_score,  
       RANK() OVER (ORDER BY AVG(e.score) DESC) AS score_rank       
FROM   students s
JOIN   enrollments e ON e.student_id = s.student_id
WHERE  e.score IS NOT NULL
GROUP  BY s.student_id, s.first_name, s.last_name
HAVING AVG(e.score) >= 85
ORDER  BY score_rank;

-- ===============================================================
-- TASK A2: PL/SQL Fundamentals (FOR loop, SELECT INTO, %TYPE)
-- Student: Munyemana Umuhoza Delice Christella | ID: 28208
-- Student: Ihimbazwe Gisele | ID: 28390
-- ===============================================================
-- Loop over course ids 101 to 115. For each course we read its details,count its students, work out the fill rate and pick a label with CASE.
-- IF statements add 1 to the counter of the matching label. If a course id does not exist we just print a message and move on.

DECLARE
  v_code     courses.course_code%TYPE;
  v_credits  courses.credits%TYPE;
  v_max      courses.max_students%TYPE;
  v_enrolled NUMBER;
  v_fill     NUMBER;
  v_label    VARCHAR2(20);
  v_low      NUMBER := 0;
  v_mod      NUMBER := 0;
  v_high     NUMBER := 0;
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
 
      v_fill := ROUND(v_enrolled / v_max * 100, 1);
 
      v_label := CASE
                   WHEN v_fill < 20 THEN 'Low Demand'
                   WHEN v_fill < 50 THEN 'Moderate Demand'
                   ELSE 'High Demand'
                 END;
 
      IF v_label = 'Low Demand' THEN
        v_low := v_low + 1;
      ELSIF v_label = 'Moderate Demand' THEN
        v_mod := v_mod + 1;
      ELSE
        v_high := v_high + 1;
      END IF;
 
      DBMS_OUTPUT.PUT_LINE(v_code || ' | Credits: ' || v_credits || ' | Enrolled: ' || v_enrolled ||
                           ' | Fill rate: ' || TO_CHAR(v_fill, 'FM990.0') || '%' || ' | ' || v_label);
                           
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Course ' || i || ' not found');
    END;
  END LOOP;
 
  DBMS_OUTPUT.PUT_LINE('Low Demand: ' || v_low);
  DBMS_OUTPUT.PUT_LINE('Moderate Demand: ' || v_mod);
  DBMS_OUTPUT.PUT_LINE('High Demand: ' || v_high);
END;
/

-- ===============================================================
-- TASK B1: SQL%FOUND and SQL%ROWCOUNT
-- Student: Munyemana Umuhoza Delice Christella | ID: 28208
-- Student: Ihimbazwe Gisele | ID: 28390
-- ===============================================================
-- One UPDATE sets the graded Mathematics enrollments to 'Completed'.
-- The subquery finds the Mathematics courses, so no ids are typed. We save SQL%ROWCOUNT right away because it refers to the last statement.
-- COMMIT would have saved the change for good; we ROLLBACK to keep the data as it was. 

DECLARE
  v_rows NUMBER;
BEGIN
  UPDATE enrollments
  SET    status = 'Completed'
  WHERE  score IS NOT NULL
  AND    course_id IN (SELECT course_id FROM courses
                       WHERE department = 'Mathematics');
 
  v_rows := SQL%ROWCOUNT;
 
  IF SQL%FOUND THEN
    DBMS_OUTPUT.PUT_LINE(v_rows || ' enrollment(s) marked as Completed');
  ELSE
    DBMS_OUTPUT.PUT_LINE('No enrollments updated');
  END IF;
 
  ROLLBACK;
  DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/

-- ===============================================================
-- TASK B2: SQL%NOTFOUND - run 1 (student 1050, course 999)
-- Student: Munyemana Umuhoza Delice Christella | ID: 28208
-- Student: Ihimbazwe Gisele | ID: 28390
-- ===============================================================
-- We delete the enrollment that matches both ids.
-- If SQL%NOTFOUND is true, nothing was deleted, so we print the "no enrollment" message.
-- SQL%ISOPEN is always FALSE: Oracle closes the implicit cursor by itself as soon as the statement ends, so we can never catch it open.
-- COMMIT would have made the delete permanent; ROLLBACK undoes it.

DECLARE
  v_student_id enrollments.student_id%TYPE := 1050;
  v_course_id  enrollments.course_id%TYPE  := 999;
BEGIN
  DELETE FROM enrollments
  WHERE  student_id = v_student_id
  AND    course_id  = v_course_id;
 
  IF SQL%NOTFOUND THEN
    DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id ||
                         ' in course ' || v_course_id);
  ELSE
    DBMS_OUTPUT.PUT_LINE('Enrollment removed');
  END IF;
 
  ROLLBACK;
END;
/


-- ===============================================================
-- TASK B2: SQL%NOTFOUND - run 2 (student 1050, course 105)
-- Student: Munyemana Umuhoza Delice Christella | ID: 28208
-- Student: Ihimbazwe Gisele | ID: 28390
-- ===============================================================
-- Same block as run 1, only the course id changes to 105.
-- COMMIT would have kept the delete; ROLLBACK brings the row back.

DECLARE
  v_student_id enrollments.student_id%TYPE := 1050;
  v_course_id  enrollments.course_id%TYPE  := 105;
BEGIN
  DELETE FROM enrollments
  WHERE  student_id = v_student_id
  AND    course_id  = v_course_id;
 
  IF SQL%NOTFOUND THEN
    DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id ||
                         ' in course ' || v_course_id);
  ELSE
    DBMS_OUTPUT.PUT_LINE('Enrollment removed');
  END IF;
 
  ROLLBACK;
END;
/

-- ===============================================================
-- TASK C1: Explicit cursor with OPEN, FETCH, CLOSE
-- Student: Munyemana Umuhoza Delice Christella | ID: 28208
-- Student: Ihimbazwe Gisele | ID: 28390
-- ===============================================================
-- The cursor gets the 2024-09-01 students,and best GPA first.
-- We open it, fetch row by row in a LOOP, stop with %NOTFOUND, then close it.
-- The count and the GPA total are built inside the loop, so no AVG() is needed.
-- If an error happens, the cursor is closed in the EXCEPTION part.

DECLARE
  CURSOR c_cohort IS
    SELECT student_id,
           first_name || ' ' || last_name AS full_name,
           email,
           gpa
    FROM   students
    WHERE  enrollment_date = DATE '2024-09-01'
    ORDER  BY gpa DESC;
 
  v_row   c_cohort%ROWTYPE;
  v_count NUMBER := 0;
  v_total NUMBER := 0;
BEGIN
  OPEN c_cohort;
  LOOP
    FETCH c_cohort INTO v_row;
    EXIT WHEN c_cohort%NOTFOUND;
 
    v_count := v_count + 1;
    v_total := v_total + v_row.gpa;
 
    DBMS_OUTPUT.PUT_LINE(v_count || '. ' || v_row.full_name || ' (' || v_row.student_id || ') | ' || v_row.email ||
                         ' | GPA ' || TO_CHAR(v_row.gpa, 'FM0.0'));
  END LOOP;
  CLOSE c_cohort;
 
  DBMS_OUTPUT.PUT_LINE('Total students: ' || v_count);
  IF v_count > 0 THEN
    DBMS_OUTPUT.PUT_LINE('Average GPA: ' || TO_CHAR(v_total / v_count, 'FM0.00'));
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    IF c_cohort%ISOPEN THEN
      CLOSE c_cohort;
    END IF;
    RAISE;
END;
/

-- ===============================================================
-- TASK C2: Cursor attributes
-- Student: Munyemana Umuhoza Delice Christella | ID: 28208
-- Student: Ihimbazwe Gisele | ID: 28390
-- ===============================================================
-- We print the cursor state with %ISOPEN before OPEN, after OPEN and after CLOSE.
-- %ROWCOUNT numbers each line and stops the loop at 5, so there is no counter variable.
-- %ROWCOUNT after the loop shows 5, not 40, because it only counts the rows fetched so far by this cursor, not the rows in the table.

DECLARE
  CURSOR c_emp IS
    SELECT employee_id,
           first_name || ' ' || last_name AS full_name,
           salary
    FROM   employees
    ORDER  BY salary DESC;
 
  v_row c_emp%ROWTYPE;
BEGIN
  IF c_emp%ISOPEN THEN
    DBMS_OUTPUT.PUT_LINE('Before OPEN: cursor is OPEN');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Before OPEN: cursor is CLOSED');
  END IF;
 
  OPEN c_emp;
 
  IF c_emp%ISOPEN THEN
    DBMS_OUTPUT.PUT_LINE('After OPEN: cursor is OPEN');
  ELSE
    DBMS_OUTPUT.PUT_LINE('After OPEN: cursor is CLOSED');
  END IF;
 
  LOOP
    FETCH c_emp INTO v_row;
    EXIT WHEN c_emp%NOTFOUND;
 
    DBMS_OUTPUT.PUT_LINE(c_emp%ROWCOUNT || '. ' || v_row.full_name || ' (' || v_row.employee_id || ') - ' ||
                         TO_CHAR(v_row.salary, 'FM999,999,990.00'));
 
    EXIT WHEN c_emp%ROWCOUNT = 5;
  END LOOP;
 
  DBMS_OUTPUT.PUT_LINE('ROWCOUNT after loop: ' || c_emp%ROWCOUNT);
  CLOSE c_emp;
 
  IF c_emp%ISOPEN THEN
    DBMS_OUTPUT.PUT_LINE('After CLOSE: cursor is OPEN');
  ELSE
    DBMS_OUTPUT.PUT_LINE('After CLOSE: cursor is CLOSED');
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    IF c_emp%ISOPEN THEN
      CLOSE c_emp;
    END IF;
    RAISE;
END;
/

-- ===============================================================
-- TASK D1: Course roster (cursor FOR loop with a parameter)
-- Student: Munyemana Umuhoza Delice Christella | ID: 28208
-- Student: Ihimbazwe Gisele | ID: 28390
-- ===============================================================
-- c_roster takes a course id and lists its students, best score first, ungraded last.
-- An outer loop goes through courses 101, 103 and 110 and prints a heading for each.
-- Inside, a cursor FOR loop prints each student ('Not graded' when the score is NULL)
-- and counts the students, the graded ones and the score total.
-- The average is only printed when at least one score exists

DECLARE
  CURSOR c_roster(p_course_id courses.course_id%TYPE) IS
    SELECT s.first_name || ' ' || s.last_name AS full_name,
           e.score,
           e.grade
    FROM   enrollments e
    JOIN   students s ON s.student_id = e.student_id
    WHERE  e.course_id = p_course_id
    ORDER  BY e.score DESC NULLS LAST;
 
  v_students NUMBER;
  v_graded   NUMBER;
  v_total    NUMBER;
BEGIN
  FOR c IN (SELECT course_id, course_name
            FROM   courses
            WHERE  course_id IN (101, 103, 110)
            ORDER  BY course_id) LOOP
 
    DBMS_OUTPUT.PUT_LINE('=== ' || c.course_name || ' ===');
    v_students := 0;
    v_graded   := 0;
    v_total    := 0;
 
    FOR r IN c_roster(c.course_id) LOOP
      v_students := v_students + 1;
 
      IF r.score IS NULL THEN
        DBMS_OUTPUT.PUT_LINE('  ' || r.full_name || ' | Not graded');
      ELSE
        v_graded := v_graded + 1;
        v_total  := v_total + r.score;
        DBMS_OUTPUT.PUT_LINE('  ' || r.full_name || ' | ' || TO_CHAR(r.score, 'FM990.0') || ' | ' || r.grade);
        
      END IF;
    END LOOP;
 
    IF v_students = 0 THEN
      DBMS_OUTPUT.PUT_LINE('  No students enrolled');
    ELSE
      DBMS_OUTPUT.PUT_LINE('  Students: ' || v_students || ' | Graded: ' || v_graded);
      IF v_graded > 0 THEN
        DBMS_OUTPUT.PUT_LINE('  Average score: ' || TO_CHAR(v_total / v_graded, 'FM990.0'));
      END IF;
    END IF;
  END LOOP;
END;
/

-- ===============================================================
-- TASK D2: Staff above their department average
-- Student: Munyemana Umuhoza Delice Christella | ID: 28208
-- Student: Ihimbazwe Gisele | ID: 28390
-- ===============================================================
-- The outer cursor FOR loop goes through the departments.
-- For each one we calculate the average salary; if it comes back NULL, the department has no staff.
-- c_above has two parameters (department and minimum salary). We pass the
-- department average as the minimum, so it only returns people paid above it.
-- A counter keeps the total number of employees listed.

DECLARE
  CURSOR c_dept IS
    SELECT department_id, department_name
    FROM   departments
    ORDER  BY department_name;
 
  CURSOR c_above(p_department employees.department%TYPE,
                 p_min_salary employees.salary%TYPE) IS
    SELECT first_name || ' ' || last_name AS full_name,
           salary
    FROM   employees
    WHERE  department = p_department
    AND    salary > p_min_salary
    ORDER  BY salary DESC;
 
  v_avg   NUMBER;
  v_found NUMBER;
  v_total NUMBER := 0;
BEGIN
  FOR d IN c_dept LOOP
    SELECT AVG(salary) INTO v_avg
    FROM   employees
    WHERE  department = d.department_name;
 
    DBMS_OUTPUT.PUT_LINE('=== ' || d.department_name || ' ===');
 
    IF v_avg IS NULL THEN
      DBMS_OUTPUT.PUT_LINE('  No staff in this department');
    ELSE
      DBMS_OUTPUT.PUT_LINE('  Average salary: ' || TO_CHAR(v_avg, 'FM999,999,990.00'));
      v_found := 0;
 
      FOR e IN c_above(d.department_name, v_avg) LOOP
        v_found := v_found + 1;
        v_total := v_total + 1;
        DBMS_OUTPUT.PUT_LINE('  ' || e.full_name || ' | ' || TO_CHAR(e.salary, 'FM999,999,990.00') ||
                             ' | ' || TO_CHAR(e.salary - v_avg, 'FM999,999,990.00') || ' above average');
      END LOOP;
 
      IF v_found = 0 THEN
        DBMS_OUTPUT.PUT_LINE('  Nobody earns above the average');
      END IF;
    END IF;
  END LOOP;
 
  DBMS_OUTPUT.PUT_LINE('Total employees listed: ' || v_total);
END;
/

-- ===============================================================
-- TASK E1: One cursor variable, three reports
-- Student: Munyemana Umuhoza Delice Christella | ID: 28208
-- Student: Ihimbazwe Gisele | ID: 28390
-- ===============================================================
-- One SYS_REFCURSOR is opened with a different query depending on v_report.
-- All three queries return the same 4 columns, so one loop prints them all.
-- An unknown report prints a message and the cursor is never opened.
-- To run another case, we change the value of v_report below
-- ('HONOURS', 'PROBATION', 'NEW_INTAKE' or anything else) and run the block again.

DECLARE
  v_cur    SYS_REFCURSOR;
  v_report VARCHAR2(20) := 'HONOURS';
 
  v_id     students.student_id%TYPE;
  v_name   VARCHAR2(100);
  v_gpa    students.gpa%TYPE;
  v_date   students.enrollment_date%TYPE;
BEGIN
  DBMS_OUTPUT.PUT_LINE('Report: ' || v_report);
 
  IF v_report = 'HONOURS' THEN
    OPEN v_cur FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM   students
      WHERE  gpa >= 3.7
      ORDER  BY gpa DESC;
  ELSIF v_report = 'PROBATION' THEN
    OPEN v_cur FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM   students
      WHERE  gpa < 3.0
      ORDER  BY gpa ASC;
  ELSIF v_report = 'NEW_INTAKE' THEN
    OPEN v_cur FOR
      SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
      FROM   students
      WHERE  enrollment_date >= DATE '2024-09-01'
      ORDER  BY enrollment_date DESC;
  ELSE
    DBMS_OUTPUT.PUT_LINE('Unknown report type');
  END IF;
 
  IF v_cur%ISOPEN THEN
    LOOP
      FETCH v_cur INTO v_id, v_name, v_gpa, v_date;
      EXIT WHEN v_cur%NOTFOUND;
      DBMS_OUTPUT.PUT_LINE(v_id || ' | ' || v_name || ' | GPA ' || TO_CHAR(v_gpa, 'FM0.00') || ' | ' ||
                           TO_CHAR(v_date, 'YYYY-MM-DD'));
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('Rows: ' || v_cur%ROWCOUNT);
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

-- ===============================================================
-- TASK F1: Score curve with FOR UPDATE and WHERE CURRENT OF
-- Student: Munyemana Umuhoza Delice Christella | ID: 28208
-- Student: Ihimbazwe Gisele | ID: 28390
-- ===============================================================
-- The cursor picks the graded course 101 enrollments below 80 and locks them.
-- Each score gets +3 (never above 100) and the grade is recalculated with the Assignment 2 scale.
-- WHERE CURRENT OF updates the row the cursor is on.
-- FOR UPDATE stops other sessions from changing these rows while we work on them (no lost updates).
-- The locks are released at COMMIT or ROLLBACK.
-- COMMIT would have kept the curve; we ROLLBACK to leave the data untouched.

DECLARE
  CURSOR c_curve IS
    SELECT student_id, score, grade
    FROM   enrollments
    WHERE  course_id = 101
    AND    score IS NOT NULL
    AND    score < 80
    FOR UPDATE OF score, grade;
 
  v_new_score enrollments.score%TYPE;
  v_new_grade enrollments.grade%TYPE;
  v_count     NUMBER := 0;
BEGIN
  FOR r IN c_curve LOOP
    v_new_score := LEAST(r.score + 3, 100);
 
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
    SET    score = v_new_score,
           grade = v_new_grade
    WHERE CURRENT OF c_curve;
 
    v_count := v_count + 1;
    DBMS_OUTPUT.PUT_LINE('Student ' || r.student_id || ': ' || TO_CHAR(r.score, 'FM990.0') || ' (' || r.grade || ') -> ' ||
                         TO_CHAR(v_new_score, 'FM990.0') || ' (' || v_new_grade || ')');
  END LOOP;
 
  DBMS_OUTPUT.PUT_LINE('Enrollments curved: ' || v_count);
  ROLLBACK;
  DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/

-- ===============================================================
-- TASK G1: Computer Science course performance report
-- Student: Munyemana Umuhoza Delice Christella | ID: 28208
-- Student: Ihimbazwe Gisele | ID: 28390
-- ===============================================================
-- The outer cursor (OPEN, FETCH, CLOSE) goes through the CS courses by course_code.
-- The inner cursor takes a course id and is read with a cursor FOR loop.
-- We read it twice per course: first to get the count, min, max and total,then again to list who scored below the average (the average is only known
-- after the first pass).CASE gives the label, and we keep track of the best course and the
-- below-average total as we go, so no extra aggregate query is needed.

DECLARE
  CURSOR c_course IS
    SELECT course_id, course_code, course_name, instructor, max_students
    FROM   courses
    WHERE  department = 'Computer Science'
    ORDER  BY course_code;
 
  CURSOR c_enr(p_course_id courses.course_id%TYPE) IS
    SELECT s.first_name || ' ' || s.last_name AS full_name,
           e.score
    FROM   enrollments e
    JOIN   students s ON s.student_id = e.student_id
    WHERE  e.course_id = p_course_id
    ORDER  BY s.last_name, s.first_name;
 
  v_course    c_course%ROWTYPE;
  v_students  NUMBER;
  v_graded    NUMBER;
  v_min       NUMBER;
  v_max       NUMBER;
  v_total     NUMBER;
  v_avg       NUMBER;
  v_label     VARCHAR2(20);
  v_below     NUMBER;
  v_names     VARCHAR2(4000);
 
  v_courses   NUMBER := 0;
  v_best_avg  NUMBER;
  v_best_name courses.course_name%TYPE;
  v_all_below NUMBER := 0;
BEGIN
  OPEN c_course;
  LOOP
    FETCH c_course INTO v_course;
    EXIT WHEN c_course%NOTFOUND;
 
    v_courses  := v_courses + 1;
    v_students := 0;
    v_graded   := 0;
    v_total    := 0;
    v_min      := NULL;
    v_max      := NULL;
    v_avg      := NULL;
    v_below    := 0;
    v_names    := NULL;
 
    FOR r IN c_enr(v_course.course_id) LOOP
      v_students := v_students + 1;
      IF r.score IS NOT NULL THEN
        v_graded := v_graded + 1;
        v_total  := v_total + r.score;
        IF v_min IS NULL OR r.score < v_min THEN
          v_min := r.score;
        END IF;
        IF v_max IS NULL OR r.score > v_max THEN
          v_max := r.score;
        END IF;
      END IF;
    END LOOP;
 
    IF v_graded > 0 THEN
      v_avg := v_total / v_graded;
 
      FOR r IN c_enr(v_course.course_id) LOOP
        IF r.score IS NOT NULL AND r.score < v_avg THEN
          v_below := v_below + 1;
          IF v_names IS NOT NULL THEN
            v_names := v_names || ', ';
          END IF;
          v_names := v_names || r.full_name;
        END IF;
      END LOOP;
    END IF;
 
    v_label := CASE
                 WHEN v_graded = 0 THEN 'No results yet'
                 WHEN v_avg >= 85  THEN 'Strong'
                 WHEN v_avg >= 75  THEN 'Satisfactory'
                 ELSE 'Needs Attention'
               END;
 
    v_all_below := v_all_below + v_below;
 
    IF v_avg IS NOT NULL AND (v_best_avg IS NULL OR v_avg > v_best_avg) THEN
      v_best_avg  := v_avg;
      v_best_name := v_course.course_code || ' - ' || v_course.course_name;
    END IF;
 
    DBMS_OUTPUT.PUT_LINE('--------------------------------------');
    DBMS_OUTPUT.PUT_LINE(v_course.course_code || ' - ' || v_course.course_name);
    DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_course.instructor);
    DBMS_OUTPUT.PUT_LINE('Enrolled: ' || v_students || ' / ' || v_course.max_students);
    DBMS_OUTPUT.PUT_LINE('Graded: ' || v_graded);
    IF v_graded > 0 THEN
      DBMS_OUTPUT.PUT_LINE('Min: ' || TO_CHAR(v_min, 'FM990.0') || ' | Max: ' || TO_CHAR(v_max, 'FM990.0') ||
                           ' | Avg: ' || TO_CHAR(v_avg, 'FM990.00'));
    END IF;
    DBMS_OUTPUT.PUT_LINE('Label: ' || v_label);
    IF v_below > 0 THEN
      DBMS_OUTPUT.PUT_LINE('Below average (' || v_below || '): ' || v_names);
    END IF;
  END LOOP;
  CLOSE c_course;
 
  DBMS_OUTPUT.PUT_LINE('======================================');
  DBMS_OUTPUT.PUT_LINE('Courses processed: ' || v_courses);
  DBMS_OUTPUT.PUT_LINE('Highest average: ' || NVL(v_best_name, 'none') || ' (' || TO_CHAR(v_best_avg, 'FM990.00') || ')');
  DBMS_OUTPUT.PUT_LINE('Below-average students in total: ' || v_all_below);
EXCEPTION
  WHEN OTHERS THEN
    IF c_course%ISOPEN THEN
      CLOSE c_course;
    END IF;
    RAISE;
END;
/
