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

-- ============================================================================
-- SECTION D: CASE Statements and Expressions
-- ============================================================================

-- Task D1: Score to Grade Conversion
-- Fetches enrollment data and uses a searched CASE statement to compute the 
-- letter grade based on the numeric score. It then compares the computed grade 
-- with the stored grade in the database and prints a match confirmation or discrepancy.
DECLARE
    v_enrollment_id  enrollments.enrollment_id%TYPE := 5;
    v_score          enrollments.score%TYPE;
    v_stored_grade   enrollments.grade%TYPE;
    v_computed_grade VARCHAR2(20);
BEGIN
    SELECT score, grade 
    INTO v_score, v_stored_grade
    FROM enrollments 
    WHERE enrollment_id = v_enrollment_id;

    v_computed_grade := CASE
        WHEN v_score IS NULL THEN 'Not yet graded'
        WHEN v_score >= 90 THEN 'A'
        WHEN v_score >= 80 THEN 'B'
        WHEN v_score >= 70 THEN 'C'
        WHEN v_score >= 60 THEN 'D'
        ELSE 'F'
    END;

    IF v_computed_grade = v_stored_grade THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || NVL(v_stored_grade, 'NULL') || ', computed ' || v_computed_grade || ')');
    END IF;
END;
/

-- Task D2: Department Building Codes and Funding Status
-- Fetches the Computer Science department details. Uses a simple CASE statement 
-- to assign a specific building code based on the exact department name. Then, 
-- uses a searched CASE expression to evaluate the budget and determine the funding status.
DECLARE
    v_dept_name      departments.department_name%TYPE := 'Computer Science';
    v_location       departments.location%TYPE;
    v_budget         departments.budget%TYPE;
    v_building_code  VARCHAR2(50);
    v_funding_status VARCHAR2(50);
BEGIN
    SELECT location, budget 
    INTO v_location, v_budget
    FROM departments 
    WHERE department_name = v_dept_name;

    v_building_code := CASE v_dept_name
        WHEN 'Computer Science' THEN 'BLD-CS | ICT Wing'
        WHEN 'Mathematics'      THEN 'BLD-MT | Science Wing'
        WHEN 'Business'         THEN 'BLD-BS | Commerce Wing'
        WHEN 'Engineering'      THEN 'BLD-EN | Technical Wing'
        WHEN 'Psychology'       THEN 'BLD-PS | Humanities Wing'
        ELSE 'BLD-GN | General Wing'
    END;

    v_funding_status := CASE
        WHEN v_budget > 600000 THEN 'Well Funded'
        WHEN v_budget BETWEEN 400000 AND 600000 THEN 'Adequately Funded'
        ELSE 'Underfunded'
    END;

    DBMS_OUTPUT.PUT_LINE('Department: ' || v_dept_name);
    DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_building_code);
    DBMS_OUTPUT.PUT_LINE('Budget: RWF ' || v_budget);
    DBMS_OUTPUT.PUT_LINE('Funding Status: ' || v_funding_status);
END;
/

-- Task D3: Job Title Rank and Promotion Eligibility
-- Fetches employee details and uses a searched CASE statement to assign a rank 
-- number and title based on the job title (including wildcard checks for 'Developer' 
-- or 'Engineer'). An independent IF statement then checks if the rank and salary 
-- meet the criteria for promotion eligibility.
DECLARE
    v_emp_id     employees.employee_id%TYPE := 14;
    v_first_name employees.first_name%TYPE;
    v_last_name  employees.last_name%TYPE;
    v_job_title  employees.job_title%TYPE;
    v_salary     employees.salary%TYPE;
    v_rank_num   NUMBER;
    v_rank_title VARCHAR2(50);
BEGIN
    SELECT first_name, last_name, job_title, salary
    INTO v_first_name, v_last_name, v_job_title, v_salary
    FROM employees 
    WHERE employee_id = v_emp_id;

    v_rank_num := CASE
        WHEN v_job_title = 'Full Professor' THEN 1
        WHEN v_job_title = 'Associate Professor' THEN 2
        WHEN v_job_title = 'Assistant Professor' THEN 3
        WHEN v_job_title LIKE '%Developer%' OR v_job_title LIKE '%Engineer%' THEN 4
        WHEN v_job_title LIKE '%Admin%' OR v_job_title LIKE '%Coordinator%' THEN 5
        ELSE 6
    END;

    v_rank_title := CASE v_rank_num
        WHEN 1 THEN 'Senior Academic'
        WHEN 2 THEN 'Mid Academic'
        WHEN 3 THEN 'Junior Academic'
        WHEN 4 THEN 'Technical Staff'
        WHEN 5 THEN 'Administrative Staff'
        ELSE 'General Staff'
    END;

    DBMS_OUTPUT.PUT_LINE('Name: ' || v_first_name || ' ' || v_last_name);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_job_title);
    DBMS_OUTPUT.PUT_LINE('Rank: ' || v_rank_num || ' (' || v_rank_title || ')');
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || v_salary);

    IF v_rank_num <= 2 AND v_salary < 100000 THEN
        DBMS_OUTPUT.PUT_LINE('Promotion eligible');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
    END IF;
END;
/

-- ============================================================================
-- SECTION E: Loops
-- ============================================================================

-- Task E1: Basic LOOP Tuition Fee Calculator
-- Uses a basic LOOP to iterate through courses starting at ID 101. 
-- It keeps a running total of credits and calculates the tuition (150,000 per credit). 
-- The loop exits once the total credits reach or exceed 15.
DECLARE
    v_course_id       courses.course_id%TYPE := 101;
    v_course_name     courses.course_name%TYPE;
    v_credits         courses.credits%TYPE;
    v_total_credits   NUMBER := 0;
    v_tuition_per_credit NUMBER := 150000;
    v_total_tuition   NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('--- Tuition Fee Calculator ---');
    LOOP
        SELECT course_name, credits INTO v_course_name, v_credits
        FROM courses WHERE course_id = v_course_id;

        v_total_credits := v_total_credits + v_credits;
        v_total_tuition := v_total_credits * v_tuition_per_credit;

        DBMS_OUTPUT.PUT_LINE('Added: ' || v_course_name || '(' || v_credits || ') | Total: ' || v_total_credits || ' credits | RWF ' || v_total_tuition);

        EXIT WHEN v_total_credits >= 15;
        v_course_id := v_course_id + 1;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Final Total Credits: ' || v_total_credits);
    DBMS_OUTPUT.PUT_LINE('Final Total Tuition: RWF ' || v_total_tuition);
    DBMS_OUTPUT.PUT_LINE('Average Cost Per Credit: RWF ' || (v_total_tuition / v_total_credits));
END;
/

-- Task E2: WHILE Loop Department Salary Report
-- Uses an explicit cursor and a WHILE loop to process all Computer Science employees. 
-- It tracks total salary, counts high/low earners, and identifies the highest-paid employee.
DECLARE
    CURSOR cs_emp_cursor IS
        SELECT first_name, last_name, salary
        FROM employees
        WHERE department = 'Computer Science';

    v_first_name employees.first_name%TYPE;
    v_last_name  employees.last_name%TYPE;
    v_salary     employees.salary%TYPE;

    v_total_employees NUMBER := 0;
    v_total_salary    NUMBER := 0;
    v_avg_salary      NUMBER;
    v_high_earners    NUMBER := 0;
    v_low_earners     NUMBER := 0;
    v_highest_salary  NUMBER := 0;
    v_highest_name    VARCHAR2(100);
BEGIN
    OPEN cs_emp_cursor;
    FETCH cs_emp_cursor INTO v_first_name, v_last_name, v_salary;

    WHILE cs_emp_cursor%FOUND LOOP
        v_total_employees := v_total_employees + 1;
        v_total_salary := v_total_salary + v_salary;

        IF v_salary > 75000 THEN
            v_high_earners := v_high_earners + 1;
        END IF;

        IF v_salary < 65000 THEN
            v_low_earners := v_low_earners + 1;
        END IF;

        IF v_salary > v_highest_salary THEN
            v_highest_salary := v_salary;
            v_highest_name := v_first_name || ' ' || v_last_name;
        END IF;

        FETCH cs_emp_cursor INTO v_first_name, v_last_name, v_salary;
    END LOOP;

    CLOSE cs_emp_cursor;
    v_avg_salary := v_total_salary / v_total_employees;

    DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
    DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_total_employees);
    DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || v_total_salary);
    DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' || ROUND(v_avg_salary, 2));
    DBMS_OUTPUT.PUT_LINE('High Earners(>75k): ' || v_high_earners);
    DBMS_OUTPUT.PUT_LINE('Low Earners(<65k): ' || v_low_earners);
    DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_highest_name || ' - RWF ' || v_highest_salary);
    DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/

-- Task E3: FOR Loop Academic Performance Table
-- Uses a numeric FOR loop to iterate through student IDs 1001 to 1010. 
-- It calculates performance labels and course loads using CASE statements, 
-- and keeps a running count of each performance category.
DECLARE
    v_first_name students.first_name%TYPE;
    v_last_name  students.last_name%TYPE;
    v_gpa        students.gpa%TYPE;
    v_enroll_count NUMBER;
    v_performance  VARCHAR2(30);
    v_load         VARCHAR2(30);

    v_summa_count    NUMBER := 0;
    v_magna_count    NUMBER := 0;
    v_cumlaude_count NUMBER := 0;
    v_satis_count    NUMBER := 0;
    v_probation_count NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('--- Academic Performance Table ---');
    FOR i IN 1001..1010 LOOP
        SELECT first_name, last_name, gpa
        INTO v_first_name, v_last_name, v_gpa
        FROM students WHERE student_id = i;

        SELECT COUNT(*) INTO v_enroll_count
        FROM enrollments WHERE student_id = i;

        v_performance := CASE
            WHEN v_gpa >= 3.9 THEN 'Summa Cum Laude'
            WHEN v_gpa >= 3.7 THEN 'Magna Cum Laude'
            WHEN v_gpa >= 3.5 THEN 'Cum Laude'
            WHEN v_gpa >= 3.0 THEN 'Satisfactory'
            ELSE 'Probation'
        END;

        v_load := CASE
            WHEN v_enroll_count <= 1 THEN 'Under-enrolled'
            WHEN v_enroll_count <= 3 THEN 'Normal Load'
            ELSE 'Full Load'
        END;

        DBMS_OUTPUT.PUT_LINE('ID:' || i || ' | ' || v_first_name || ' ' || v_last_name || ' | GPA:' || v_gpa || ' | ' || v_performance || ' | ' || v_load);

        CASE v_performance
            WHEN 'Summa Cum Laude' THEN v_summa_count := v_summa_count + 1;
            WHEN 'Magna Cum Laude' THEN v_magna_count := v_magna_count + 1;
            WHEN 'Cum Laude' THEN v_cumlaude_count := v_cumlaude_count + 1;
            WHEN 'Satisfactory' THEN v_satis_count := v_satis_count + 1;
            WHEN 'Probation' THEN v_probation_count := v_probation_count + 1;
        END CASE;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Total Students Printed: 10');
    DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa_count);
    DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_magna_count);
    DBMS_OUTPUT.PUT_LINE('Cum Laude: ' || v_cumlaude_count);
    DBMS_OUTPUT.PUT_LINE('Satisfactory: ' || v_satis_count);
    DBMS_OUTPUT.PUT_LINE('Probation: ' || v_probation_count);
END;
/

-- ============================================================================
-- SECTION F: Combined Challenge
-- ============================================================================

-- Task F1: Employee Profile Report
-- Combines %ROWTYPE, IF/ELSIF, CASE, and FOR loops to generate a comprehensive 
-- profile report for employee ID 5. Calculates service years, pay grade, 
-- and department statistics dynamically.
DECLARE
    v_emp        employees%ROWTYPE;
    v_years      NUMBER;
    v_status     VARCHAR2(20);
    v_pay_grade  NUMBER;
    v_raise_msg  VARCHAR2(50);
    v_proposal   NUMBER;

    v_colleagues      NUMBER := 0;
    v_highest_salary  NUMBER := 0;
    v_earn_more       NUMBER := 0;
BEGIN
    -- Step 1: Profile
    SELECT * INTO v_emp FROM employees WHERE employee_id = 5;
    v_years := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12, 1);

    IF v_years < 2 THEN
        v_status := 'Probationary';
    ELSIF v_years <= 5 THEN
        v_status := 'Confirmed';
    ELSE
        v_status := 'Senior Staff';
    END IF;

    -- Step 2: Salary Analysis
    -- Pay Grade Design: 1: <50k, 2: 50k-65k, 3: 65k-80k, 4: 80k-95k, 5: >95k
    v_pay_grade := CASE
        WHEN v_emp.salary < 50000 THEN 1
        WHEN v_emp.salary < 65000 THEN 2
        WHEN v_emp.salary < 80000 THEN 3
        WHEN v_emp.salary < 95000 THEN 4
        ELSE 5
    END;

    IF v_years > 3 AND v_emp.salary < 85000 THEN
        v_raise_msg := 'Raise recommended';
        v_proposal := v_emp.salary * 1.10;
    ELSE
        v_raise_msg := 'No raise due';
        v_proposal := v_emp.salary;
    END IF;

    -- Step 3: Department Summary
    FOR dept_emp IN (SELECT employee_id, salary FROM employees WHERE department = v_emp.department) LOOP
        IF dept_emp.employee_id != v_emp.employee_id THEN
            v_colleagues := v_colleagues + 1;
            IF dept_emp.salary > v_highest_salary THEN
                v_highest_salary := dept_emp.salary;
            END IF;
            IF dept_emp.salary > v_emp.salary THEN
                v_earn_more := v_earn_more + 1;
            END IF;
        END IF;
    END LOOP;

    -- Step 4: Report Output
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('EMPLOYEE PROFILE REPORT');
    DBMS_OUTPUT.PUT_LINE('AUCA Staff Records System');
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name || ' (ID: ' || v_emp.employee_id || ')');
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
    DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(v_emp.hire_date, 'DD-MON-YY') || ' | Years of Service: ' || v_years);
    DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_status);
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, '999,999') || ' | Pay Grade: ' || v_pay_grade);
    DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_msg);
    DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || TO_CHAR(v_proposal, '999,999'));
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleagues);
    DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TO_CHAR(v_highest_salary, '999,999'));
    DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_earn_more);
    DBMS_OUTPUT.PUT_LINE('========================================');
END;
/

-- ============================================================================
-- SECTION G: SQL
-- ============================================================================

-- Task G1: Department Salary Report via Plain SQL
-- Returns the exact same metrics as the E2 WHILE loop report using a single 
-- set-based SQL query. This demonstrates that while PL/SQL loops are great for 
-- row-by-row processing, standard SQL is often more efficient for pure aggregation.
-- We use KEEP (DENSE_RANK FIRST ORDER BY salary DESC) to safely fetch the name 
-- of the highest-paid employee without triggering ORA-00937.
SELECT 
    COUNT(*) AS total_employees,
    SUM(salary) AS total_salary_bill,
    ROUND(AVG(salary), 2) AS avg_salary,
    SUM(CASE WHEN salary > 75000 THEN 1 ELSE 0 END) AS high_earners,
    SUM(CASE WHEN salary < 65000 THEN 1 ELSE 0 END) AS low_earners,
    MAX(first_name || ' ' || last_name) KEEP (DENSE_RANK FIRST ORDER BY salary DESC) AS highest_paid_name,
    MAX(salary) AS highest_paid_salary
FROM employees
WHERE department = 'Computer Science';