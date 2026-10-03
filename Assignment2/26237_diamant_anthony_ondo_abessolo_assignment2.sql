SET SERVEROUTPUT ON;

-- ===========================================
-- TASK A1(a): Department Salary Bill and Course Count
-- Student: Diamant Anthony ONDO ABESSOLO | ID: 26237
-- ===========================================
SELECT 
    d.department_name,
    d.location,
    COUNT(e.employee_id) AS num_employees,
    NVL(SUM(e.salary), 0) AS total_salary_bill,
    ROUND(NVL(AVG(e.salary), 0), 2) AS avg_salary,
    (
        SELECT COUNT(*)
        FROM courses c
        WHERE c.department = d.department_name
    ) AS num_courses
FROM departments d
LEFT JOIN employees e 
    ON e.department = d.department_name
GROUP BY 
    d.department_name, 
    d.location
ORDER BY 
    total_salary_bill DESC;


-- ===========================================
-- TASK A1(b): Over-Budget Departments Analysis
-- Student: Diamant Anthony ONDO ABESSOLO | ID: 26237
-- ===========================================
SELECT 
    d.department_name,
    d.budget,
    SUM(e.salary) AS total_salary_bill,
    (SUM(e.salary) - d.budget) AS over_budget_amount
FROM departments d
JOIN employees e 
    ON e.department = d.department_name
GROUP BY 
    d.department_name, 
    d.budget
HAVING 
    SUM(e.salary) > d.budget;

-- ===========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: Diamant Anthony ONDO ABESSOLO | ID: 26237
-- ===========================================
DECLARE
   v_course_name   VARCHAR2(100) := 'Database Management Systems';
   v_credits       NUMBER(1)     := 4;
   v_start_date    DATE          := DATE '2024-09-01';
   v_is_heavy      BOOLEAN       := (v_credits >= 3);
   v_heavy_str     VARCHAR2(5);
BEGIN
   IF v_is_heavy THEN
      v_heavy_str := 'TRUE';
   ELSE
      v_heavy_str := 'FALSE';
   END IF;

   DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
   DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
   DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_start_date, 'DD-MON-YY'));
   DBMS_OUTPUT.PUT_LINE('Heavy Course: ' || v_heavy_str);
END;
/

-- ===========================================
-- TASK B2: %TYPE Variables and Conditional Check
-- Student: Diamant Anthony ONDO ABESSOLO | ID: 26237
-- ===========================================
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

   DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
   DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
   DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
   DBMS_OUTPUT.PUT_LINE('Max Seats: ' || v_max_students);

   IF v_max_students <= 25 THEN
      DBMS_OUTPUT.PUT_LINE('Limited seats available!');
   END IF;
END;
/


-- ===========================================
-- TASK B3: %ROWTYPE Record Variable and Hire Year Calculation
-- Student: Diamant Anthony ONDO ABESSOLO | ID: 26237
-- ===========================================
DECLARE
   v_emp          employees%ROWTYPE;
   v_hire_year    NUMBER;
   v_years_worked NUMBER;
BEGIN
   SELECT *
   INTO v_emp
   FROM employees
   WHERE employee_id = 22;

   v_hire_year    := EXTRACT(YEAR FROM v_emp.hire_date);
   v_years_worked := FLOOR(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12);

   DBMS_OUTPUT.PUT_LINE('Full Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
   DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
   DBMS_OUTPUT.PUT_LINE('Salary: $' || TO_CHAR(v_emp.salary, '999,999.00'));
   DBMS_OUTPUT.PUT_LINE('Hire Year: ' || v_hire_year);
   DBMS_OUTPUT.PUT_LINE('Years Worked: ' || v_years_worked || ' complete years');
END;
/

