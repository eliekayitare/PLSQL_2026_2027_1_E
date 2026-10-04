-- =====================================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 2: PL/SQL Fundamentals (Variables, Conditions and Loops)
-- Student: Linda Rabia (29731)
-- Branch: 29731_linda_rabia_assignment2
-- Database: Oracle 21c XE, PDB: linda, Schema: lecturer
-- =====================================================================

SET SERVEROUTPUT ON;

-- =====================================================================
-- SECTION A: SQL RECAP
-- =====================================================================

-- ---------------------------------------------------------------------
-- TASK A1(a)
-- Student: Linda Rabia | ID: 29731
-- ---------------------------------------------------------------------

-- Approach:
--   * EMPLOYEES are joined with a LEFT JOIN so departments with no
--     employees still appear (showing 0).
--   * COURSES are counted with a correlated subquery. A join would
--     multiply rows (Cartesian effect), so a subquery is used instead.
--   * NVL() turns NULLs from the LEFT JOIN into 0.
--   * Order by total salary bill descending.
-- ---------------------------------------------------------------------
SELECT d.department_name,
       d.location,
       NVL(e.employee_count, 0) AS num_employees,
       NVL(e.total_salary, 0) AS total_salary_bill,
       NVL(ROUND(e.avg_salary, 2), 0) AS avg_salary,
       (SELECT COUNT(*)
FROM courses c
WHERE c.department = d.department_name) AS num_courses
FROM departments d
LEFT JOIN (
         SELECT department, COUNT(*) AS employee_count, SUM(salary) AS total_salary, AVG(salary) AS avg_salary
         FROM employees
         GROUP BY department
          )
         e ON e.department = d.department_name
ORDER BY total_salary_bill DESC;

-- ---------------------------------------------------------------------
-- TASK A1(b)
-- Student: Linda Rabia | ID: 29731
-- ---------------------------------------------------------------------
-- Using GROUP BY and HAVING, list only the departments whose total
-- salary bill is greater than their budget.
-- Shows: department name, budget, total salary bill, amount over budget.
-- ---------------------------------------------------------------------
SELECT d.department_name,
       d.budget,
       SUM(e.salary) AS total_salary_bill,
       SUM(e.salary) - d.budget AS over_budget
FROM departments d
JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget
ORDER BY over_budget DESC;






-- =====================================================================
-- SECTION B: VARIABLES, %TYPE, %ROWTYPE AND DBMS_OUTPUT
-- =====================================================================

-- ---------------------------------------------------------------------
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: Linda Rabia | ID: 29731
-- ---------------------------------------------------------------------

DECLARE
  v_course_name VARCHAR2(100) := 'Database Management Systems';
  v_credits NUMBER(1) := 4;
  v_semester_start DATE := DATE '2024-09-01';
  v_is_heavy BOOLEAN;
  v_heavy_text VARCHAR2(5);
BEGIN
  -- Derive the boolean: TRUE if credits are 3 or more.
  IF v_credits >= 3 THEN
    v_is_heavy := TRUE;
  ELSE
    v_is_heavy := FALSE;
  END IF;

  -- Convert boolean to text because DBMS_OUTPUT cannot print BOOLEAN.
  IF v_is_heavy THEN
    v_heavy_text := 'TRUE';
  ELSE
    v_heavy_text := 'FALSE';
  END IF;

  -- Print the formatted report.
  DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
  DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
  DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_semester_start, 'DD-MON-YY'));
  DBMS_OUTPUT.PUT_LINE('Heavy Course: ' || v_heavy_text);
END;
/




-- ---------------------------------------------------------------------
-- TASK B2: SELECT INTO and %TYPE
-- Student: Linda Rabia | ID: 29731
-- ---------------------------------------------------------------------

DECLARE
  v_course_name courses.course_name%TYPE;
  v_instructor courses.instructor%TYPE;
  v_credits courses.credits%TYPE;
  v_max_students courses.max_students%TYPE;
BEGIN
  SELECT course_name, instructor, credits, max_students
  INTO v_course_name, v_instructor, v_credits, v_max_students
  FROM courses
  WHERE course_id = 110;

  DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
  DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
  DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
  DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max_students);

  IF v_max_students <= 25 THEN
    DBMS_OUTPUT.PUT_LINE('Limited seats available!');
  END IF;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    DBMS_OUTPUT.PUT_LINE('Course 110 was not found.');
END;
/




-- ---------------------------------------------------------------------
-- TASK B3: %ROWTYPE and date arithmetic
-- Student: Linda Rabia | ID: 29731
-- ---------------------------------------------------------------------

DECLARE
  v_emp employees%ROWTYPE;
  v_hire_year NUMBER(4);
  v_years_serv NUMBER(3);
BEGIN
  SELECT *
  INTO v_emp
  FROM employees
  WHERE employee_id = 22;

  v_hire_year  := EXTRACT(YEAR FROM v_emp.hire_date);
  v_years_serv := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12);

  DBMS_OUTPUT.PUT_LINE('Full Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
  DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
  DBMS_OUTPUT.PUT_LINE('Salary: ' || v_emp.salary);
  DBMS_OUTPUT.PUT_LINE('Hire Year: ' || v_hire_year);
  DBMS_OUTPUT.PUT_LINE('Years of Service: ' || v_years_serv || ' complete year(s)');
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    DBMS_OUTPUT.PUT_LINE('Employee 22 was not found.');
END;
/





-- =====================================================================
-- SECTION C: IF / ELSIF / ELSE
-- =====================================================================

-- ---------------------------------------------------------------------
-- TASK C1: Employee Commission Checker
-- Student: Linda Rabia | ID: 29731
-- ---------------------------------------------------------------------

DECLARE
  v_emp employees%ROWTYPE;
  v_total_earnings NUMBER(12,2);
BEGIN
  SELECT *
  INTO v_emp
  FROM employees
  WHERE employee_id = 1;

  IF v_emp.commission_pct IS NOT NULL AND v_emp.salary > 80000 THEN
    DBMS_OUTPUT.PUT_LINE('High-value manager with commission');
  ELSIF v_emp.commission_pct IS NOT NULL AND v_emp.salary <= 80000 THEN
    DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');
  ELSIF v_emp.commission_pct IS NULL AND v_emp.salary > 90000 THEN
    DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Standard employee profile');
  END IF;

  v_total_earnings := v_emp.salary + (v_emp.salary * NVL(v_emp.commission_pct, 0));
  DBMS_OUTPUT.PUT_LINE('Total potential earnings: ' || v_total_earnings);
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    DBMS_OUTPUT.PUT_LINE('Employee 1 was not found.');
END;
/





-- ---------------------------------------------------------------------
-- TASK C2: Course Availability Check
-- Student: Linda Rabia | ID: 29731
-- ---------------------------------------------------------------------

DECLARE
  v_course_name courses.course_name%TYPE;
  v_max_students courses.max_students%TYPE;
  v_enrolled NUMBER;
  v_availability VARCHAR2(50);
BEGIN
    SELECT course_name, max_students
    INTO v_course_name, v_max_students
    FROM courses
    WHERE course_id = 103;

    SELECT COUNT(*)
    INTO v_enrolled
    FROM enrollments
    WHERE course_id = 103;

  IF v_enrolled < v_max_students * 0.5 THEN
    v_availability := 'Open, plenty of seats available';
  ELSIF v_enrolled < v_max_students * 0.8 THEN
    v_availability := 'Filling up, limited seats';
  ELSIF v_enrolled < v_max_students THEN
    v_availability := 'Almost full, enroll soon';
  ELSE
    v_availability := 'FULL, enrollment closed';
  END IF;

  DBMS_OUTPUT.PUT_LINE('Course: '            || v_course_name);
  DBMS_OUTPUT.PUT_LINE('Maximum capacity: '  || v_max_students);
  DBMS_OUTPUT.PUT_LINE('Current enrollment: '|| v_enrolled);
  DBMS_OUTPUT.PUT_LINE('Availability: '      || v_availability);
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    DBMS_OUTPUT.PUT_LINE('Course 103 was not found.');
END;
/




-- ---------------------------------------------------------------------
-- TASK C3: Student Age Check
-- Student: Linda Rabia | ID: 29731
-- ---------------------------------------------------------------------

DECLARE
  v_student students%ROWTYPE;
  v_age NUMBER(3);
  v_enroll_year NUMBER(4);
BEGIN
  SELECT *
    INTO v_student
    FROM students
   WHERE student_id = 1020;

  v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_student.date_of_birth) / 12);

  IF v_age < 18 THEN
    DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');
  ELSIF v_age BETWEEN 18 AND 25 THEN
    DBMS_OUTPUT.PUT_LINE('Traditional student age');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Mature student, eligible for the evening program');
  END IF;

  v_enroll_year := EXTRACT(YEAR FROM v_student.enrollment_date);

  IF v_enroll_year = 2023 THEN
    DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Joined in ' || v_enroll_year);
  END IF;

  DBMS_OUTPUT.PUT_LINE('Age: ' || v_age || ' years');
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    DBMS_OUTPUT.PUT_LINE('Student 1020 was not found.');
END;
/







-- =====================================================================
-- SECTION D: CASE STATEMENTS AND EXPRESSIONS
-- =====================================================================

-- ---------------------------------------------------------------------
-- TASK D1: Score to Grade Conversion
-- Student: Linda Rabia | ID: 29731
-- ---------------------------------------------------------------------

DECLARE
  v_score enrollments.score%TYPE;
  v_stored_grade enrollments.grade%TYPE;
  v_computed  VARCHAR2(20);
BEGIN
    SELECT score, grade
    INTO v_score, v_stored_grade
    FROM enrollments
    WHERE enrollment_id = 5;

  -- Searched CASE: each WHEN has its own condition.
  CASE
    WHEN v_score IS NULL THEN v_computed := 'Not yet graded';
    WHEN v_score >= 90 THEN v_computed := 'A';
    WHEN v_score >= 80 THEN v_computed := 'B';
    WHEN v_score >= 70 THEN v_computed := 'C';
    WHEN v_score >= 60 THEN v_computed := 'D';
    ELSE v_computed := 'F';
  END CASE;

  DBMS_OUTPUT.PUT_LINE('Stored grade: ' || NVL(v_stored_grade, 'NULL'));
  DBMS_OUTPUT.PUT_LINE('Computed grade: ' || v_computed);

  IF v_stored_grade = v_computed THEN
    DBMS_OUTPUT.PUT_LINE('Grade match: YES');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || v_stored_grade || ', computed ' || v_computed || ')');
  END IF;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    DBMS_OUTPUT.PUT_LINE('Enrollment 5 was not found.');
END;
/






-- ---------------------------------------------------------------------
-- TASK D2: Department Building Codes
-- Student: Linda Rabia | ID: 29731
-- ---------------------------------------------------------------------

DECLARE
  v_dept_name departments.department_name%TYPE;
  v_budget departments.budget%TYPE;
  v_building VARCHAR2(50);
  v_budget_status VARCHAR2(30);
BEGIN
    SELECT department_name, budget
    INTO v_dept_name, v_budget
    FROM departments
    WHERE department_name = 'Computer Science';

  -- Simple CASE: switch on department_name.
  v_building := CASE v_dept_name
                  WHEN 'Computer Science' THEN 'BLD-CS | ICT Wing'
                  WHEN 'Mathematics' THEN 'BLD-MT | Science Wing'
                  WHEN 'Business' THEN 'BLD-BS | Commerce Wing'
                  WHEN 'Engineering' THEN 'BLD-EN | Technical Wing'
                  WHEN 'Psychology' THEN 'BLD-PS | Humanities Wing'
                  ELSE 'BLD-GN | General Wing'
                END;

  -- CASE expression used directly in the assignment.
  v_budget_status := CASE
                       WHEN v_budget > 600000 THEN 'Well Funded'
                       WHEN v_budget >= 400000 THEN 'Adequately Funded'
                       ELSE 'Underfunded'
                     END;

  DBMS_OUTPUT.PUT_LINE('Department: ' || v_dept_name);
  DBMS_OUTPUT.PUT_LINE('Budget: ' || v_budget);
  DBMS_OUTPUT.PUT_LINE('Building: ' || v_building);
  DBMS_OUTPUT.PUT_LINE('Budget Status: '|| v_budget_status);
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    DBMS_OUTPUT.PUT_LINE('Department not found.');
END;
/






-- ---------------------------------------------------------------------
-- TASK D3: Job Title Rank
-- Student: Linda Rabia | ID: 29731
-- ---------------------------------------------------------------------

DECLARE
  v_emp employees%ROWTYPE;
  v_rank NUMBER(1);
  v_rank_title VARCHAR2(50);
  v_eligible VARCHAR2(50);
BEGIN
   SELECT *
    INTO v_emp
    FROM employees
    WHERE employee_id = 14;

  -- Searched CASE on job_title.
  CASE
    WHEN v_emp.job_title = 'Full Professor' THEN v_rank := 1; v_rank_title := 'Senior Academic';
    WHEN v_emp.job_title = 'Associate Professor' THEN v_rank := 2; v_rank_title := 'Mid Academic';
    WHEN v_emp.job_title = 'Assistant Professor' THEN v_rank := 3; v_rank_title := 'Junior Academic';
    WHEN v_emp.job_title LIKE '%Developer%' OR v_emp.job_title LIKE '%Engineer%' THEN v_rank := 4; v_rank_title := 'Technical Staff';
    WHEN v_emp.job_title LIKE '%Admin%' OR v_emp.job_title LIKE '%Coordinator%' THEN v_rank := 5; v_rank_title := 'Administrative Staff';
    ELSE v_rank := 6; v_rank_title := 'General Staff';
  END CASE;

  DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name);
  DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
  DBMS_OUTPUT.PUT_LINE('Rank: ' || v_rank);
  DBMS_OUTPUT.PUT_LINE('Rank Title: ' || v_rank_title);
  DBMS_OUTPUT.PUT_LINE('Salary: ' || v_emp.salary);

  IF v_rank <= 2 AND v_emp.salary < 100000 THEN
    v_eligible := 'Promotion eligible';
  ELSE
    v_eligible := 'Not eligible for promotion yet';
  END IF;
  DBMS_OUTPUT.PUT_LINE(v_eligible);
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    DBMS_OUTPUT.PUT_LINE('Employee 14 was not found.');
END;
/