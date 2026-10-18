-- ============================================================
-- INSY 8311 Database Development with PL/SQL
-- Assignment 3: Cursors and Advanced Data Processing
-- Run connected as the 'lecturer' user in XEPDB1
-- Tasks that change data (B1, B2, F1) always end with ROLLBACK.
-- ============================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

-- ===========================================
-- TASK A1: SQL recap - students averaging 85+ with RANK()
-- Students: Jarwin Worquie Monboe | ID: 26233  &  Nelia Pius Okumu | ID: 28215
-- ===========================================
-- COUNT(e.score) counts only graded enrollments (NULL scores are ignored).
-- WHERE keeps graded rows only; HAVING filters on the group average.
-- RANK() is evaluated after GROUP BY/HAVING, so it ranks only the survivors.
-- Ties get the same rank (RANK leaves gaps after ties).
SELECT s.first_name || ' ' || s.last_name       AS full_name,
       COUNT(e.score)                            AS graded_courses,
       ROUND(AVG(e.score), 1)                    AS avg_score,
       MAX(e.score)                              AS highest_score,
       RANK() OVER (ORDER BY AVG(e.score) DESC)  AS rank_by_avg
FROM   students s
       JOIN enrollments e ON e.student_id = s.student_id
WHERE  e.score IS NOT NULL
GROUP  BY s.student_id, s.first_name, s.last_name
HAVING AVG(e.score) >= 85
ORDER  BY rank_by_avg, full_name;

-- ===========================================
-- TASK A2: Course fill rate with numeric FOR loop + SELECT INTO
-- Students: Jarwin Worquie Monboe | ID: 26233  &  Nelia Pius Okumu | ID: 28215
-- ===========================================
DECLARE
  v_code      courses.course_code%TYPE;
  v_credits   courses.credits%TYPE;
  v_max       courses.max_students%TYPE;
  v_enrolled  NUMBER;
  v_fill      NUMBER(5,1);
  v_label     VARCHAR2(20);
  v_low       PLS_INTEGER := 0;   -- count of 'Low Demand'
  v_moderate  PLS_INTEGER := 0;   -- count of 'Moderate Demand'
  v_high      PLS_INTEGER := 0;   -- count of 'High Demand'
BEGIN
  FOR i IN 101 .. 115 LOOP
    -- Query 1 per course: static course data (single row, safe for SELECT INTO)
    SELECT course_code, credits, max_students
    INTO   v_code, v_credits, v_max
    FROM   courses
    WHERE  course_id = i;

    -- Query 2 per course: number of enrolled students (aggregate = always 1 row)
    SELECT COUNT(*) INTO v_enrolled FROM enrollments WHERE course_id = i;

    -- Fill rate rounded to 1 decimal; the label uses the same rounded value
    v_fill := ROUND(v_enrolled / v_max * 100, 1);

    v_label := CASE
                 WHEN v_fill < 20 THEN 'Low Demand'
                 WHEN v_fill < 50 THEN 'Moderate Demand'
                 ELSE                  'High Demand'
               END;

    -- IF statements keep one running count per label
    IF v_fill < 20 THEN
      v_low := v_low + 1;
    ELSIF v_fill < 50 THEN
      v_moderate := v_moderate + 1;
    ELSE
      v_high := v_high + 1;
    END IF;

    DBMS_OUTPUT.PUT_LINE(RPAD(v_code, 9) || ' | Credits: ' || v_credits ||
                         ' | Enrolled: ' || LPAD(v_enrolled, 2) || '/' || v_max ||
                         ' | Fill: ' || LPAD(TO_CHAR(v_fill, 'FM990.0'), 5) || '% | ' || v_label);
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('-----------------------------------');
  DBMS_OUTPUT.PUT_LINE('Low Demand courses:      ' || v_low);
  DBMS_OUTPUT.PUT_LINE('Moderate Demand courses: ' || v_moderate);
  DBMS_OUTPUT.PUT_LINE('High Demand courses:     ' || v_high);
END;
/

-- ===========================================
-- TASK B1: SQL%FOUND and SQL%ROWCOUNT
-- Students: Jarwin Worquie Monboe | ID: 26233  &  Nelia Pius Okumu | ID: 28215
-- ===========================================
BEGIN
  -- Course IDs come from a subquery on COURSES.department, not typed by hand
  UPDATE enrollments
  SET    status = 'Completed'
  WHERE  score IS NOT NULL
  AND    course_id IN (SELECT course_id
                       FROM   courses
                       WHERE  department = 'Mathematics');

  -- Check the implicit cursor attributes IMMEDIATELY after the UPDATE,
  -- because any later SQL statement overwrites them.
  IF SQL%FOUND THEN
    DBMS_OUTPUT.PUT_LINE(SQL%ROWCOUNT || ' enrollment(s) marked as Completed');
  ELSE
    DBMS_OUTPUT.PUT_LINE('No enrollments updated');
  END IF;

  -- COMMIT would have made the status change permanent for every session.
  -- ROLLBACK undoes it so the lab data stays identical for the other tasks.
  ROLLBACK;
  DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/

-- ===========================================
-- TASK B2: SQL%NOTFOUND (run 1: student 1050, course 999)
-- Students: Jarwin Worquie Monboe | ID: 26233  &  Nelia Pius Okumu | ID: 28215
-- ===========================================
DECLARE
  v_student_id enrollments.student_id%TYPE := 1050;
  v_course_id  enrollments.course_id%TYPE  := 999;   -- does not exist -> nothing deleted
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

  -- SQL%ISOPEN is always FALSE for the implicit cursor: Oracle opens it, runs the
  -- statement and closes it automatically before control returns to our code,
  -- so the developer can never observe it in the open state.
  -- COMMIT would have permanently removed the enrollment; we undo it instead.
  ROLLBACK;
END;
/

-- ===========================================
-- TASK B2: SQL%NOTFOUND (run 2: student 1050, course 105)
-- Students: Jarwin Worquie Monboe | ID: 26233  &  Nelia Pius Okumu | ID: 28215
-- ===========================================
DECLARE
  v_student_id enrollments.student_id%TYPE := 1050;
  v_course_id  enrollments.course_id%TYPE  := 105;   -- this enrollment exists -> 1 row deleted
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

  -- SQL%ISOPEN is always FALSE (see run 1): the implicit cursor is closed by Oracle
  -- as soon as the statement finishes.
  -- COMMIT would have kept the deletion; ROLLBACK restores the row.
  ROLLBACK;
END;
/

-- ===========================================
-- TASK C1: Explicit Cursor with OPEN-FETCH-CLOSE and %ROWTYPE
-- Students: Jarwin Worquie Monboe | ID: 26233  &  Nelia Pius Okumu | ID: 28215
-- ===========================================
DECLARE
  CURSOR c_cohort IS
    SELECT student_id,
           first_name || ' ' || last_name AS full_name,
           email,
           gpa
    FROM   students
    WHERE  enrollment_date = DATE '2024-09-01'
    ORDER  BY gpa DESC, student_id;        -- student_id breaks GPA ties

  v_rec       c_cohort%ROWTYPE;            -- one record shaped like the cursor's SELECT list
  v_count     PLS_INTEGER := 0;
  v_total_gpa NUMBER      := 0;
BEGIN
  OPEN c_cohort;
  LOOP
    FETCH c_cohort INTO v_rec;
    EXIT WHEN c_cohort%NOTFOUND;           -- stop when FETCH finds no more rows

    v_count     := v_count + 1;
    v_total_gpa := v_total_gpa + v_rec.gpa;   -- running total: no AVG() allowed

    DBMS_OUTPUT.PUT_LINE(v_count || '. ' || v_rec.full_name || ' (' || v_rec.student_id ||
                         ') | ' || v_rec.email || ' | GPA ' || TO_CHAR(v_rec.gpa, 'FM0.0'));
  END LOOP;
  CLOSE c_cohort;

  IF v_count > 0 THEN
    DBMS_OUTPUT.PUT_LINE('Total students: ' || v_count);
    DBMS_OUTPUT.PUT_LINE('Cohort average GPA: ' || TO_CHAR(v_total_gpa / v_count, 'FM0.00'));
  ELSE
    DBMS_OUTPUT.PUT_LINE('No students in this cohort');
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    IF c_cohort%ISOPEN THEN               -- never leave a cursor open after an error
      CLOSE c_cohort;
    END IF;
    RAISE;
END;
/

-- ===========================================
-- TASK C2: Cursor attributes %ISOPEN, %ROWCOUNT, %NOTFOUND
-- Students: Jarwin Worquie Monboe | ID: 26233  &  Nelia Pius Okumu | ID: 28215
-- ===========================================
DECLARE
  CURSOR c_emp IS
    SELECT employee_id,
           first_name || ' ' || last_name AS full_name,
           job_title,
           salary
    FROM   employees
    ORDER  BY salary DESC, employee_id;

  v_emp c_emp%ROWTYPE;

  -- Small helper so the three %ISOPEN checks print in the same format
  PROCEDURE show_state (p_when IN VARCHAR2) IS
  BEGIN
    IF c_emp%ISOPEN THEN
      DBMS_OUTPUT.PUT_LINE(p_when || ': cursor is OPEN');
    ELSE
      DBMS_OUTPUT.PUT_LINE(p_when || ': cursor is CLOSED');
    END IF;
  END show_state;
BEGIN
  show_state('Before OPEN');
  OPEN c_emp;
  show_state('After OPEN');

  LOOP
    FETCH c_emp INTO v_emp;
    EXIT WHEN c_emp%NOTFOUND;

    -- %ROWCOUNT = rows fetched so far, so it doubles as the line number
    DBMS_OUTPUT.PUT_LINE(c_emp%ROWCOUNT || '. ' || v_emp.full_name || ' | ' ||
                         v_emp.job_title || ' | ' || TO_CHAR(v_emp.salary, 'FM999,990.00'));

    EXIT WHEN c_emp%ROWCOUNT >= 5;         -- stop after the 5th printed row
  END LOOP;

  -- %ROWCOUNT is the number of rows FETCHED SO FAR (5), not the size of the result set.
  -- EMPLOYEES has 40 rows; we stopped fetching early, so the other 35 were never counted.
  DBMS_OUTPUT.PUT_LINE('%ROWCOUNT after loop: ' || c_emp%ROWCOUNT);

  CLOSE c_emp;
  show_state('After CLOSE');
EXCEPTION
  WHEN OTHERS THEN
    IF c_emp%ISOPEN THEN
      CLOSE c_emp;
    END IF;
    RAISE;
END;
/

-- ===========================================
-- TASK D1: Parameterised cursor + cursor FOR loop (course roster)
-- Students: Jarwin Worquie Monboe | ID: 26233  &  Nelia Pius Okumu | ID: 28215
-- ===========================================
DECLARE
  CURSOR c_roster (p_course_id courses.course_id%TYPE) IS
    SELECT s.first_name || ' ' || s.last_name AS full_name,
           e.score,
           e.grade
    FROM   enrollments e
           JOIN students s ON s.student_id = e.student_id
    WHERE  e.course_id = p_course_id
    ORDER  BY e.score DESC NULLS LAST, s.last_name;   -- ungraded students go last

  TYPE t_ids IS VARRAY(3) OF NUMBER;
  v_ids         t_ids := t_ids(101, 103, 110);        -- courses to report on
  v_course_name courses.course_name%TYPE;
  v_students    PLS_INTEGER;
  v_graded      PLS_INTEGER;
  v_sum         NUMBER;
BEGIN
  FOR i IN 1 .. v_ids.COUNT LOOP
    SELECT course_name INTO v_course_name FROM courses WHERE course_id = v_ids(i);
    DBMS_OUTPUT.PUT_LINE('=== Course ' || v_ids(i) || ': ' || v_course_name || ' ===');

    v_students := 0;
    v_graded   := 0;
    v_sum      := 0;

    -- The cursor FOR loop opens, fetches and closes the cursor by itself
    FOR r IN c_roster(v_ids(i)) LOOP
      v_students := v_students + 1;
      IF r.score IS NULL THEN
        DBMS_OUTPUT.PUT_LINE('  ' || RPAD(r.full_name, 20) || ' | Not graded');
      ELSE
        v_graded := v_graded + 1;
        v_sum    := v_sum + r.score;
        DBMS_OUTPUT.PUT_LINE('  ' || RPAD(r.full_name, 20) || ' | ' ||
                             TO_CHAR(r.score, 'FM990.0') || ' | Grade ' || r.grade);
      END IF;
    END LOOP;

    IF v_students = 0 THEN
      DBMS_OUTPUT.PUT_LINE('  No students enrolled');
    ELSE
      DBMS_OUTPUT.PUT_LINE('  Students: ' || v_students || ' | Graded: ' || v_graded ||
                           ' | Average of graded: ' ||
                           CASE WHEN v_graded > 0
                                THEN TO_CHAR(v_sum / v_graded, 'FM990.00')
                                ELSE 'n/a' END);
    END IF;
    DBMS_OUTPUT.PUT_LINE(' ');
  END LOOP;
END;
/

-- ===========================================
-- TASK D2: Nested cursors, parameters (two) - staff above department average
-- Students: Jarwin Worquie Monboe | ID: 26233  &  Nelia Pius Okumu | ID: 28215
-- ===========================================
DECLARE
  -- Outer cursor: one row per department
  CURSOR c_dept IS
    SELECT department_id, department_name
    FROM   departments
    ORDER  BY department_id;

  -- Inner cursor: two parameters
  CURSOR c_above (p_department employees.department%TYPE,
                  p_min_salary employees.salary%TYPE) IS
    SELECT first_name || ' ' || last_name AS full_name,
           job_title,
           salary
    FROM   employees
    WHERE  department = p_department
    AND    salary     > p_min_salary
    ORDER  BY salary DESC;

  v_avg    NUMBER;
  v_staff  PLS_INTEGER;
  v_listed PLS_INTEGER;
  v_total  PLS_INTEGER := 0;     -- employees listed across all departments
BEGIN
  FOR d IN c_dept LOOP
    -- Average salary of this department (the aggregate always returns one row)
    SELECT AVG(salary), COUNT(*)
    INTO   v_avg, v_staff
    FROM   employees
    WHERE  department = d.department_name;

    DBMS_OUTPUT.PUT_LINE('=== ' || d.department_name || ' ===');

    IF v_staff = 0 THEN
      DBMS_OUTPUT.PUT_LINE('  No staff in this department');
    ELSE
      DBMS_OUTPUT.PUT_LINE('  Average salary: ' || TO_CHAR(v_avg, 'FM999,990.00'));
      v_listed := 0;
      FOR e IN c_above(d.department_name, v_avg) LOOP
        v_listed := v_listed + 1;
        DBMS_OUTPUT.PUT_LINE('  ' || RPAD(e.full_name, 18) || ' | ' || RPAD(e.job_title, 22) ||
                             ' | ' || LPAD(TO_CHAR(e.salary, 'FM999,990.00'), 10) ||
                             ' | +' || TO_CHAR(e.salary - v_avg, 'FM999,990.00') || ' above avg');
      END LOOP;
      IF v_listed = 0 THEN
        DBMS_OUTPUT.PUT_LINE('  (nobody earns above the average)');
      END IF;
      v_total := v_total + v_listed;
    END IF;
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('-----------------------------------');
  DBMS_OUTPUT.PUT_LINE('Total employees listed: ' || v_total);
END;
/

-- ===========================================
-- TASK E1: SYS_REFCURSOR - one cursor variable, three reports
-- Students: Jarwin Worquie Monboe | ID: 26233  &  Nelia Pius Okumu | ID: 28215
-- ===========================================
-- To test the four cases, change the value of v_report and run the block again:
--   'HONOURS'  /  'PROBATION'  /  'NEW_INTAKE'  /  'ANYTHING_ELSE' (e.g. 'TEST')
DECLARE
  v_report VARCHAR2(20) := 'HONOURS';   -- <== CHANGE THIS VALUE FOR EACH RUN
  v_cur    SYS_REFCURSOR;

  -- Variables that receive each fetched row (same four columns in every query)
  v_id     students.student_id%TYPE;
  v_name   VARCHAR2(101);
  v_gpa    students.gpa%TYPE;
  v_date   students.enrollment_date%TYPE;
BEGIN
  -- Only the query changes; the fetch loop below is shared by all reports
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
    DBMS_OUTPUT.PUT_LINE('Unknown report type');   -- cursor is NOT opened
  END IF;

  IF v_cur%ISOPEN THEN
    DBMS_OUTPUT.PUT_LINE('Report: ' || v_report);
    LOOP
      FETCH v_cur INTO v_id, v_name, v_gpa, v_date;
      EXIT WHEN v_cur%NOTFOUND;
      DBMS_OUTPUT.PUT_LINE(v_id || ' | ' || RPAD(v_name, 20) || ' | GPA ' ||
                           TO_CHAR(v_gpa, 'FM0.0') || ' | ' || TO_CHAR(v_date, 'YYYY-MM-DD'));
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
-- TASK F1: FOR UPDATE / WHERE CURRENT OF - score curve for course 101
-- Students: Jarwin Worquie Monboe | ID: 26233  &  Nelia Pius Okumu | ID: 28215
-- ===========================================
DECLARE
  CURSOR c_curve IS
    SELECT enrollment_id, student_id, score, grade
    FROM   enrollments
    WHERE  course_id = 101
    AND    score IS NOT NULL
    AND    score < 80
    ORDER  BY score
    FOR UPDATE OF score, grade;     -- locks these rows while we work on them

  v_new_score enrollments.score%TYPE;
  v_new_grade enrollments.grade%TYPE;
  v_count     PLS_INTEGER := 0;
BEGIN
  FOR r IN c_curve LOOP
    v_new_score := LEAST(r.score + 3, 100);        -- +3 points, capped at 100

    -- Grade scale from Assignment 2
    v_new_grade := CASE
                     WHEN v_new_score >= 90 THEN 'A'
                     WHEN v_new_score >= 80 THEN 'B'
                     WHEN v_new_score >= 70 THEN 'C'
                     WHEN v_new_score >= 60 THEN 'D'
                     ELSE 'F'
                   END;

    -- WHERE CURRENT OF updates exactly the row the cursor is positioned on
    UPDATE enrollments
    SET    score = v_new_score,
           grade = v_new_grade
    WHERE  CURRENT OF c_curve;

    v_count := v_count + 1;
    DBMS_OUTPUT.PUT_LINE('Student ' || r.student_id || ': ' ||
                         TO_CHAR(r.score, 'FM990.0') || ' (' || r.grade || ') -> ' ||
                         TO_CHAR(v_new_score, 'FM990.0') || ' (' || v_new_grade || ')');
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('Enrollments curved: ' || v_count);

  -- FOR UPDATE protects against lost updates: other sessions cannot change or delete
  -- these rows between our SELECT and our UPDATE (they wait or get an error).
  -- The row locks are released when the transaction ends, i.e. at COMMIT or ROLLBACK.
  -- COMMIT would have made the curve permanent; ROLLBACK restores the original scores.
  ROLLBACK;
  DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/

-- ===========================================
-- TASK G1: Computer Science Course Performance Report
-- Students: Jarwin Worquie Monboe | ID: 26233  &  Nelia Pius Okumu | ID: 28215
-- ===========================================
DECLARE
  -- Outer EXPLICIT cursor: CS courses in course_code order
  CURSOR c_course IS
    SELECT course_id, course_code, course_name, instructor, max_students
    FROM   courses
    WHERE  department = 'Computer Science'
    ORDER  BY course_code;

  v_course c_course%ROWTYPE;

  -- Inner cursor with a parameter, used in cursor FOR loops
  CURSOR c_enr (p_course_id enrollments.course_id%TYPE) IS
    SELECT s.first_name || ' ' || s.last_name AS full_name,
           e.score
    FROM   enrollments e
           JOIN students s ON s.student_id = e.student_id
    WHERE  e.course_id = p_course_id
    ORDER  BY s.last_name, s.first_name;

  -- Per-course figures (reset for every course)
  v_enrolled     PLS_INTEGER;
  v_graded       PLS_INTEGER;
  v_sum          NUMBER;
  v_min          NUMBER;
  v_max          NUMBER;
  v_avg          NUMBER;
  v_label        VARCHAR2(20);
  v_below        PLS_INTEGER;
  v_below_names  VARCHAR2(1000);

  -- Overall figures for the final summary
  v_courses_done PLS_INTEGER := 0;
  v_best_avg     NUMBER;
  v_best_code    courses.course_code%TYPE;
  v_total_below  PLS_INTEGER := 0;
BEGIN
  OPEN c_course;
  LOOP
    FETCH c_course INTO v_course;
    EXIT WHEN c_course%NOTFOUND;

    v_enrolled := 0;  v_graded := 0;  v_sum := 0;
    v_min := NULL;    v_max := NULL;  v_avg := NULL;
    v_below := 0;     v_below_names := NULL;

    -- PASS 1: enrolled, graded, min, max, sum (everything computed in the loop)
    FOR r IN c_enr(v_course.course_id) LOOP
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
                 ELSE                    'Needs Attention'
               END;

    -- PASS 2: the average must be known first, so a second pass finds
    -- the students scoring below it.
    IF v_graded > 0 THEN
      FOR r IN c_enr(v_course.course_id) LOOP
        IF r.score IS NOT NULL AND r.score < v_avg THEN
          v_below := v_below + 1;
          v_below_names := v_below_names ||
                           CASE WHEN v_below_names IS NULL THEN '' ELSE ', ' END ||
                           r.full_name || ' (' || TO_CHAR(r.score, 'FM990.0') || ')';
        END IF;
      END LOOP;
    END IF;

    -- Track overall results
    v_courses_done := v_courses_done + 1;
    v_total_below  := v_total_below + v_below;
    IF v_graded > 0 AND (v_best_avg IS NULL OR v_avg > v_best_avg) THEN
      v_best_avg  := v_avg;
      v_best_code := v_course.course_code;
    END IF;

    -- Print the course block
    DBMS_OUTPUT.PUT_LINE('=== ' || v_course.course_code || ' - ' || v_course.course_name || ' ===');
    DBMS_OUTPUT.PUT_LINE('  Instructor: ' || v_course.instructor);
    DBMS_OUTPUT.PUT_LINE('  Enrolled: ' || v_enrolled || ' / ' || v_course.max_students ||
                         ' | Graded: ' || v_graded);
    IF v_graded > 0 THEN
      DBMS_OUTPUT.PUT_LINE('  Min: ' || TO_CHAR(v_min, 'FM990.0') ||
                           ' | Max: ' || TO_CHAR(v_max, 'FM990.0') ||
                           ' | Avg: ' || TO_CHAR(v_avg, 'FM990.00'));
    END IF;
    DBMS_OUTPUT.PUT_LINE('  Label: ' || v_label);
    IF v_graded > 0 THEN
      DBMS_OUTPUT.PUT_LINE('  Below average (' || v_below || '): ' ||
                           NVL(v_below_names, 'none'));
    END IF;
    DBMS_OUTPUT.PUT_LINE(' ');
  END LOOP;
  CLOSE c_course;

  DBMS_OUTPUT.PUT_LINE('========== SUMMARY ==========');
  DBMS_OUTPUT.PUT_LINE('Courses processed: ' || v_courses_done);
  IF v_best_code IS NOT NULL THEN
    DBMS_OUTPUT.PUT_LINE('Highest average: ' || v_best_code || ' (' ||
                         TO_CHAR(v_best_avg, 'FM990.00') || ')');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Highest average: no graded courses');
  END IF;
  DBMS_OUTPUT.PUT_LINE('Total below-average students: ' || v_total_below);
EXCEPTION
  WHEN OTHERS THEN
    IF c_course%ISOPEN THEN
      CLOSE c_course;
    END IF;
    RAISE;
END;
/
