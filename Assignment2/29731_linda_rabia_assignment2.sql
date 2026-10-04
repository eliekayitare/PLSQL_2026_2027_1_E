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
-- Declares a variable of type employees%ROWTYPE, fetches the full row
-- for employee_id 22 into it, and prints selected fields. Also computes
-- the employee's complete years of service with TRUNC on a MONTHS_BETWEEN
-- calculation (so partial years are dropped).
-- ---------------------------------------------------------------------
DECLARE
  v_emp        employees%ROWTYPE;
  v_hire_year  NUMBER(4);
  v_years_serv NUMBER(3);
BEGIN
  SELECT *
    INTO v_emp
    FROM employees
   WHERE employee_id = 22;

  v_hire_year  := EXTRACT(YEAR FROM v_emp.hire_date);
  v_years_serv := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12);

  DBMS_OUTPUT.PUT_LINE('Full Name: '   || v_emp.first_name || ' ' || v_emp.last_name);
  DBMS_OUTPUT.PUT_LINE('Department: '  || v_emp.department);
  DBMS_OUTPUT.PUT_LINE('Salary: '      || v_emp.salary);
  DBMS_OUTPUT.PUT_LINE('Hire Year: '   || v_hire_year);
  DBMS_OUTPUT.PUT_LINE('Years of Service: ' || v_years_serv || ' complete year(s)');
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    DBMS_OUTPUT.PUT_LINE('Employee 22 was not found.');
END;
/