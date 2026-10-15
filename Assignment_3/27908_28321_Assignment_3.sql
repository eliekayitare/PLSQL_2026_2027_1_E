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


