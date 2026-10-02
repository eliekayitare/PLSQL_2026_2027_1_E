-- ===========================================
-- TASK A1(a): Department overview
-- Student: SHEMA CEDRIC | ID: 29545
-- ===========================================
-- It provides a complete summary of all the departments.
-- 1. LEFT JOIN allows inclusion of departments that do not have any employee at all (aggregates to 0/NULL).
-- 2. NVL deals with NULL aggregates of departments that do not have any employee.
-- 3. Correlated subquery calculates number of courses in each department individually.

SELECT d.department_name,
       d.location,
       COUNT(e.employee_id)                AS num_employees,
       NVL(SUM(e.salary), 0)               AS total_salary_bill,
       NVL(ROUND(AVG(e.salary), 2), 0)     AS avg_salary,
       (SELECT COUNT(*)
          FROM courses c
         WHERE c.department = d.department_name) AS num_courses
FROM   departments d
LEFT JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name, d.location
ORDER BY total_salary_bill DESC;

-- ===========================================
-- TASK A1(b): Departments over budget
-- Student: SHEMA CEDRIC | ID: 29545
-- ===========================================
-- Determines which departments have the combined payroll of their employees greater than their budgeted amount.
-- 1. INNER JOIN ensures that only those departments with active payroll of employees are selected.
-- 2. GROUP BY aggregates base measures for each department.
-- 3. HAVING uses aggregate functions to narrow down the results based on SUM condition.

SELECT d.department_name,
       d.budget,
       SUM(e.salary)            AS total_salary_bill,
       SUM(e.salary) - d.budget AS over_budget
FROM   departments d
JOIN   employees e ON e.department = d.department_name
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget;

-- ===========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: SHEMA CEDRIC | ID: 29545
-- ===========================================
-- Shows basic PL/SQL variable declaration, assignments and formatting outputs.
-- 1. Initialization of variables covers all basic data types (VARCHAR2, NUMBER, DATE, BOOLEAN).
-- 2. Direct evaluation of logical expressions into variables of type BOOLEAN.
-- 3. Use of explicit conversions (TO_CHAR) and CASE statements to properly output dates and boolean states.

DECLARE
    v_course_name VARCHAR2(100);               -- Target variable for fetched course title
    v_credits     NUMBER(1) := 4;              -- Credit weight assigned to the course
    v_sem_start   DATE := DATE '2024-09-01';   -- Academic semester launch date
    v_heavy       BOOLEAN;                     -- Flag indicating heavy workload status
BEGIN
    -- Query a valid course record from the COURSES table
    SELECT course_name INTO v_course_name
    FROM   courses
    WHERE  course_id = 101;

    -- Directly store the result of a relational evaluation into a BOOLEAN variable
    v_heavy := (v_credits >= 3);

    -- Format and display scalar values to the output buffer
    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_sem_start, 'DD-MON-YY'));
    
    -- Map non-printable BOOLEAN values to readable strings using a Searched CASE
    DBMS_OUTPUT.PUT_LINE('Heavy Course: ' || CASE WHEN v_heavy THEN 'TRUE' ELSE 'FALSE' END);
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Course not found!');
END;
/

-- ===========================================
-- TASK B2: SELECT INTO with %TYPE
-- Student: SHEMA CEDRIC | ID: 29545
-- ===========================================
-- Uses declaration of anchor attribute via %TYPE for structural integrity.
-- 1. Dynamic binding guarantees variables will change along with types in database columns.
-- 2. Acquires attributes from columns through a SINGLE implicit SELECT INTO command.
-- 3. Uses simple procedural branching for threshold logic evaluation.

DECLARE
    -- Bind scalar variable data types dynamically to table column definitions
    v_course_name  courses.course_name%TYPE;
    v_instructor   courses.instructor%TYPE;
    v_credits      courses.credits%TYPE;
    v_max_students courses.max_students%TYPE;
BEGIN
    -- Query specified course attributes into anchored target variables
    SELECT course_name, instructor, credits, max_students
    INTO   v_course_name, v_instructor, v_credits, v_max_students
    FROM   courses
    WHERE  course_id = 110;

    -- Output course details
    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max_students);

    -- Check capacity limits and output a conditional warning
    IF v_max_students <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Limited seats available!');
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Course 110 not found!');
END;
/

-- ===========================================
-- TASK B3: %ROWTYPE
-- Student: SHEMA CEDRIC | ID: 29545
-- ===========================================
-- Shows record variable encapsulation via %ROWTYPE.
-- 1. Defines a composite record based on the row format of EMPLOYEES table.
-- 2. Computes tenure in whole years by applying TRUNC and MONTHS_BETWEEN.
-- 3. Presents monetary measures using local currency strings and masks.

DECLARE
    v_emp   employees%ROWTYPE;   -- Composite record variable matching EMPLOYEES table structure
    v_years NUMBER;              -- Calculated full years of continuous service
BEGIN
    -- Extract an entire row into the single record variable
    SELECT * INTO v_emp
    FROM   employees
    WHERE  employee_id = 22;

    -- Calculate total service years, truncating fractional values for whole completed years
    v_years := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12);

    -- Access record fields using standard dot notation
    DBMS_OUTPUT.PUT_LINE('Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, 'FM999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Hire Year: ' || EXTRACT(YEAR FROM v_emp.hire_date));
    DBMS_OUTPUT.PUT_LINE('Complete Years of Service: ' || v_years);
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Employee 22 not found!');
END;
/
