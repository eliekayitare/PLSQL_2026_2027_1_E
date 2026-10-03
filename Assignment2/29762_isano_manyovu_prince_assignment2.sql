-- TASK A1: SQL Recap Queries
-- Student: Isano Manyovu Prince | ID: 29762
-- ===========================================
-- This task retrieves department summaries, employee counts, salary aggregations, 
-- and budget comparisons using joins, subqueries, group by, and having clauses.

-- Part (a): Department summary with employee counts, salary stats, and course counts
SELECT 
    d.department_name,
    d.location,
    COUNT(e.employee_id) AS num_employees,
    NVL(SUM(e.salary), 0) AS total_salary_bill,
    NVL(ROUND(AVG(e.salary), 2), 0) AS average_salary,
    (SELECT COUNT(*) FROM courses c WHERE c.department = d.department_name) AS num_courses
FROM departments d
LEFT JOIN employees e ON d.department_name = e.department
GROUP BY d.department_name, d.location
ORDER BY total_salary_bill DESC;

-- Part (b): Departments whose total salary bill exceeds their budget
SELECT 
    d.department_name,
    d.budget,
    SUM(e.salary) AS total_salary_bill,
    (SUM(e.salary) - d.budget) AS amount_over_budget
FROM departments d
JOIN employees e ON d.department_name = e.department
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget;
 
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: Isano Manyovu Prince | ID: 29762
-- ===========================================
-- This block declares scalar variables, evaluates course credit thresholds 
-- using conditional logic, and prints formatted text outputs using DBMS_OUTPUT.PUT_LINE.
SET SERVEROUTPUT ON;
DECLARE
    v_course_name VARCHAR2(100) := 'Database Management Systems';
    v_credits     NUMBER(1)     := 4;
    v_start_date  DATE          := DATE '2024-09-01';
    v_is_heavy    BOOLEAN;
    v_heavy_text  VARCHAR2(10);
BEGIN
    IF v_credits >= 3 THEN
        v_is_heavy := TRUE;
    ELSE
        v_is_heavy := FALSE;
    END IF;
    IF v_is_heavy THEN
        v_heavy_text := 'TRUE';
    ELSE
        v_heavy_text := 'FALSE';
    END IF;
    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_start_date, 'DD-MON-YY'));
    DBMS_OUTPUT.PUT_LINE('Heavy Course: ' || v_heavy_text);
END; 
 
 -- ===========================================
-- TASK B2: Course Data with %TYPE
-- Student: Isano Manyovu Prince | ID: 29762
-- ===========================================
-- This block utilizes the %TYPE attribute to declare variables matching the exact column definitions 
-- of the courses table, queries record details for course ID 110, and evaluates seating limits.
SET SERVEROUTPUT ON;
DECLARE
    v_course_name   courses.course_name%TYPE;
    v_instructor    courses.instructor%TYPE;
    v_credits       courses.credits%TYPE;
    v_max_students  courses.max_students%TYPE;
BEGIN
    SELECT course_name, instructor, credits, max_students
    INTO v_course_name, v_instructor, v_credits, v_max_students
    FROM courses
    WHERE course_id = 110;
    DBMS_OUTPUT.PUT_LINE('Course Name: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max_students);
    IF v_max_students <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Limited seats available!');
    END IF;
END;

-- ===========================================
-- TASK B3: Employee Record with %ROWTYPE
-- Student: Isano Manyovu Prince | ID: 29762
-- ===========================================
-- This block uses the %ROWTYPE attribute to fetch a complete employee row record, 
-- extracts date components, and calculates total service tenure years.
SET SERVEROUTPUT ON;
DECLARE
    v_emp       employees%ROWTYPE;
    v_hire_year NUMBER(4);
    v_service_years NUMBER(5,2);
BEGIN
    SELECT *
    INTO v_emp
    FROM employees
    WHERE employee_id = 22;
    v_hire_year := EXTRACT(YEAR FROM v_emp.hire_date);
    v_service_years := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12);
    DBMS_OUTPUT.PUT_LINE('Full Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || v_emp.salary);
    DBMS_OUTPUT.PUT_LINE('Hire Year: ' || v_hire_year);
    DBMS_OUTPUT.PUT_LINE('Years of Service: ' || v_service_years || ' complete years');
END;