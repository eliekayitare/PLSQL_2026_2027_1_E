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




SET SERVEROUTPUT ON;

-- ===========================================
-- TASK C1: Employee Commission Checker
-- Student: Diamant Anthony ONDO ABESSOLO | ID: 26237
-- ===========================================
DECLARE
   v_emp               employees%ROWTYPE;
   v_total_potential   NUMBER(12,2);
BEGIN
   SELECT *
   INTO v_emp
   FROM employees
   WHERE employee_id = 1;

   -- Calculate total potential earnings: salary + (salary * NVL(commission_pct, 0))
   v_total_potential := v_emp.salary + (v_emp.salary * NVL(v_emp.commission_pct, 0));

   -- Commission and Salary Classification
   IF v_emp.commission_pct IS NOT NULL AND v_emp.salary > 80000 THEN
      DBMS_OUTPUT.PUT_LINE('High-value manager with commission');
   ELSIF v_emp.commission_pct IS NOT NULL AND v_emp.salary <= 80000 THEN
      DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');
   ELSIF v_emp.commission_pct IS NULL AND v_emp.salary > 90000 THEN
      DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive');
   ELSE
      DBMS_OUTPUT.PUT_LINE('Standard employee profile');
   END IF;

   DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name);
   DBMS_OUTPUT.PUT_LINE('Salary: $' || TO_CHAR(v_emp.salary, '999,999.00'));
   DBMS_OUTPUT.PUT_LINE('Total Potential Earnings: $' || TO_CHAR(v_total_potential, '999,999.00'));
END;
/



SET SERVEROUTPUT ON;

-- ===========================================
-- TASK C2: Course Availability Check
-- Student: Diamant Anthony ONDO ABESSOLO | ID: 26237
-- ===========================================
DECLARE
   v_course_name   courses.course_name%TYPE;
   v_max_students  courses.max_students%TYPE;
   v_enrolled      NUMBER;
   v_status        VARCHAR2(100);
BEGIN

   SELECT course_name, max_students
   INTO v_course_name, v_max_students
   FROM courses
   WHERE course_id = 103;

   SELECT COUNT(*)
   INTO v_enrolled
   FROM enrollments
   WHERE course_id = 103;

   IF v_enrolled < (v_max_students * 0.5) THEN
      v_status := 'Open, plenty of seats available';
   ELSIF v_enrolled >= (v_max_students * 0.5) AND v_enrolled <= (v_max_students * 0.8) THEN
      v_status := 'Filling up, limited seats';
   ELSIF v_enrolled > (v_max_students * 0.8) AND v_enrolled < v_max_students THEN
      v_status := 'Almost full, enroll soon';
   ELSE
      v_status := 'FULL, enrollment closed';
   END IF;

   DBMS_OUTPUT.PUT_LINE('Course Name: ' || v_course_name);
   DBMS_OUTPUT.PUT_LINE('Maximum Capacity: ' || v_max_students);
   DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);
   DBMS_OUTPUT.PUT_LINE('Availability Status: ' || v_status);
END;
/


SET SERVEROUTPUT ON;

-- ===========================================
-- TASK C3: Student Age Check
-- Student: Diamant Anthony ONDO ABESSOLO | ID: 26237
-- ===========================================
DECLARE
   v_student          students%ROWTYPE;
   v_age              NUMBER;
   v_enrollment_year  NUMBER;
BEGIN
   SELECT *
   INTO v_student
   FROM students
   WHERE student_id = 1020;


   v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_student.date_of_birth) / 12);
   v_enrollment_year := EXTRACT(YEAR FROM v_student.enrollment_date);

   DBMS_OUTPUT.PUT_LINE('Student Name: ' || v_student.first_name || ' ' || v_student.last_name);
   DBMS_OUTPUT.PUT_LINE('Age: ' || v_age || ' years old');


   IF v_age < 18 THEN
      DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');
   ELSIF v_age BETWEEN 18 AND 25 THEN
      DBMS_OUTPUT.PUT_LINE('Traditional student age');
   ELSE
      DBMS_OUTPUT.PUT_LINE('Mature student, eligible for the evening program');
   END IF;


   IF v_enrollment_year = 2023 THEN
      DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
   ELSE
      DBMS_OUTPUT.PUT_LINE('Joined in ' || v_enrollment_year);
   END IF;
END;
/














