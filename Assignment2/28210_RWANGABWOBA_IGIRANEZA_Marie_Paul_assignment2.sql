SET SERVEROUTPUT ON;

-- ===========================================
--  A1(a): Department Statistics
-- Student: RWANGABWOBA IGIRANEZA Marie Paul | ID: 28210
-- ===========================================
-- I used a LEFT JOIN between DEPARTMENTS and EMPLOYEES so that departments
-- with no employees still appear with a count of 0. I used NVL to handle NULLs
-- in the SUM and AVG functions. For the course count, I used a correlated subquery
-- because joining COURSES and EMPLOYEES to DEPARTMENTS would create a Cartesian product.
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

-- ===========================================
-- TASK A1(b): Departments Over Budget
-- Student: RWANGABWOBA IGIRANEZA Marie Paul | ID: 28210
-- ===========================================
-- I used a JOIN, grouped by department, and used the HAVING clause to find 
-- departments where the total salary is greater than the budget.
SELECT d.department_name, 
       d.budget, 
       SUM(e.salary) AS total_salary_bill, 
       (SUM(e.salary) - d.budget) AS amount_over_budget
FROM departments d
JOIN employees e ON d.department_name = e.department
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget;

-- ===========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: Marie Paul Rwangabwoba Igiraneza | ID: 28210
-- ===========================================
-- I declared four variables and used an IF statement to check the credits.
-- I printed the boolean as text because DBMS_OUTPUT cannot print a BOOLEAN directly.
DECLARE
    v_course_name VARCHAR2(100) := 'Database Management Systems';
    v_credits NUMBER(1) := 4;
    v_semester_start DATE := DATE '2024-09-01';
    v_is_heavy BOOLEAN;
    v_heavy_text VARCHAR2(5);
BEGIN
    v_is_heavy := (v_credits >= 3);
    IF v_is_heavy THEN v_heavy_text := 'TRUE'; ELSE v_heavy_text := 'FALSE'; END IF;
    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_semester_start, 'DD-MON-YY'));
    DBMS_OUTPUT.PUT_LINE('Heavy Course: ' || v_heavy_text);
END;
/

-- ===========================================
-- TASK B2: SELECT INTO and %TYPE
-- Student: RWANGABWOBA IGIRANEZA Marie Paul | ID: 28210
-- ===========================================
-- I used %TYPE to declare variables that match the exact data types of the COURSES table columns.
-- I fetched course 110 and printed an alert if the max students was 25 or fewer.
DECLARE
    v_course_name courses.course_name%TYPE;
    v_instructor courses.instructor%TYPE;
    v_credits courses.credits%TYPE;
    v_max_students courses.max_students%TYPE;
BEGIN
    SELECT course_name, instructor, credits, max_students
    INTO v_course_name, v_instructor, v_credits, v_max_students
    FROM courses WHERE course_id = 110;
    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max_students);
    IF v_max_students <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Limited seats available!');
    END IF;
END;
/

-- ===========================================
-- TASK B3: %ROWTYPE
-- Student: Marie Paul Rwangabwoba Igiraneza | ID: 28210
-- ===========================================
-- I used %ROWTYPE to fetch an entire row from the EMPLOYEES table.
-- I calculated the years of service using MONTHS_BETWEEN and TRUNC.
DECLARE
    v_emp employees%ROWTYPE;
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

-- ===========================================
-- TASK C1: Employee Commission Checker
-- Student: Marie Paul Rwangabwoba Igiraneza | ID: 28210
-- ===========================================
-- I fetched employee 1 and used IF/ELSIF/ELSE to check commission_pct and salary.
-- I calculated potential earnings using NVL for the NULL commission.
DECLARE
    v_emp employees%ROWTYPE;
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
    DBMS_OUTPUT.PUT_LINE('Total potential earnings: ' || (v_emp.salary + (v_emp.salary * NVL(v_emp.commission_pct, 0))));
END;
/

-- ===========================================
-- TASK C2: Course Availability Check
-- Student: Marie Paul Rwangabwoba Igiraneza | ID: 28210
-- ===========================================
-- I counted the enrollments for course 103 and used IF/ELSIF to categorize
-- the availability based on the percentage of seats filled.
DECLARE
    v_max NUMBER;
    v_enrolled NUMBER;
    v_course_name VARCHAR2(100);
BEGIN
    SELECT course_name, max_students INTO v_course_name, v_max FROM courses WHERE course_id = 103;
    SELECT COUNT(*) INTO v_enrolled FROM enrollments WHERE course_id = 103;
    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Max Capacity: ' || v_max);
    DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);
    IF v_enrolled < v_max * 0.5 THEN
        DBMS_OUTPUT.PUT_LINE('Open, plenty of seats available');
    ELSIF v_enrolled BETWEEN v_max * 0.5 AND v_max * 0.8 THEN
        DBMS_OUTPUT.PUT_LINE('Filling up, limited seats');
    ELSIF v_enrolled > v_max * 0.8 AND v_enrolled < v_max THEN
        DBMS_OUTPUT.PUT_LINE('Almost full, enroll soon');
    ELSE
        DBMS_OUTPUT.PUT_LINE('FULL, enrollment closed');
    END IF;
END;
/

-- ===========================================
-- TASK C3: Student Age Check
-- Student: Marie Paul Rwangabwoba Igiraneza | ID: 28210
-- ===========================================
-- I changed the student ID from 1020 to 1051 because 1020 did not exist in my database.
-- I added an EXCEPTION handler to prevent the program from crashing if an ID is missing.
DECLARE
    v_dob DATE;
    v_enr_date DATE;
    v_age NUMBER;
BEGIN
    SELECT date_of_birth, enrollment_date 
    INTO v_dob, v_enr_date 
    FROM students 
    WHERE student_id = 1051;

    v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_dob) / 12);

    IF v_age < 18 THEN
        DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');
    ELSIF v_age BETWEEN 18 AND 25 THEN
        DBMS_OUTPUT.PUT_LINE('Traditional student age');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Mature student, eligible for the evening program');
    END IF;

    IF EXTRACT(YEAR FROM v_enr_date) = 2023 THEN
        DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Joined in ' || EXTRACT(YEAR FROM v_enr_date));
    END IF;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Error: Student ID not found in the database.');
END;
/

-- ===========================================
-- TASK D1: Score to Grade Conversion
-- Student: RWANGABWOBA IGIRANEZA Marie Paul | ID: 28210
-- I used a searched CASE statement to convert a numeric score into a letter grade,
-- and compared it to the stored grade.
-- ===========================================

DECLARE
    v_score enrollments.score%TYPE;
    v_grade enrollments.grade%TYPE;
    v_computed_grade VARCHAR2(50); -- Changed to 50 to fit 'Not yet graded'
BEGIN
    SELECT score, grade INTO v_score, v_grade FROM enrollments WHERE enrollment_id = 5;
    
    CASE
        WHEN v_score IS NULL THEN
            v_computed_grade := 'Not yet graded';
        WHEN v_score >= 90 THEN
            v_computed_grade := 'A';
        WHEN v_score >= 80 THEN
            v_computed_grade := 'B';
        WHEN v_score >= 70 THEN
            v_computed_grade := 'C';
        WHEN v_score >= 60 THEN
            v_computed_grade := 'D';
        ELSE
            v_computed_grade := 'F';
    END CASE;
    
    IF v_computed_grade = v_grade THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || v_grade || ', computed ' || v_computed_grade || ')');
    END IF;
END;
/
-- ===========================================
-- TASK D2: Department Building Codes
-- Student: RWANGABWOBA IGIRANEZA Marie Paul | ID: 28210
-- ===========================================
-- I used a simple CASE for the building code and a searched CASE for the budget status.
DECLARE
    v_dept_name VARCHAR2(50);
    v_budget NUMBER;
    v_building VARCHAR2(100);
    v_status VARCHAR2(50);
BEGIN
    SELECT department_name, budget INTO v_dept_name, v_budget FROM departments WHERE department_name = 'Computer Science';
    CASE v_dept_name
        WHEN 'Computer Science' THEN v_building := 'BLD-CS | ICT Wing';
        WHEN 'Mathematics' THEN v_building := 'BLD-MT | Science Wing';
        WHEN 'Business' THEN v_building := 'BLD-BS | Commerce Wing';
        WHEN 'Engineering' THEN v_building := 'BLD-EN | Technical Wing';
        WHEN 'Psychology' THEN v_building := 'BLD-PS | Humanities Wing';
        ELSE v_building := 'BLD-GN | General Wing';
    END CASE;
    CASE 
        WHEN v_budget > 600000 THEN v_status := 'Well Funded';
        WHEN v_budget BETWEEN 400000 AND 600000 THEN v_status := 'Adequately Funded';
        ELSE v_status := 'Underfunded';
    END CASE;
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_dept_name);
    DBMS_OUTPUT.PUT_LINE('Building: ' || v_building);
    DBMS_OUTPUT.PUT_LINE('Budget Status: ' || v_status);
END;
/

-- ===========================================
-- TASK D3: Job Title Rank
-- Student: RWANGABWOBA IGIRANEZA Marie Paul | ID: 28210
-- ===========================================
-- I used a searched CASE with LIKE to assign a rank based on job_title.
DECLARE
    v_emp employees%ROWTYPE;
    v_rank NUMBER;
    v_rank_title VARCHAR2(50);
BEGIN
    SELECT * INTO v_emp FROM employees WHERE employee_id = 14;
    CASE 
        WHEN v_emp.job_title = 'Full Professor' THEN v_rank := 1; v_rank_title := 'Senior Academic';
        WHEN v_emp.job_title = 'Associate Professor' THEN v_rank := 2; v_rank_title := 'Mid Academic';
        WHEN v_emp.job_title = 'Assistant Professor' THEN v_rank := 3; v_rank_title := 'Junior Academic';
        WHEN v_emp.job_title LIKE '%Developer%' OR v_emp.job_title LIKE '%Engineer%' THEN v_rank := 4; v_rank_title := 'Technical Staff';
        WHEN v_emp.job_title LIKE '%Admin%' OR v_emp.job_title LIKE '%Coordinator%' THEN v_rank := 5; v_rank_title := 'Administrative Staff';
        ELSE v_rank := 6; v_rank_title := 'General Staff';
    END CASE;
    DBMS_OUTPUT.PUT_LINE('Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
    DBMS_OUTPUT.PUT_LINE('Rank: ' || v_rank || ' - ' || v_rank_title);
    DBMS_OUTPUT.PUT_LINE('Salary: ' || v_emp.salary);
    IF v_rank <= 2 AND v_emp.salary < 100000 THEN
        DBMS_OUTPUT.PUT_LINE('Promotion eligible');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
    END IF;
END;
/

-- ===========================================
-- TASK E1: Basic LOOP Tuition Fee Calculator
-- Student: RWANGABWOBA IGIRANEZA Marie Paul | ID: 28210
-- ===========================================
-- I used a basic LOOP with EXIT WHEN to process courses until the total credits reached 15.
DECLARE
    v_total_credits NUMBER := 0;
    v_total_cost NUMBER := 0;
    v_course_id NUMBER := 101;
    v_course_name courses.course_name%TYPE;
    v_credits courses.credits%TYPE;
    v_tuition_per_credit NUMBER := 150000;
BEGIN
    LOOP
        EXIT WHEN v_total_credits >= 15 OR v_course_id > 115;
        SELECT course_name, credits INTO v_course_name, v_credits FROM courses WHERE course_id = v_course_id;
        v_total_credits := v_total_credits + v_credits;
        v_total_cost := v_total_cost + (v_credits * v_tuition_per_credit);
        DBMS_OUTPUT.PUT_LINE('Added: ' || v_course_name || ' (' || v_credits || ') | Total: ' || v_total_credits || ' credits | RWF ' || TO_CHAR(v_total_cost, '999,999,999'));
        v_course_id := v_course_id + 1;
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('---');
    DBMS_OUTPUT.PUT_LINE('Final Total: ' || v_total_credits || ' credits | RWF ' || TO_CHAR(v_total_cost, '999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Average cost per credit: RWF ' || TO_CHAR(v_total_cost / v_total_credits, '999,999.99'));
END;
/

-- ===========================================
-- TASK E2: WHILE Loop Department Salary Report
-- Student: RWANGANWOBA IGIRANEZA Marie Paul | ID: 28210
-- ===========================================
-- I used an explicit cursor and a WHILE loop with %FOUND to process Computer Science employees.
DECLARE
    CURSOR emp_cursor IS SELECT first_name, last_name, salary FROM employees WHERE department = 'Computer Science';
    v_emp_rec emp_cursor%ROWTYPE;
    v_total_emp NUMBER := 0;
    v_total_salary NUMBER := 0;
    v_high_earners NUMBER := 0;
    v_low_earners NUMBER := 0;
    v_max_salary NUMBER := 0;
    v_highest_paid VARCHAR2(100) := 'None';
BEGIN
    OPEN emp_cursor;
    FETCH emp_cursor INTO v_emp_rec;
    WHILE emp_cursor%FOUND LOOP
        v_total_emp := v_total_emp + 1;
        v_total_salary := v_total_salary + v_emp_rec.salary;
        IF v_emp_rec.salary > 75000 THEN v_high_earners := v_high_earners + 1; END IF;
        IF v_emp_rec.salary < 65000 THEN v_low_earners := v_low_earners + 1; END IF;
        IF v_emp_rec.salary > v_max_salary THEN
            v_max_salary := v_emp_rec.salary;
            v_highest_paid := v_emp_rec.first_name || ' ' || v_emp_rec.last_name;
        END IF;
        FETCH emp_cursor INTO v_emp_rec;
    END LOOP;
    CLOSE emp_cursor;
    DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
    DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_total_emp);
    DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TO_CHAR(v_total_salary, '999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' || TO_CHAR(ROUND(v_total_salary / v_total_emp, 2), '999,999.99'));
    DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high_earners);
    DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low_earners);
    DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_highest_paid || ' - RWF ' || TO_CHAR(v_max_salary, '999,999,999'));
END;
/

-- ===========================================
-- TASK E3: FOR Loop Academic Performance Table
-- Student: RWANGABWOBA IGIRANEZA Marie Paul | ID: 28210
-- ===========================================
-- I used a numeric FOR loop as requested. I wrapped the SELECT INTO in a nested
-- EXCEPTION block to skip student IDs that do not exist in my database.
DECLARE
    v_student students%ROWTYPE;
    v_enroll_count NUMBER;
    v_perf_label VARCHAR2(50);
    v_load_label VARCHAR2(50);
    v_total_students NUMBER := 0;
    v_scl_count NUMBER := 0;
    v_mcl_count NUMBER := 0;
    v_cl_count NUMBER := 0;
    v_sat_count NUMBER := 0;
    v_prob_count NUMBER := 0;
BEGIN
    FOR i IN 1001..1010 LOOP
        BEGIN
            SELECT * INTO v_student FROM students WHERE student_id = i;
            SELECT COUNT(*) INTO v_enroll_count FROM enrollments WHERE student_id = i;
            CASE 
                WHEN v_student.gpa >= 3.9 THEN v_perf_label := 'Summa Cum Laude';
                WHEN v_student.gpa >= 3.7 THEN v_perf_label := 'Magna Cum Laude';
                WHEN v_student.gpa >= 3.5 THEN v_perf_label := 'Cum Laude';
                WHEN v_student.gpa >= 3.0 THEN v_perf_label := 'Satisfactory';
                ELSE v_perf_label := 'Probation';
            END CASE;
            CASE 
                WHEN v_enroll_count BETWEEN 0 AND 1 THEN v_load_label := 'Under-enrolled';
                WHEN v_enroll_count BETWEEN 2 AND 3 THEN v_load_label := 'Normal Load';
                ELSE v_load_label := 'Full Load';
            END CASE;
            DBMS_OUTPUT.PUT_LINE('ID:' || v_student.student_id || ' | ' || v_student.first_name || ' ' || v_student.last_name || ' | GPA:' || v_student.gpa || ' | ' || v_perf_label || ' | ' || v_load_label);
            v_total_students := v_total_students + 1;
            IF v_perf_label = 'Summa Cum Laude' THEN v_scl_count := v_scl_count + 1; END IF;
            IF v_perf_label = 'Magna Cum Laude' THEN v_mcl_count := v_mcl_count + 1; END IF;
            IF v_perf_label = 'Cum Laude' THEN v_cl_count := v_cl_count + 1; END IF;
            IF v_perf_label = 'Satisfactory' THEN v_sat_count := v_sat_count + 1; END IF;
            IF v_perf_label = 'Probation' THEN v_prob_count := v_prob_count + 1; END IF;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                NULL; 
        END;
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('---');
    DBMS_OUTPUT.PUT_LINE('Total Students Printed: ' || v_total_students);
    DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_scl_count || ' | Magna Cum Laude: ' || v_mcl_count || ' | Cum Laude: ' || v_cl_count || ' | Satisfactory: ' || v_sat_count || ' | Probation: ' || v_prob_count);
END;
/

-- ===========================================
-- TASK F1: Combined Challenge - Employee Profile Report
-- Student: RWANGABWOBA IGIRANEZA Marie Paul | ID: 28210
-- ===========================================
-- This block combines variables, %ROWTYPE, CASE, IF, and a FOR loop to generate a report.

DECLARE
    v_emp employees%ROWTYPE;
    v_years NUMBER;
    v_service_status VARCHAR2(50);
    v_pay_grade NUMBER;
    v_raise_status VARCHAR2(50);
    v_proposed_salary NUMBER := 0;

    v_colleagues NUMBER := 0;
    v_dept_max NUMBER := 0;
    v_richer_colleagues NUMBER := 0;

BEGIN

    -- Step 1: Profile
    -- Fetch Tom Engineer using %ROWTYPE
    SELECT *
    INTO v_emp
    FROM employees
    WHERE employee_id = 5;

    -- Calculate years of service
    v_years := MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12;

    -- Classify service status
    IF v_years < 2 THEN
        v_service_status := 'Probationary';

    ELSIF v_years <= 5 THEN
        v_service_status := 'Confirmed';

    ELSE
        v_service_status := 'Senior Staff';
    END IF;


    -- Step 2: Salary Analysis
    -- Pay Grade:
    -- Grade 1: below 50,000
    -- Grade 2: 50,000 - 70,000
    -- Grade 3: 70,001 - 90,000
    -- Grade 4: 90,001 - 110,000
    -- Grade 5: above 110,000

    CASE
        WHEN v_emp.salary < 50000 THEN
            v_pay_grade := 1;

        WHEN v_emp.salary <= 70000 THEN
            v_pay_grade := 2;

        WHEN v_emp.salary <= 90000 THEN
            v_pay_grade := 3;

        WHEN v_emp.salary <= 110000 THEN
            v_pay_grade := 4;

        ELSE
            v_pay_grade := 5;
    END CASE;


    -- Check whether a raise is recommended
    IF v_years > 3 AND v_emp.salary < 85000 THEN

        v_raise_status := 'Raise recommended';
        v_proposed_salary := v_emp.salary * 1.10;

    ELSE

        v_raise_status := 'No raise due';
        v_proposed_salary := v_emp.salary;

    END IF;


    -- Step 3: Department Summary
    -- Process all employees in Tom's department
    FOR rec IN (
        SELECT employee_id, salary
        FROM employees
        WHERE department = v_emp.department
    )
    LOOP

        -- Exclude Tom when counting his colleagues
        IF rec.employee_id != v_emp.employee_id THEN

            v_colleagues := v_colleagues + 1;

            -- Count colleagues earning more than Tom
            IF rec.salary > v_emp.salary THEN
                v_richer_colleagues := v_richer_colleagues + 1;
            END IF;

        END IF;


        -- Find the highest salary in the whole department
        IF rec.salary > v_dept_max THEN
            v_dept_max := rec.salary;
        END IF;

    END LOOP;


    -- Step 4: Report
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('       EMPLOYEE PROFILE REPORT');
    DBMS_OUTPUT.PUT_LINE('       AUCA Staff Records System');
    DBMS_OUTPUT.PUT_LINE('========================================');

    DBMS_OUTPUT.PUT_LINE(
        'Employee: ' || v_emp.first_name || ' ' ||
        v_emp.last_name || ' (ID: ' || v_emp.employee_id || ')'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Department: ' || v_emp.department
    );

    DBMS_OUTPUT.PUT_LINE(
        'Job Title: ' || v_emp.job_title
    );

    DBMS_OUTPUT.PUT_LINE(
        'Hire Date: ' ||
        TO_CHAR(v_emp.hire_date, 'DD-MON-YY') ||
        ' | Years of Service: ' ||
        ROUND(v_years, 1)
    );

    DBMS_OUTPUT.PUT_LINE(
        'Service Status: ' || v_service_status
    );

    DBMS_OUTPUT.PUT_LINE('----------------------------------------');

    DBMS_OUTPUT.PUT_LINE(
        'Salary: RWF ' ||
        TO_CHAR(v_emp.salary, '999,999') ||
        ' | Pay Grade: ' ||
        v_pay_grade
    );

    DBMS_OUTPUT.PUT_LINE(
        'Raise Status: ' || v_raise_status
    );

    DBMS_OUTPUT.PUT_LINE(
        'Proposed Salary: RWF ' ||
        TO_CHAR(v_proposed_salary, '999,999')
    );

    DBMS_OUTPUT.PUT_LINE('----------------------------------------');

    DBMS_OUTPUT.PUT_LINE(
        'Dept. Colleagues: ' || v_colleagues
    );

    DBMS_OUTPUT.PUT_LINE(
        'Dept. Highest Salary: RWF ' ||
        TO_CHAR(v_dept_max, '999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Colleagues Earning More: ' ||
        v_richer_colleagues
    );

    DBMS_OUTPUT.PUT_LINE('========================================');

END;
/

-- ===========================================
-- TASK G1: SQL Query Matching E2 Report
-- Student: RWANGABWOBA IGIRANEZA Marie Paul | ID: 28210
-- ===========================================
-- I initially got an ORA-00937 error. I fixed it by adding GROUP BY department
-- so the aggregate functions and scalar subqueries work together.
SELECT COUNT(*) AS total_employees, 
       SUM(salary) AS total_salary_bill,
       ROUND(AVG(salary), 2) AS average_salary, 
       SUM(CASE WHEN salary > 75000 THEN 1 ELSE 0 END) AS high_earners, 
       SUM(CASE WHEN salary < 65000 THEN 1 ELSE 0 END) AS low_earners,
       (SELECT first_name || ' ' || last_name FROM employees WHERE department = 'Computer Science' AND salary = (SELECT MAX(salary) FROM employees WHERE department = 'Computer Science')) AS highest_paid_name,
       (SELECT MAX(salary) FROM employees WHERE department = 'Computer Science') AS highest_paid_salary
FROM employees
WHERE department = 'Computer Science'
GROUP BY department;