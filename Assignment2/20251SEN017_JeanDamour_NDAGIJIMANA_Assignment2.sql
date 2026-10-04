-- ===================================
-- SECTION A
-- TASK A1(a): Department summary query
-- STUDENT: Jean D'Amour NDAGIJIMANA    | ID: 20251SEN017
-- ===================================
-- Explanatory Comment:
-- Query (a) uses a LEFT JOIN to include all departments regardless of employee count,coupled with a correlated subquery to fetch course counts per department without cross-joining.

SELECT
d.department_name AS "Department Name",d.location,COUNT(e.employee_id) AS "Total employees",
NVL(SUM(e.salary),0) AS "Total salary Bil",ROUND(NVL(AVG(e.salary),0),2) AS "Average Salary",
(SELECT COUNT(*) FROM courses c WHERE c.department=d.department_name) AS "Course count" 
FROM departments d LEFT JOIN employees e ON d.department_name=e.department
GROUP BY d.department_name,d.location 
ORDER BY "Total salary Bil"DESC;
-- ===================================
-- TASK A1 (b): Budget constraint evaluation
-- STUDENT: Jean D'Amour NDAGIJIMANA    | ID: 20251SEN017
-- ===================================
-- Explanatory Comment:
-- Query(b) identifies over-budget departments using GROUP BY and HAVING Clauses.

SELECT
d.department_name,
d.budget,
SUM(e.salary) AS "Total salary Bill",
(SUM(e.salary) - d.budget) AS "Amount over Budget"
FROM employees e
JOIN departments d
ON d.department_name=e.department
GROUP BY d.department_name,d.budget
HAVING SUM(e.salary) > d.budget;

-- ===================================
-- TASK B1: VARIABLES AND DBMS_OUTPUT
-- STUDENT: Jean D'Amour NDAGIJIMANA    | ID: 20251SEN017
-- ===================================
-- Explanatory Comment:
-- Demonstrates variable declarations in PL/SQL (VARCHAR2, NUMBER, DATE,BOOLEAN).
-- Converts the BOOLEAN evaluation into a string representation for DBMS_OUTPUT display.

SET SERVEROUTPUT ON

DECLARE
v_course_name VARCHAR2(100) := 'Database Management Systems';
v_credits NUMBER(1):= 4;
v_semester_start_date DATE := DATE '2024-09-01';
v_is_heavy BOOLEAN := (v_credits >= 3);
v_heavy_text VARCHAR2(5);
BEGIN
IF v_is_heavy THEN
v_heavy_text := 'TRUE';
ELSE
v_heavy_text := 'FALSE';
END IF;
DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_semester_start_date, 'DD-MON-YY'));
DBMS_OUTPUT.PUT_LINE('Heavy Course: ' || v_heavy_text);
END;
/

-- ===================================
-- TASK B2: COURSE FETCH USING %TYPE
-- STUDENT: Jean D'Amour NDAGIJIMANA    | ID: 20251SEN017
-- ===================================
-- Explanatory Comment:
-- Uses %TYPE to anchor variable data types directly to the COURSES database table columns.
-- Retrieves data using SELECT INTO and evaluates student capacity threshold.

SET SERVEROUTPUT ON

DECLARE
v_course_name courses.course_name%TYPE;
v_instructor courses.instructor%TYPE;
v_credits courses.credits%TYPE;
v_max_students courses.max_students%TYPE;
BEGIN
SELECT course_name, instructor, credits, max_students INTO v_course_name, v_instructor, v_credits, v_max_students FROM courses
WHERE course_id = 110;
DBMS_OUTPUT.PUT_LINE('Course Name: ' || v_course_name);
DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max_students);
IF v_max_students <= 25 THEN
DBMS_OUTPUT.PUT_LINE('Limited seats available!');
END IF;
END;
/

-- ===================================
-- TASK B3: EMPLOYEE ROW PROCESSING WITH %ROWTYPE
-- STUDENT: Jean D'Amour NDAGIJIMANA    | ID: 20251SEN017
-- ===================================
-- Explanatory Comment:
-- Uses %ROWTYPE to construct a record variable matching the structure of EMPLOYEES.
-- Calculates total complete years worked using MONTHS_BETWEEN and EXTRACT.

SET SERVEROUTPUT ON

DECLARE
v_emp employees%ROWTYPE;
v_hire_year NUMBER;
v_years_worked NUMBER;
BEGIN
SELECT * INTO v_emp
FROM employees
WHERE employee_id = 22;
v_hire_year := EXTRACT(YEAR FROM v_emp.hire_date);
v_years_worked := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12);
DBMS_OUTPUT.PUT_LINE('Full Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, '999,999'));
DBMS_OUTPUT.PUT_LINE('Hire Year: ' || v_hire_year);
DBMS_OUTPUT.PUT_LINE('Years Worked: ' || v_years_worked || ' complete years');
END;
/

-- ===================================
-- TASK C1: EMPLOYEE COMMISSION CHECKER
-- STUDENT: Jean D'Amour NDAGIJIMANA    | ID: 20251SEN017
-- ===================================
-- Explanatory Comment:
-- Employs nested IF-ELSIF logic to classify employees based on salary tiers and commission status.
-- Uses NVL to handle NULL commission calculations cleanly.

SET SERVEROUTPUT ON

DECLARE
v_emp_id employees.employee_id%TYPE := 1;
v_salary employees.salary%TYPE;
v_comm_pct employees.commission_pct%TYPE;
v_total_earnings NUMBER;
BEGIN
SELECT salary, commission_pct
INTO v_salary, v_comm_pct
FROM employees
WHERE employee_id = v_emp_id;
IF v_comm_pct IS NOT NULL AND v_salary > 80000 THEN
DBMS_OUTPUT.PUT_LINE('Status: High-value manager with commission');
ELSIF v_comm_pct IS NOT NULL AND v_salary <= 80000 THEN
DBMS_OUTPUT.PUT_LINE('Status: Manager with commission, standard tier');
ELSIF v_comm_pct IS NULL AND v_salary > 90000 THEN
DBMS_OUTPUT.PUT_LINE('Status: Senior employee, consider adding a commission incentive');
ELSE
DBMS_OUTPUT.PUT_LINE('Status: Standard employee profile');
END IF;
v_total_earnings := v_salary + (v_salary * NVL(v_comm_pct, 0));
DBMS_OUTPUT.PUT_LINE('Total Potential Earnings: RWF ' || TO_CHAR(v_total_earnings, '999,999.00'));
END;
/

-- ===================================
-- TASK C2: COURSE AVAILABILITY CHECK
-- STUDENT: Jean D'Amour NDAGIJIMANA    | ID: 20251SEN017
-- ===================================
-- Explanatory Comment:
-- Queries enrollment counts and evaluates enrollment percentages relative to maximum capacity.

SET SERVEROUTPUT ON

DECLARE
v_course_id courses.course_id%TYPE := 103;
v_course_name courses.course_name%TYPE;
v_max_students courses.max_students%TYPE;
v_enrolled NUMBER := 0;
v_status VARCHAR2(100);
BEGIN
SELECT course_name, max_students
INTO v_course_name, v_max_students
FROM courses
WHERE course_id = v_course_id;

SELECT COUNT(*)
INTO v_enrolled
FROM enrollments
WHERE course_id = v_course_id;
IF v_enrolled < (v_max_students * 0.5) THEN
v_status := 'Open, plenty of seats available';
ELSIF v_enrolled BETWEEN (v_max_students * 0.5) AND (v_max_students * 0.8) THEN
v_status := 'Filling up, limited seats';
ELSIF v_enrolled > (v_max_students * 0.8) AND v_enrolled < v_max_students THEN
v_status := 'Almost full, enroll soon';
ELSE
v_status := 'FULL, enrollment closed';
END IF;
DBMS_OUTPUT.PUT_LINE('Course Name: ' || v_course_name);
DBMS_OUTPUT.PUT_LINE('Max Capacity: ' || v_max_students);
DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);
DBMS_OUTPUT.PUT_LINE('Availability Status: ' || v_status);
END;
/

-- ===================================
-- TASK C3: STUDENT AGE CHECK
-- STUDENT: Jean D'Amour NDAGIJIMANA    | ID: 20251SEN017
-- ===================================
-- Explanatory Comment:
-- Calculates age based on date of birth and determines cohort notes based on enrollment date.

SET SERVEROUTPUT ON

DECLARE
v_student_id students.student_id%TYPE := 1020;
v_dob students.date_of_birth%TYPE;
v_enrollment_date students.enrollment_date%TYPE;
v_age NUMBER;
v_enroll_year VARCHAR2(4);
BEGIN
SELECT date_of_birth, enrollment_date
INTO v_dob, v_enrollment_date
FROM students
WHERE student_id = v_student_id;

v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_dob) / 12);
IF v_age < 18 THEN
DBMS_OUTPUT.PUT_LINE('Age Classification: Minor student, parental consent required');
ELSIF v_age BETWEEN 18 AND 25 THEN
DBMS_OUTPUT.PUT_LINE('Age Classification: Traditional student age');
ELSE
DBMS_OUTPUT.PUT_LINE('Age Classification: Mature student, eligible for the evening program');
END IF;
v_enroll_year := TO_CHAR(v_enrollment_date, 'YYYY');
IF v_enroll_year = '2023' THEN
DBMS_OUTPUT.PUT_LINE('Cohort Note: First-year cohort (2023)');
ELSE
DBMS_OUTPUT.PUT_LINE('Cohort Note: Joined in ' || v_enroll_year);
END IF;
END;
/

-- ===================================
-- TASK D1: SCORE TO GRADE CONVERSION
-- STUDENT: Jean D'Amour NDAGIJIMANA    | ID: 20251SEN017
-- ===================================
-- Explanatory Comment:
-- Uses a searched CASE statement to convert numeric scores into letter grades,
-- Handling NULL values and comparing results against stored values.

SET SERVEROUTPUT ON

DECLARE
v_enrollment_id enrollments.enrollment_id%TYPE := 5;
v_score enrollments.score%TYPE;
v_stored_grade  enrollments.grade%TYPE;
v_computed_grade VARCHAR2(2);
BEGIN
SELECT score, grade
INTO v_score, v_stored_grade
FROM enrollments
WHERE enrollment_id = v_enrollment_id;
CASE 
WHEN v_score IS NULL THEN v_computed_grade := 'N/A';
WHEN v_score >= 90 THEN v_computed_grade := 'A';
WHEN v_score >= 80 THEN v_computed_grade := 'B';
WHEN v_score >= 70 THEN v_computed_grade := 'C';
WHEN v_score >= 60 THEN v_computed_grade := 'D';
ELSE v_computed_grade := 'F';
END CASE;

IF v_score IS NULL THEN
DBMS_OUTPUT.PUT_LINE('Computed Grade: Not yet graded');
ELSE
DBMS_OUTPUT.PUT_LINE('Score: ' || v_score || ' | Computed Grade: ' || v_computed_grade);
END IF;
IF NVL(v_stored_grade, 'N/A') = v_computed_grade THEN
DBMS_OUTPUT.PUT_LINE('Grade match: YES');
ELSE
DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || NVL(v_stored_grade, 'NULL') || ', computed ' || v_computed_grade || ')');
END IF;
END;
/

-- ===================================
-- TASK D2: DEPARTMENT BUILDING CODES
-- STUDENT: Jean D'Amour NDAGIJIMANA    | ID: 20251SEN017
-- ===================================
-- Explanatory Comment:
-- Demonstrates a Simple CASE statement for building selection and a CASE Expression inside variable assignment.

SET SERVEROUTPUT ON

DECLARE
v_dept_rec departments%ROWTYPE;
v_bld_code VARCHAR2(50);
v_funding VARCHAR2(50);
BEGIN
SELECT * INTO v_dept_rec
FROM departments
WHERE department_name = 'Computer Science';
CASE v_dept_rec.department_name
WHEN 'Computer Science' THEN v_bld_code := 'BLD-CS | ICT Wing';
WHEN 'Mathematics' THEN v_bld_code := 'BLD-MT | Science Wing';
WHEN 'Business' THEN v_bld_code := 'BLD-BS | Commerce Wing';
WHEN 'Engineering'THEN v_bld_code := 'BLD-EN | Technical Wing';
WHEN 'Psychology'THEN v_bld_code := 'BLD-PS | Humanities Wing';
ELSE v_bld_code := 'BLD-GN | General Wing';
END CASE;
v_funding := CASE 
WHEN v_dept_rec.budget > 600000 THEN 'Well Funded'
WHEN v_dept_rec.budget BETWEEN 400000 AND 600000 THEN 'Adequately Funded'
ELSE 'Underfunded'
END;

DBMS_OUTPUT.PUT_LINE('Department: ' || v_dept_rec.department_name);
DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_bld_code);
DBMS_OUTPUT.PUT_LINE('Budget: RWF ' || TO_CHAR(v_dept_rec.budget, '999,999') || ' (' || v_funding || ')');
END;
/

-- ===================================
-- TASK D3: JOB TITLE BANK
-- STUDENT: Jean D'Amour NDAGIJIMANA    | ID: 20251SEN017
-- ===================================
-- Explanatory Comment:
-- Uses a searched CASE statement with LIKE pattern matching to rank employees and determine promotion eligibility.

SET SERVEROUTPUT ON

DECLARE
v_emp_rec employees%ROWTYPE;
v_rank_num NUMBER;
v_rank_title VARCHAR2(50);
BEGIN
SELECT * INTO v_emp_rec
FROM employees
WHERE employee_id = 14;
CASE 
WHEN v_emp_rec.job_title = 'Full Professor' THEN
v_rank_num := 1; v_rank_title := 'Senior Academic';
WHEN v_emp_rec.job_title = 'Associate Professor' THEN
v_rank_num := 2; v_rank_title := 'Mid Academic';
WHEN v_emp_rec.job_title = 'Assistant Professor' THEN
v_rank_num := 3; v_rank_title := 'Junior Academic';
WHEN v_emp_rec.job_title LIKE '%Developer%' OR v_emp_rec.job_title LIKE '%Engineer%' THEN
v_rank_num := 4; v_rank_title := 'Technical Staff';
WHEN v_emp_rec.job_title LIKE '%Admin%' OR v_emp_rec.job_title LIKE '%Coordinator%' THEN
v_rank_num := 5; v_rank_title := 'Administrative Staff';
ELSE
v_rank_num := 6; v_rank_title := 'General Staff';
END CASE;

DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp_rec.first_name || ' ' || v_emp_rec.last_name);
DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp_rec.job_title);
DBMS_OUTPUT.PUT_LINE('Rank: ' || v_rank_num || ' (' || v_rank_title || ')');
DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp_rec.salary, '999,999'));
IF v_rank_num <= 2 AND v_emp_rec.salary < 100000 THEN
DBMS_OUTPUT.PUT_LINE('Promotion Status: Promotion eligible');
ELSE
DBMS_OUTPUT.PUT_LINE('Promotion Status: Not eligible for promotion yet');
END IF;
END;
/

-- ===================================
-- TASK E1: BASIC LOOP,TUITION FEE CALCULATOR
-- STUDENT: Jean D'Amour NDAGIJIMANA    | ID: 20251SEN017
-- ===================================
-- Explanatory Comment:
-- Uses a basic LOOP construct with EXIT WHEN to accumulate course credits and fees until reaching at least 15 credits.

SET SERVEROUTPUT ON

DECLARE
c_fee_per_credit CONSTANT NUMBER := 150000;
v_curr_id courses.course_id%TYPE := 101;
v_course_name courses.course_name%TYPE;
v_credits courses.credits%TYPE;
v_total_credits NUMBER := 0;
v_total_tuition NUMBER := 0;
v_course_count NUMBER := 0;
BEGIN
LOOP
SELECT course_name, credits
INTO v_course_name, v_credits
FROM courses
WHERE course_id = v_curr_id;

v_total_credits := v_total_credits + v_credits;
v_total_tuition := v_total_credits * c_fee_per_credit;
v_course_count  := v_course_count + 1;

DBMS_OUTPUT.PUT_LINE('Added: ' || v_course_name || ' (' || v_credits || ') | Total: ' || v_total_credits || ' credits | RWF ' || TO_CHAR(v_total_tuition, '999,999,999'));

EXIT WHEN v_total_credits >= 15;
v_curr_id := v_curr_id + 1;
END LOOP;

DBMS_OUTPUT.PUT_LINE('----------------------------------------------------');
DBMS_OUTPUT.PUT_LINE('Final Total Credits: ' || v_total_credits);
DBMS_OUTPUT.PUT_LINE('Final Total Tuition: RWF ' || TO_CHAR(v_total_tuition, '999,999,999'));
DBMS_OUTPUT.PUT_LINE('Average Cost Per Credit: RWF ' || TO_CHAR(c_fee_per_credit, '999,999'));
END;
/

-- ===================================
-- TASK E2: WHILE LOOP,DEPARTMENT SALARY REPORT.
-- STUDENT: Jean D'Amour NDAGIJIMANA    | ID: 20251SEN017
-- ===================================
-- Explanatory Comment:
-- Uses an explicit cursor and a WHILE c_cs_emp%FOUND loop to process departmental salary statistics.

SET SERVEROUTPUT ON

DECLARE
CURSOR c_cs_emp IS 
SELECT first_name || ' ' || last_name AS full_name, salary
FROM employees
WHERE department = 'Computer Science';
        
v_emp_rec c_cs_emp%ROWTYPE;
v_total_emp NUMBER := 0;
v_total_salary NUMBER := 0;
v_high_earners NUMBER := 0;
v_low_earners NUMBER := 0;
v_highest_salary NUMBER := 0;
v_highest_name VARCHAR2(100) := 'N/A';
BEGIN
OPEN c_cs_emp;
FETCH c_cs_emp INTO v_emp_rec;
    
WHILE c_cs_emp%FOUND LOOP
v_total_emp    := v_total_emp + 1;
v_total_salary := v_total_salary + v_emp_rec.salary;

IF v_emp_rec.salary > 75000 THEN
v_high_earners := v_high_earners + 1;
END IF;

IF v_emp_rec.salary < 65000 THEN
v_low_earners := v_low_earners + 1;
END IF;

IF v_emp_rec.salary > v_highest_salary THEN
v_highest_salary := v_emp_rec.salary;
v_highest_name := v_emp_rec.full_name;
END IF;

FETCH c_cs_emp INTO v_emp_rec;
END LOOP;
CLOSE c_cs_emp;

DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_total_emp);
DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TO_CHAR(v_total_salary, '999,999,999'));
IF v_total_emp > 0 THEN
DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' || TO_CHAR(ROUND(v_total_salary / v_total_emp, 2), '999,999.00'));
ELSE
DBMS_OUTPUT.PUT_LINE('Average Salary: RWF 0');
END IF;
DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high_earners);
DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low_earners);
DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_highest_name || ' - RWF ' || TO_CHAR(v_highest_salary, '999,999'));
DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/

-- ===================================
-- TASK E3: FOR LOOP,ACADEMIC PERFORMANCE TABLE.
-- STUDENT: Jean D'Amour NDAGIJIMANA    | ID: 20251SEN017
-- ===================================
-- Explanatory Comment:
--Uses a numeric FOR loop (1001..1010) to iterate across student IDs and classify GPAs and course loads.

SET SERVEROUTPUT ON

DECLARE
v_name VARCHAR2(100);
v_gpa students.gpa%TYPE;
v_enroll_cnt NUMBER;
v_perf_label VARCHAR2(30);
v_load_label VARCHAR2(30);
    
v_cnt_summa NUMBER := 0;
v_cnt_magna NUMBER := 0;
v_cnt_cum NUMBER := 0;
v_cnt_sat NUMBER := 0;
v_cnt_prob NUMBER := 0;
    v_total_printed NUMBER := 0;
BEGIN
FOR i IN 1001..1010 LOOP
SELECT first_name || ' ' || last_name, gpa
INTO v_name, v_gpa
FROM students
WHERE student_id = i;

SELECT COUNT(*)
INTO v_enroll_cnt
FROM enrollments
WHERE student_id = i;
        
CASE 
WHEN v_gpa >= 3.9 THEN v_perf_label := 'Summa Cum Laude'; v_cnt_summa := v_cnt_summa + 1;
WHEN v_gpa >= 3.7 THEN v_perf_label := 'Magna Cum Laude'; v_cnt_magna := v_cnt_magna + 1;
WHEN v_gpa >= 3.5 THEN v_perf_label := 'Cum Laude'; v_cnt_cum   := v_cnt_cum + 1;
WHEN v_gpa >= 3.0 THEN v_perf_label := 'Satisfactory'; v_cnt_sat   := v_cnt_sat + 1;
ELSE v_perf_label := 'Probation'; v_cnt_prob  := v_cnt_prob + 1;
END CASE;
       
CASE 
WHEN v_enroll_cnt <= 1 THEN v_load_label := 'Under-enrolled';
WHEN v_enroll_cnt <= 3 THEN v_load_label := 'Normal Load';
ELSE v_load_label := 'Full Load';
END CASE;

DBMS_OUTPUT.PUT_LINE('ID:' || i || ' | ' || RPAD(v_name, 18) || ' | GPA:' || TO_CHAR(v_gpa, '0.0') || ' | ' || RPAD(v_perf_label, 18) || ' | ' || v_load_label);
v_total_printed := v_total_printed + 1;
END LOOP;

DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------------------');
DBMS_OUTPUT.PUT_LINE('Total Students Processed: ' || v_total_printed);
DBMS_OUTPUT.PUT_LINE('Performance Summary: Summa Cum Laude(' || v_cnt_summa || '), Magna Cum Laude(' || v_cnt_magna || '), Cum Laude(' || v_cnt_cum || '), Satisfactory(' || v_cnt_sat || '), Probation(' || v_cnt_prob || ')');
END;
/

-- ===================================
-- TASK F1: COMBINED CHALLENGE -EMPLOYEE PROFILE REPORT.
-- STUDENT: Jean D'Amour NDAGIJIMANA    | ID: 20251SEN017
-- ===================================
-- Explanatory Comment:
-- Comprehensive block combining %ROWTYPE record fetch, service calculation, searched CASE logic,
-- and a Cursor FOR Loop to compare employee salaries against departmental peers.

SET SERVEROUTPUT ON

DECLARE
v_emp_id employees.employee_id%TYPE := 5;
v_emp employees%ROWTYPE;
v_years_service NUMBER;
v_service_status VARCHAR2(30);
v_pay_grade NUMBER;
v_raise_status VARCHAR2(30);
v_prop_salary NUMBER;
v_dept_colleagues NUMBER := 0;
v_dept_max_sal   NUMBER := 0;
v_colleagues_more NUMBER := 0;
BEGIN
SELECT * INTO v_emp
FROM employees
WHERE employee_id = v_emp_id;
v_years_service := ROUND(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12, 1);
IF v_years_service < 2 THEN
v_service_status := 'Probationary';
ELSIF v_years_service BETWEEN 2 AND 5 THEN
v_service_status := 'Confirmed';
ELSE
v_service_status := 'Senior Staff';
END IF;

CASE 
WHEN v_emp.salary <= 50000 THEN v_pay_grade := 1;
WHEN v_emp.salary <= 70000 THEN v_pay_grade := 2;
WHEN v_emp.salary <= 85000 THEN v_pay_grade := 3;
WHEN v_emp.salary <= 100000 THEN v_pay_grade := 4;
ELSE v_pay_grade := 5;
END CASE;

IF v_years_service > 3 AND v_emp.salary < 85000 THEN
v_raise_status := 'Raise recommended';
v_prop_salary  := v_emp.salary * 1.10;
ELSE
v_raise_status := 'No raise due';
v_prop_salary  := v_emp.salary;
END IF;

FOR c IN (SELECT employee_id, salary FROM employees WHERE department = v_emp.department) LOOP
IF c.employee_id != v_emp_id THEN
v_dept_colleagues := v_dept_colleagues + 1;
IF c.salary > v_emp.salary THEN
v_colleagues_more := v_colleagues_more + 1;
END IF;
END IF;

IF c.salary > v_dept_max_sal THEN
v_dept_max_sal := c.salary;
END IF;
END LOOP;

DBMS_OUTPUT.PUT_LINE('========================================');
DBMS_OUTPUT.PUT_LINE('        EMPLOYEE PROFILE REPORT         ');
DBMS_OUTPUT.PUT_LINE('       AUCA Staff Records System        ');
DBMS_OUTPUT.PUT_LINE('========================================');
DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name || ' (ID: ' || v_emp.employee_id || ')');
DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(v_emp.hire_date, 'DD-MON-YY') || ' | Years of Service: ' || v_years_service);
DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_service_status);
DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, '999,999') || ' | Pay Grade: ' || v_pay_grade);
DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_status);
DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || TO_CHAR(v_prop_salary, '999,999'));
DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_dept_colleagues);
DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TO_CHAR(v_dept_max_sal, '999,999'));
DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_colleagues_more);
DBMS_OUTPUT.PUT_LINE('========================================');
END;
/

-- ===================================
-- TASK G1: PURE SQL AGGREGATE VERIFICATION
-- STUDENT: Jean D'Amour NDAGIJIMANA    | ID: 20251SEN017
-- ===================================
-- Explanatory Comment:
-- Set-based SQL query producing identical aggregated metrics as the PL/SQL WHILE loop in Task E2.

SELECT 
COUNT(*) AS total_employees,
SUM(salary) AS total_salary_bill,
ROUND(AVG(salary), 2) AS avg_salary,
COUNT(CASE WHEN salary > 75000 THEN 1 END) AS high_earners,
COUNT(CASE WHEN salary < 65000 THEN 1 END) AS low_earners,
MAX(first_name || ' ' || last_name) KEEP (DENSE_RANK LAST ORDER BY salary) AS highest_paid_name,
MAX(salary) AS highest_salary
FROM employees
WHERE department = 'Computer Science';