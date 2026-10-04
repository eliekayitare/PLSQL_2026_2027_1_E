-- ====================================
-- SECTION A: SQL RECAP
-- Task 1(a): Department summary
-- student: Patrick NIYONKURU / ID: 20251SEN018
--========================================
-- explanatory comment:
-- This query shows every department,its location,number of employees,total salary,average salary and number of courses offered.
-- LEFT JOIN is used so that departments without employees are still shown.
-- A correlated subquery is used to count courses separately.
SELECT d.department_name,d.location,COUNT(e.employee_id) AS employee_count,NVL(SUM(e.salary),0) AS total_salary_bill,
NVL(ROUND(AVG(e.salary),2),0) AS average_salary,(SELECT COUNT(*) FROM COURSES c 
WHERE c.department = d.department_name) AS course_count FROM DEPARTMENTS d LEFT JOIN EMPLOYEES e ON e.department = d.department_name 
GROUP BY d.department_name,d.location ORDER BY total_salary_bill DESC; 


-- TASK (b) Departments over budget
-- This query calculates the total salary bill for each department and compares it with the department budget.
SELECT d.department_name,d.budget,SUM(e.salary) AS total_salary_bill,(SUM(e.salary)-d.budget) AS amount_over_budget 
FROM departments d JOIN employees e ON department_name = e.department GROUP BY d.department_name,d.budget 
HAVING SUM(e.salary) > d.budget;

-- ====================================
-- SECTION B: Variiables,%TYPE,%ROWTYPE and DBMS_OUTPUT
-- student: Patrick NIYONKURU / ID: 20251SEN018
--========================================
--Explanatory comment
--shows how to declare variable and boolean variable checks whether the course has atleast 3 credits.
SET SERVEROUTPUT ON
DECLARE
v_course_name VARCHAR2(100):= 'Database Management Systems';
v_credits NUMBER(1):= 4;
v_semester_start DATE:= DATE '2024-09-01';
v_is_heavy BOOLEAN:=(v_credits >= 3);
v_heavy_text VARCHAR2(10);
BEGIN
IF v_is_heavy THEN
v_heavy_text := 'TRUE';
ELSE
v_heavy_text := 'FALSE';
END IF;
DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_semester_start, 'DD-MON-YY'));
DBMS_OUTPUT.PUT_LINE('Heavy Course: ' || v_heavy_text);
END;
/

-- ============================================
-- Task B2: SELECT INTO with %TYPE
-- student: Patrick NIYONKURU / ID: 20251SEN018
--=============================================
-- Explanatory comment:
-- the variable use %TYPE so that their data types automatically match the corresponding table columns
SET SERVEROUTPUT ON
DECLARE
v_course_name courses.course_name%TYPE;
v_instructor courses.instructor%TYPE;
v_credits courses.credits%TYPE;
v_max_students courses.max_students%TYPE;
BEGIN
SELECT course_name, instructor, credits, max_students INTO v_course_name, v_instructor, v_credits, v_max_students FROM courses WHERE course_id = 110; 
DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max_students);
IF v_max_students <= 25 THEN
DBMS_OUTPUT.PUT_LINE('Limited seats available!');
END IF;
END;
/

-- ============================================
-- Task B3: Employee % ROWTYPE
-- student: Patrick NIYONKURU / ID: 20251SEN018
--=============================================
--%ROWTYPE creates a record with the same structure as one complete row of the employees table 
SET SERVEROUTPUT ON
DECLARE
v_emp employees%ROWTYPE;
v_hire_year NUMBER;
v_years_worked NUMBER;
BEGIN
SELECT *INTO v_emp FROM employees WHERE employee_id = 22;
v_hire_year := EXTRACT(YEAR FROM v_emp.hire_date);
v_years_worked := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12);

DBMS_OUTPUT.PUT_LINE('Full Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, '999,999'));
DBMS_OUTPUT.PUT_LINE('Hire Year: ' || v_hire_year);
DBMS_OUTPUT.PUT_LINE('Complete Years Worked: ' || v_years_worked);
END;
/
-- ============================================
-- Task C1: Employee commission checker
-- student: Patrick NIYONKURU / ID: 20251SEN018
--=============================================
-- Explanatory comment:
-- retrieves employee and use IF/ELSE to classify the employee according to commission and salary
-- NVL changes a NULL commission to zero when calculating total potential earnings.
SET SERVEROUTPUT ON
DECLARE
v_emp employees%ROWTYPE;
v_total_earnings NUMBER;
BEGIN
SELECT * INTO v_emp FROM employees WHERE employee_id = 1;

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
DBMS_OUTPUT.PUT_LINE('Total Potential Earnings: RWF ' || TO_CHAR(v_total_earnings, '999,999.00'));
END;
/

-- ============================================
-- Task C2: Course Availability check
-- student: Patrick NIYONKURU / ID: 20251SEN018
--=============================================
-- Explanatory comment:
--The IF/ELSIF conditions compares the current enrollment against percentages of the maximum capacity
SET SERVEROUTPUT ON
DECLARE
v_course_name courses.course_name%TYPE;
v_max_students courses.max_students%TYPE;
v_enrolled NUMBER;
BEGIN
SELECT course_name, max_students INTO v_course_name, v_max_students FROM courses WHERE course_id = 103;
SELECT COUNT(*)
INTO v_enrolled
FROM enrollments
WHERE course_id = 103 AND status = 'Active';
DBMS_OUTPUT.PUT_LINE('Course Name: ' || v_course_name);
DBMS_OUTPUT.PUT_LINE('Maximum Capacity: ' || v_max_students);
DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);
IF v_enrolled < v_max_students * 0.5 THEN
DBMS_OUTPUT.PUT_LINE('Availability: Open, plenty of seats available');
ELSIF v_enrolled BETWEEN v_max_students * 0.5 AND v_max_students * 0.8 THEN
DBMS_OUTPUT.PUT_LINE('Availability: Filling up, limited seats');
ELSIF v_enrolled > v_max_students * 0.8 AND v_enrolled < v_max_students THEN
DBMS_OUTPUT.PUT_LINE('Availability: Almost full, enroll soon');
ELSE
DBMS_OUTPUT.PUT_LINE('Availability: FULL, enrollment closed');
END IF;
END;
/

-- ============================================
-- Task C3: Student Age Check
-- student: Patrick NIYONKURU / ID: 20251SEN018
--=============================================
-- Explanatory comment:
-- Retrieves student 1020 and calculates the age in complete year
-- Months_between finds the number of months between the student's birthday and today and dividing by 12 converts months to years and trunc removes incomplete years.

SET SERVEROUTPUT ON 
DECLARE
v_student students%ROWTYPE;
v_age NUMBER;
v_enroll_year NUMBER;
BEGIN
SELECT * INTO v_student FROM students WHERE student_id = 1020;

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
END;
/
-- ============================================
-- Task D1: score to grade conversion
-- student: Patrick NIYONKURU / ID: 20251SEN018
--=============================================
-- Explanatory comment:
-- CASE is used because we are testing ranges than matching one exact value. After calculating the letter the grade already stored in the ENROLLMENTS TABLE
SET SERVEROUTPUT ON

DECLARE
v_score enrollments.score%TYPE;
v_stored_grade enrollments.grade%TYPE;
v_computed_grade VARCHAR2(2);
BEGIN
SELECT score, grade INTO v_score, v_stored_grade
FROM enrollments
WHERE enrollment_id = 5;
v_computed_grade := CASE
WHEN v_score IS NULL THEN 'Not yet graded'
WHEN v_score >= 90 THEN 'A'
WHEN v_score >= 80 THEN 'B'
WHEN v_score >= 70 THEN 'C'
WHEN v_score >= 60 THEN 'D'
ELSE 'F'
END;
IF NVL(v_stored_grade, 'X') = v_computed_grade THEN
DBMS_OUTPUT.PUT_LINE('Grade match: YES');
ELSE
DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || NVL(v_stored_grade, 'NULL') || ', computed ' || v_computed_grade || ')');
END IF;
END;
/

-- ============================================
-- Task D2: Department builinding codes
-- student: Patrick NIYONKURU / ID: 20251SEN018
--=============================================
-- A simple CASE compares one expression (department_name) against several exact values.

--Second CASE expression checks the department budget and produces a finding status
SET SERVEROUTPUT ON

DECLARE
v_dept departments%ROWTYPE;
v_building_code VARCHAR2(50);
v_funding_status VARCHAR2(30);
BEGIN
SELECT * INTO v_dept FROM departments WHERE department_name = 'Computer Science';

v_building_code := CASE v_dept.department_name
WHEN 'Computer Science' THEN 'BLD-CS | ICT Wing'
WHEN 'Mathematics' THEN 'BLD-MT | Science Wing'
WHEN 'Business' THEN 'BLD-BS | Commerce Wing'
WHEN 'Engineering' THEN 'BLD-EN | Technical Wing'
WHEN 'Psychology' THEN 'BLD-PS | Humanities Wing'
ELSE 'BLD-GN | General Wing'
END;
v_funding_status := CASE 
WHEN v_dept.budget > 600000 THEN 'Well Funded'
WHEN v_dept.budget BETWEEN 400000 AND 600000 THEN 'Adequately Funded'
ELSE 'Underfunded'
END;
DBMS_OUTPUT.PUT_LINE('Department: ' || v_dept.department_name);
DBMS_OUTPUT.PUT_LINE('Location Code: ' || v_building_code);
DBMS_OUTPUT.PUT_LINE('Budget Status: ' || v_funding_status);
END;
/
-- ============================================
-- Task D3: Job title rank
-- student: Patrick NIYONKURU / ID: 20251SEN018
--=============================================
-- search CASE is used because some condition involve text patterns such as titles containing developer or engineer
SET SERVEROUTPUT ON 
DECLARE
v_emp employees%ROWTYPE;
v_rank_num NUMBER;
v_rank_title VARCHAR2(30);
BEGIN
SELECT * INTO v_emp FROM employees WHERE employee_id = 14;
v_rank_title := CASE 
WHEN v_emp.job_title = 'Full Professor' THEN 'Senior Academic'
WHEN v_emp.job_title = 'Associate Professor' THEN 'Mid Academic'
WHEN v_emp.job_title = 'Assistant Professor' THEN 'Junior Academic'
WHEN v_emp.job_title LIKE '%Developer%' OR v_emp.job_title LIKE '%Engineer%' THEN 'Technical Staff'
WHEN v_emp.job_title LIKE '%Admin%' OR v_emp.job_title LIKE '%Coordinator%' THEN 'Administrative Staff'
ELSE 'General Staff'
END;
v_rank_num := CASE v_rank_title
WHEN 'Senior Academic' THEN 1
WHEN 'Mid Academic' THEN 2
WHEN 'Junior Academic' THEN 3
WHEN 'Technical Staff' THEN 4
WHEN 'Administrative Staff' THEN 5
ELSE 6
END;
DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name);
DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
DBMS_OUTPUT.PUT_LINE('Rank Number: ' || v_rank_num);
DBMS_OUTPUT.PUT_LINE('Rank Title: ' || v_rank_title);
DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, '999,999'));
IF v_rank_num <= 2 AND v_emp.salary < 100000 THEN
DBMS_OUTPUT.PUT_LINE('Promotion eligible');
ELSE
DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
END IF;
END;
/
-- ============================================
-- Task E1:Basic loop - tuition fee calculator
-- student: Patrick NIYONKURU / ID: 20251SEN018
--=============================================
-- we use basic loop
SET serveroutput on
DECLARE
v_course_id courses.course_id%TYPE := 101;
v_course_name courses.course_name%TYPE;
v_credits courses.credits%TYPE;
v_total_credits NUMBER := 0;
v_total_tuition NUMBER := 0;
v_tuition_per_credit NUMBER := 150000;
BEGIN
LOOP
SELECT course_name, credits INTO v_course_name, v_credits FROM courses WHERE course_id = v_course_id;
v_total_credits :=v_total_credits + v_credits;
v_total_tuition :=v_total_tuition +(v_credits * v_tuition_per_credit);

DBMS_OUTPUT.PUT_LINE('Added: ' || v_course_name || ' (' || v_credits || ') | Total: ' || v_total_credits || ' credits | RWF ' || TO_CHAR(v_total_tuition, 'FM9,999,999'));

EXIT WHEN v_total_credits >= 15;
v_course_id := v_course_id + 1;
END LOOP;
DBMS_OUTPUT.PUT_LINE('Final Total Credits: ' || v_total_credits);
DBMS_OUTPUT.PUT_LINE('Final Tuition: RWF ' ||TO_CHAR(v_total_tuition, 'FM9,999,999'));
DBMS_OUTPUT.PUT_LINE('Average Cost per Credit: RWF ' ||TO_CHAR(v_total_tuition / v_total_credits, 'FM999,999.00'));

END;
/

-- ============================================
-- Task E2:While loop -department salary report
-- student: Patrick NIYONKURU / ID: 20251SEN018
===============================================
-- Explanatory comment:
-- The block process computer science employees one at a time using cursor explicit cursor
SET SERVEROUTPUT ON
DECLARE
CURSOR c_emp IS 
SELECT first_name, last_name, salary 
FROM employees 
WHERE department = 'Computer Science';
v_emp c_emp%ROWTYPE;
v_total_emp NUMBER := 0;
v_total_salary NUMBER := 0;
v_high_earners NUMBER := 0;
v_low_earners NUMBER := 0;
v_max_salary NUMBER := -1;
v_highest_paid_name VARCHAR2(100) := '';
v_avg_salary NUMBER := 0;
BEGIN
OPEN c_emp;
LOOP
FETCH c_emp INTO v_emp;
EXIT WHEN c_emp%NOTFOUND;

v_total_emp := v_total_emp + 1;
v_total_salary := v_total_salary + v_emp.salary;

IF v_emp.salary > 75000 THEN
v_high_earners := v_high_earners + 1;
END IF;

IF v_emp.salary < 65000 THEN
v_low_earners := v_low_earners + 1;
END IF;

IF v_emp.salary > v_max_salary THEN
v_max_salary := v_emp.salary;
v_highest_paid_name := v_emp.first_name || ' ' || v_emp.last_name;
END IF;
END LOOP;
CLOSE c_emp;
IF v_total_emp > 0 THEN
v_avg_salary := ROUND(v_total_salary / v_total_emp, 2);
END IF;

DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_total_emp);
DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TO_CHAR(v_total_salary, '9,999,999'));
DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' || TO_CHAR(v_avg_salary, '999,999.00'));
DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high_earners);
DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low_earners);
DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_highest_paid_name || ' - RWF ' || TO_CHAR(v_max_salary, '999,999'));
 DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/

-- ============================================
-- Task E3: For loop academic performance table
-- student: Patrick NIYONKURU / ID: 20251SEN018
================================================
-- Explanatory comment:
-- the numeric FOR loop automatically counts from 1001 to 1010
-- SELECT INTO Retrieves the name and GPA 
-- A second query counts the student's enrollments.
SET SERVEROUTPUT ON
DECLARE
v_name VARCHAR2(100);
v_gpa NUMBER(3,2);
v_enroll_count NUMBER;
v_perf_label VARCHAR2(30);
v_load_label VARCHAR2(30);
v_printed_count NUMBER := 0;
    
TYPE t_perf_counts IS RECORD (
summa NUMBER := 0,
magna NUMBER := 0,
cum NUMBER := 0,
satisfactory NUMBER := 0,
probation NUMBER := 0);
v_counts t_perf_counts;
BEGIN
FOR i IN 1001..1010 LOOP
SELECT first_name || ' ' || last_name, gpa INTO v_name, v_gpa FROM students WHERE student_id = i;

SELECT COUNT(*)INTO v_enroll_count FROM enrollments WHERE student_id = i AND status = 'Active';

v_perf_label := CASE 
WHEN v_gpa >= 3.9 THEN 'Summa Cum Laude'
WHEN v_gpa >= 3.7 THEN 'Magna Cum Laude'
WHEN v_gpa >= 3.5 THEN 'Cum Laude'
WHEN v_gpa >= 3.0 THEN 'Satisfactory'
ELSE 'Probation'
END;

IF v_perf_label = 'Summa Cum Laude' THEN v_counts.summa := v_counts.summa + 1;
ELSIF v_perf_label = 'Magna Cum Laude' THEN v_counts.magna := v_counts.magna + 1;
ELSIF v_perf_label = 'Cum Laude' THEN v_counts.cum := v_counts.cum + 1;
ELSIF v_perf_label = 'Satisfactory' THEN v_counts.satisfactory := v_counts.satisfactory + 1;
ELSE v_counts.probation := v_counts.probation + 1;
END IF;
v_load_label := CASE 
WHEN v_enroll_count <= 1 THEN 'Under-enrolled'
WHEN v_enroll_count <= 3 THEN 'Normal Load'
ELSE 'Full Load'
END;
DBMS_OUTPUT.PUT_LINE('ID:' || i || ' | ' || RPAD(v_name, 15) || ' | GPA:' || v_gpa || ' | ' || RPAD(v_perf_label, 18) || ' | ' || v_load_label);
v_printed_count := v_printed_count + 1;
END LOOP;

DBMS_OUTPUT.PUT_LINE('----------------------------------------');
DBMS_OUTPUT.PUT_LINE('Total Students Printed: ' || v_printed_count);
DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_counts.summa);
DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_counts.magna);
DBMS_OUTPUT.PUT_LINE('Cum Laude: ' || v_counts.cum);
DBMS_OUTPUT.PUT_LINE('Satisfactory: ' || v_counts.satisfactory);
DBMS_OUTPUT.PUT_LINE('Probation: ' || v_counts.probation);
END;
/
-- ============================================
-- Task : F1: Combined employee profile report
-- student: Patrick NIYONKURU / ID: 20251SEN018
================================================
-- Explanatory comment:
-- this combines serval PL concepts
SET SERVEROUTPUT ON

DECLARE
v_emp employees%ROWTYPE;
v_years_service NUMBER;
v_service_status VARCHAR2(20);
v_pay_grade NUMBER;
v_raise_status VARCHAR2(30);
v_prop_salary NUMBER;
    
v_colleagues_count NUMBER := 0;
v_dept_max_salary NUMBER := 0;
v_higher_earners NUMBER := 0;
BEGIN
    
SELECT * INTO v_emp FROM employees WHERE employee_id = 5;

v_years_service := ROUND(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12, 1);
IF v_years_service < 2 THEN
v_service_status := 'Probationary';
ELSIF v_years_service <= 5 THEN
v_service_status := 'Confirmed';
ELSE
v_service_status := 'Senior Staff';
END IF;

    
v_pay_grade := CASE 
WHEN v_emp.salary < 60000 THEN 1
WHEN v_emp.salary BETWEEN 60000 AND 70000 THEN 2
WHEN v_emp.salary BETWEEN 70001 AND 80000 THEN 3
WHEN v_emp.salary BETWEEN 80001 AND 90000 THEN 4
ELSE 5
END;
IF v_years_service > 3 AND v_emp.salary < 85000 THEN
v_raise_status := 'Raise recommended';
v_prop_salary := v_emp.salary * 1.10;
ELSE
v_raise_status := 'No raise due';
v_prop_salary := v_emp.salary;
END IF;
FOR r_colleague IN (SELECT * FROM employees WHERE department = v_emp.department) LOOP
IF r_colleague.employee_id <> v_emp.employee_id THEN
v_colleagues_count := v_colleagues_count + 1;
END IF;
IF r_colleague.salary > v_dept_max_salary THEN
v_dept_max_salary := r_colleague.salary;
END IF;

IF r_colleague.salary > v_emp.salary THEN
v_higher_earners := v_higher_earners + 1;
END IF;
END LOOP;
DBMS_OUTPUT.PUT_LINE('========================================');
DBMS_OUTPUT.PUT_LINE('   EMPLOYEE PROFILE REPORT');
DBMS_OUTPUT.PUT_LINE('   AUCA Staff Records System');
DBMS_OUTPUT.PUT_LINE('========================================');
DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name || ' (ID: ' || v_emp.employee_id || ')');
DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(v_emp.hire_date, 'DD-MON-YY') || ' | Years of Service: ' || v_years_service);
DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_service_status);
DBMS_OUTPUT.PUT_LINE('----------------------------------------');
DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, '999,999') || ' | Pay Grade: ' || v_pay_grade);
DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_status);
DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || TO_CHAR(v_prop_salary, '999,999'));
DBMS_OUTPUT.PUT_LINE('----------------------------------------');
DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleagues_count);
DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TO_CHAR(v_dept_max_salary, '999,999'));
DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_higher_earners);
DBMS_OUTPUT.PUT_LINE('========================================');
END;
/

-- ============================================
-- Task : G1:computer science salary report using SQL 
-- student: Patrick NIYONKURU / ID: 20251SEN018
================================================
-- Explanatory comments:We use aggregate functions to calcutate the total employees,salary bill,average salary,high earners,low earners,and highest-paid employee
SELECT COUNT(*) AS total_employees,SUM(salary) AS total_salary_bill,ROUND(AVG(salary), 2) AS average_salary,SUM(CASE WHEN salary > 75000 THEN 1 ELSE 0 END) AS high_earners,SUM(CASE WHEN salary < 65000 THEN 1 ELSE 0 END) AS low_earners,
MAX(salary) AS highest_salary FROM employees WHERE department = 'Computer Science';




