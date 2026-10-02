-- ============================================================================
-- Assignment 2: PL/SQL Fundamentals
-- Student: Leon Christian | ID: 26478
-- ============================================================================

SET SERVEROUTPUT ON;

-- ============================================================================
-- SECTION A: SQL Recap
-- ============================================================================

-- Task A1(a): Department Summary Report
-- Retrieves department details, employee counts, salary stats, and course counts. 
-- Uses a LEFT JOIN to ensure departments with no employees still appear. 
-- Uses NVL to handle null sums/averages. A correlated subquery is used for the 
-- course count to prevent row multiplication (Cartesian product) that would occur 
-- if we joined the COURSES table directly.
SELECT d.department_name,
       d.location,
       COUNT(e.employee_id) AS num_employees,
       NVL(SUM(e.salary), 0) AS total_salary_bill,
       ROUND(NVL(AVG(e.salary), 0), 2) AS avg_salary,
       (SELECT COUNT(*) FROM courses c WHERE c.department = d.department_name) AS num_courses
FROM departments d
LEFT JOIN employees e ON d.department_name = e.department
GROUP BY d.department_name, d.location
ORDER BY total_salary_bill DESC;

-- Task A1(b): Departments Over Budget
-- Identifies departments where the total salary bill exceeds the allocated budget. 
-- Groups the data by department and uses the HAVING clause to filter out any 
-- departments where the total salary is less than or equal to the budget.
SELECT d.department_name,
       d.budget,
       NVL(SUM(e.salary), 0) AS total_salary_bill,
       (NVL(SUM(e.salary), 0) - d.budget) AS amount_over_budget
FROM departments d
JOIN employees e ON d.department_name = e.department
GROUP BY d.department_name, d.budget
HAVING NVL(SUM(e.salary), 0) > d.budget;

-- ============================================================================
-- SECTION B: Variables, %TYPE, %ROWTYPE and DBMS_OUTPUT
-- ============================================================================

-- Task B1: Declaring and printing initialized variables
-- Explanation: We declare variables of specific types (VARCHAR2, NUMBER, DATE, BOOLEAN). 
-- Since DBMS_OUTPUT.PUT_LINE cannot print a BOOLEAN directly, we use an IF/ELSE block 
-- to convert the boolean value into a text string ('TRUE' or 'FALSE') before printing. 
-- We also use TO_CHAR to format the date exactly as requested.
DECLARE
    v_course_name VARCHAR2(100) := 'Database Management Systems';
    v_credits     NUMBER(1) := 4;
    v_start_date  DATE := DATE '2024-09-01';
    v_is_heavy    BOOLEAN := (v_credits >= 3);
    v_heavy_text  VARCHAR2(10);
BEGIN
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
/

-- Task B2: Fetching specific course data using SELECT INTO and %TYPE
-- Explanation: We use %TYPE to declare variables that automatically match the exact 
-- data type and size of the columns in the COURSES table. The SELECT INTO statement 
-- fetches the specific row for course_id 110. Finally, an IF statement checks if the 
-- max_students is 25 or fewer to print the limited seats warning.
DECLARE
    v_course_name  courses.course_name%TYPE;
    v_instructor   courses.instructor%TYPE;
    v_credits      courses.credits%TYPE;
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
END;
/

-- Task B3: Fetching a full employee row using %ROWTYPE
-- Explanation: We declare a variable using employees%ROWTYPE, which creates a record 
-- structure that perfectly matches a single row in the EMPLOYEES table. We fetch the 
-- entire row for employee_id 22 into this variable. We then access individual columns 
-- using dot notation (e.g., v_emp.salary). We calculate the years worked using 
-- MONTHS_BETWEEN and TRUNC.
DECLARE
    v_emp          employees%ROWTYPE;
    v_years_worked NUMBER;
BEGIN
    SELECT * INTO v_emp FROM employees WHERE employee_id = 22;

    DBMS_OUTPUT.PUT_LINE('Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
    DBMS_OUTPUT.PUT_LINE('Salary: ' || v_emp.salary);
    DBMS_OUTPUT.PUT_LINE('Hire Year: ' || EXTRACT(YEAR FROM v_emp.hire_date));

    v_years_worked := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12);
    DBMS_OUTPUT.PUT_LINE('Years Worked: ' || v_years_worked);
END;
/

-- ============================================================================
-- SECTION C: IF/ELSIF/ELSE Conditions
-- ============================================================================

-- Task C1: Employee Commission Checker
-- Fetches employee 1 and evaluates their commission and salary to determine 
-- their profile category. It also calculates their total potential earnings 
-- using NVL to handle NULL commission percentages safely.
DECLARE
    v_emp_id         employees.employee_id%TYPE := 1;
    v_first_name     employees.first_name%TYPE;
    v_last_name      employees.last_name%TYPE;
    v_salary         employees.salary%TYPE;
    v_commission_pct employees.commission_pct%TYPE;
    v_total_earnings NUMBER;
BEGIN
    SELECT first_name, last_name, salary, commission_pct
    INTO v_first_name, v_last_name, v_salary, v_commission_pct
    FROM employees
    WHERE employee_id = v_emp_id;

    v_total_earnings := v_salary + (v_salary * NVL(v_commission_pct, 0));

    IF v_commission_pct IS NOT NULL AND v_salary > 80000 THEN
        DBMS_OUTPUT.PUT_LINE('High-value manager with commission');
    ELSIF v_commission_pct IS NOT NULL AND v_salary <= 80000 THEN
        DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');
    ELSIF v_commission_pct IS NULL AND v_salary > 90000 THEN
        DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Standard employee profile');
    END IF;

    DBMS_OUTPUT.PUT_LINE('Total Potential Earnings: ' || v_total_earnings);
END;
/

-- Task C2: Course Availability Check
-- Fetches course 103 and counts current enrollments. It compares the enrollment 
-- count against percentages of the maximum capacity to determine and print 
-- the availability status of the course.
DECLARE
    v_course_id    courses.course_id%TYPE := 103;
    v_course_name  courses.course_name%TYPE;
    v_max_students courses.max_students%TYPE;
    v_enrolled     NUMBER;
BEGIN
    SELECT course_name, max_students
    INTO v_course_name, v_max_students
    FROM courses
    WHERE course_id = v_course_id;

    SELECT COUNT(*)
    INTO v_enrolled
    FROM enrollments
    WHERE course_id = v_course_id;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Max Capacity: ' || v_max_students);
    DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);

    IF v_enrolled < v_max_students * 0.5 THEN
        DBMS_OUTPUT.PUT_LINE('Status: Open, plenty of seats available');
    ELSIF v_enrolled < v_max_students * 0.8 THEN
        DBMS_OUTPUT.PUT_LINE('Status: Filling up, limited seats');
    ELSIF v_enrolled < v_max_students THEN
        DBMS_OUTPUT.PUT_LINE('Status: Almost full, enroll soon');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Status: FULL, enrollment closed');
    END IF;
END;
/

-- Task C3: Student Age Check
-- Fetches student 1020 and calculates their exact age in years. It uses nested 
-- IF logic: the first block categorizes them by age group, and the second 
-- independent block checks their enrollment year to add a cohort note.
DECLARE
    v_student_id     students.student_id%TYPE := 1020;
    v_first_name     students.first_name%TYPE;
    v_last_name      students.last_name%TYPE;
    v_dob            students.date_of_birth%TYPE;
    v_enroll_date    students.enrollment_date%TYPE;
    v_age            NUMBER;
    v_enroll_year    NUMBER;
BEGIN
    SELECT first_name, last_name, date_of_birth, enrollment_date
    INTO v_first_name, v_last_name, v_dob, v_enroll_date
    FROM students
    WHERE student_id = v_student_id;

    v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_dob) / 12);
    v_enroll_year := EXTRACT(YEAR FROM v_enroll_date);

    DBMS_OUTPUT.PUT_LINE('Student: ' || v_first_name || ' ' || v_last_name);
    DBMS_OUTPUT.PUT_LINE('Age: ' || v_age);

    IF v_age < 18 THEN
        DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');
    ELSIF v_age BETWEEN 18 AND 25 THEN
        DBMS_OUTPUT.PUT_LINE('Traditional student age');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Mature student, eligible for the evening program');
    END IF;

    IF v_enroll_year = 2023 THEN
        DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Joined in ' || v_enroll_year);
    END IF;
END;
/