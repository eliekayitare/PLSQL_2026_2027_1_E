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

-- TASK C1: Employee Commission Checker
-- Student: Isano Manyovu Prince | ID: 29762
-- ===========================================
-- This block uses nested IF/ELSIF/ELSE statements to evaluate salary tiers and commission status 
-- for employee records and computes potential total earnings.
SET SERVEROUTPUT ON;
DECLARE
    v_emp_name      VARCHAR2(100);
    v_salary        employees.salary%TYPE;
    v_comm          employees.commission_pct%TYPE;
    v_total_earn    NUMBER;
    v_status_msg    VARCHAR2(200);
BEGIN
    SELECT first_name || ' ' || last_name, salary, NVL(commission_pct, NULL)
    INTO v_emp_name, v_salary, v_comm
    FROM employees
    WHERE employee_id = 1;
    IF v_comm IS NOT NULL AND v_salary > 80000 THEN
        v_status_msg := 'High-value manager with commission';
    ELSIF v_comm IS NOT NULL AND v_salary <= 80000 THEN
        v_status_msg := 'Manager with commission, standard tier';
    ELSIF v_comm IS NULL AND v_salary > 90000 THEN
        v_status_msg := 'Senior employee, consider adding a commission incentive';
    ELSE
        v_status_msg := 'Standard employee profile';
    END IF;
    v_total_earn := v_salary + (v_salary * NVL(v_comm, 0));
    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp_name);
    DBMS_OUTPUT.PUT_LINE('Status: ' || v_status_msg);
    DBMS_OUTPUT.PUT_LINE('Total Potential Earnings: RWF ' || TO_CHAR(v_total_earn, '999,999'));
END;

-- TASK C2: Course Availability Check
-- Student: Isano Manyovu Prince | ID: 29762
-- ===========================================
-- This block queries course capacity and current active enrollments, then applies 
-- conditional IF/ELSIF branches to classify the course availability status.
SET SERVEROUTPUT ON;

DECLARE
    v_course_name   courses.course_name%TYPE;
    v_max_seats     courses.max_students%TYPE;
    v_enrolled      NUMBER;
    v_status        VARCHAR2(100);
BEGIN
    SELECT course_name, max_students
    INTO v_course_name, v_max_seats
    FROM courses
    WHERE course_id = 103;
    SELECT COUNT(*)
    INTO v_enrolled
    FROM enrollments
    WHERE course_id = 103;
    IF v_enrolled < (v_max_seats * 0.5) THEN
        v_status := 'Open, plenty of seats available';
    ELSIF v_enrolled BETWEEN (v_max_seats * 0.5) AND (v_max_seats * 0.8) THEN
        v_status := 'Filling up, limited seats';
    ELSIF v_enrolled > (v_max_seats * 0.8) AND v_enrolled < v_max_seats THEN
        v_status := 'Almost full, enroll soon';
    ELSE
        v_status := 'FULL, enrollment closed';
    END IF;
    DBMS_OUTPUT.PUT_LINE('Course Name: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Maximum Capacity: ' || v_max_seats);
    DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);
    DBMS_OUTPUT.PUT_LINE('Availability Status: ' || v_status);
END;

-- TASK C3: Student Age Check
-- Student: Isano Manyovu Prince | ID: 29762
-- ===========================================
-- This block retrieves student personal details, calculates exact age, categorizes 
-- age brackets using conditional branches, and checks enrollment cohort years.--
SET SERVEROUTPUT ON;
DECLARE
    v_first_name      students.first_name%TYPE;
    v_last_name       students.last_name%TYPE;
    v_dob             students.date_of_birth%TYPE;
    v_enroll_date     students.enrollment_date%TYPE;
    v_age             NUMBER;
    v_age_category    VARCHAR2(100);
    v_cohort_msg      VARCHAR2(100);
    v_enroll_year     NUMBER(4);
BEGIN
    SELECT first_name, last_name, date_of_birth, enrollment_date
    INTO v_first_name, v_last_name, v_dob, v_enroll_date
    FROM students
    WHERE student_id = 1020;
    v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_dob) / 12);
    v_enroll_year := EXTRACT(YEAR FROM v_enroll_date);
    IF v_age < 18 THEN
        v_age_category := 'Minor student, parental consent required';
    ELSIF v_age BETWEEN 18 AND 25 THEN
        v_age_category := 'Traditional student age';
    ELSE
        v_age_category := 'Mature student, eligible for the evening program';
    END IF;
    IF v_enroll_year = 2023 THEN
        v_cohort_msg := 'First-year cohort (2023)';
    ELSE
        v_cohort_msg := 'Joined in ' || v_enroll_year;
    END IF;
    DBMS_OUTPUT.PUT_LINE('Student: ' || v_first_name || ' ' || v_last_name);
    DBMS_OUTPUT.PUT_LINE('Calculated Age: ' || v_age || ' years old');
    DBMS_OUTPUT.PUT_LINE('Age Classification: ' || v_age_category);
    DBMS_OUTPUT.PUT_LINE('Enrollment Cohort: ' || v_cohort_msg);
END;

-- TASK D1: Score to Grade Conversion
-- Student: Isano Manyovu Prince | ID: 29762
-- ===========================================
-- This block queries student score data and applies a searched CASE statement 
-- to compute letter grades, comparing the result against stored grades.
SET SERVEROUTPUT ON;

DECLARE
    v_score         enrollments.score%TYPE;
    v_stored_grade  enrollments.grade%TYPE;
    v_computed_grade VARCHAR2(20);
BEGIN
    -- Fetch score and grade for enrollment record 5
    SELECT score, grade
    INTO v_score, v_stored_grade
    FROM enrollments
    WHERE enrollment_id = 5;
    -- Convert numerical score to letter grade using a searched CASE statement
    v_computed_grade := CASE 
        WHEN v_score >= 90 THEN 'A'
        WHEN v_score >= 80 THEN 'B'
        WHEN v_score >= 70 THEN 'C'
        WHEN v_score >= 60 THEN 'D'
        WHEN v_score < 60 THEN 'F'
        ELSE 'Not yet graded'
    END;
    -- Print grade comparison analysis
    DBMS_OUTPUT.PUT_LINE('Enrollment ID: 5');
    DBMS_OUTPUT.PUT_LINE('Score: ' || v_score);
    DBMS_OUTPUT.PUT_LINE('Stored Grade: ' || NVL(v_stored_grade, 'NULL'));
    DBMS_OUTPUT.PUT_LINE('Computed Grade: ' || v_computed_grade);

    IF NVL(v_stored_grade, 'X') = NVL(v_computed_grade, 'Y') THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Grade match: NO');
    END IF;
END;

-- TASK D2: Department Building Codes
-- Student: Isano Manyovu Prince | ID: 29762
-- ===========================================
-- This block utilizes a departments%ROWTYPE record variable and CASE expressions 
-- to assign building codes and evaluate department budget funding tiers.
SET SERVEROUTPUT ON;
DECLARE
    v_dept      departments%ROWTYPE;
    v_bldg_code VARCHAR2(100);
    v_budget_status VARCHAR2(50);
BEGIN
    -- Fetch complete department record for Computer Science
    SELECT *
    INTO v_dept
    FROM departments
    WHERE department_name = 'Computer Science';
    -- Assign building code using a simple CASE expression on department name
    v_bldg_code := CASE v_dept.department_name
        WHEN 'Computer Science' THEN 'BLD-CS | ICT Wing'
        WHEN 'Mathematics' THEN 'BLD-MT | Science Wing'
        WHEN 'Business' THEN 'BLD-BS | Commerce Wing'
        WHEN 'Engineering' THEN 'BLD-EN | Technical Wing'
        ELSE 'BLD-GN | General Wing'
    END;
    -- Evaluate budget funding status using a searched CASE expression
    v_budget_status := CASE 
        WHEN v_dept.budget > 600000 THEN 'Well Funded'
        WHEN v_dept.budget BETWEEN 400000 AND 600000 THEN 'Adequately Funded'
        ELSE 'Underfunded'
    END;
    -- Output department facility report
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_dept.department_name);
    DBMS_OUTPUT.PUT_LINE('Location: ' || v_dept.location);
    DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_bldg_code);
    DBMS_OUTPUT.PUT_LINE('Budget: RWF ' || TO_CHAR(v_dept.budget, '999,999'));
    DBMS_OUTPUT.PUT_LINE('Budget Status: ' || v_budget_status);
END;

-- TASK D3: Job Title Rank
-- Student: Isano Manyovu Prince | ID: 29762
-- ===========================================
-- This block declares an employees%ROWTYPE variable, evaluates job title hierarchies 
-- using conditional logic to assign rank numbers, and checks promotion eligibility.
SET SERVEROUTPUT ON;
DECLARE
    v_emp       employees%ROWTYPE;
    v_rank_num  NUMBER(1);
    v_rank_title VARCHAR2(50);
    v_promo_status VARCHAR2(50);
BEGIN
    -- Fetch complete record for employee ID 14
    SELECT *
    INTO v_emp
    FROM employees
    WHERE employee_id = 14;
    -- Assign employee rank levels based on job title
    IF v_emp.job_title = 'Full Professor' THEN
        v_rank_num := 1; v_rank_title := 'Senior Academic';
    ELSIF v_emp.job_title = 'Associate Professor' THEN
        v_rank_num := 2; v_rank_title := 'Mid Academic';
    ELSIF v_emp.job_title = 'Assistant Professor' THEN
        v_rank_num := 3; v_rank_title := 'Junior Academic';
    ELSE
        v_rank_num := 6; v_rank_title := 'General Staff';
    END IF;
    -- Determine promotion eligibility based on rank and salary criteria
    IF v_rank_num <= 2 AND v_emp.salary < 100000 THEN
        v_promo_status := 'Promotion eligible';
    ELSE
        v_promo_status := 'Not eligible for promotion yet';
    END IF;
    -- Print employee professional ranking profile
    DBMS_OUTPUT.PUT_LINE('Employee Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
    DBMS_OUTPUT.PUT_LINE('Rank Number: ' || v_rank_num);
    DBMS_OUTPUT.PUT_LINE('Rank Title: ' || v_rank_title);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, '999,999'));
    DBMS_OUTPUT.PUT_LINE('Promotion Status: ' || v_promo_status);
END;

-- TASK E1: Basic Loop - First 10 Natural Numbers
-- Student: Isano Manyovu Prince | ID: 29762
-- ===========================================
-- This block uses an unconstrained basic loop with an EXIT condition to iterate 
-- from 1 to 10, computing square values and running cumulative totals.
SET SERVEROUTPUT ON;
DECLARE
    v_counter   NUMBER := 1;
    v_square    NUMBER;
    v_sum       NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('N | Square | Running Total');
    DBMS_OUTPUT.PUT_LINE('--+--------+--------------');
    LOOP
        v_square := v_counter * v_counter;
        v_sum := v_sum + v_counter;
        DBMS_OUTPUT.PUT_LINE(RPAD(v_counter, 2) || ' | ' || RPAD(v_square, 6) || ' | ' || v_sum);
        EXIT WHEN v_counter = 10;
        v_counter := v_counter + 1;
    END LOOP;
END;

-- TASK E2: WHILE Loop - Salary Increment Simulation
-- Student: Isano Manyovu Prince | ID: 29762
-- ===========================================
-- This block employs a WHILE loop structure to simulate progressive 5% annual salary increases 
-- for an employee until a target salary threshold is met.
SET SERVEROUTPUT ON;
DECLARE
    v_emp_id        employees.employee_id%TYPE := 5;
    v_first_name    employees.first_name%TYPE;
    v_last_name     employees.last_name%TYPE;
    v_current_sal   employees.salary%TYPE;
    v_target_sal    NUMBER := 120000;
    v_years         NUMBER := 0;
BEGIN
    SELECT first_name, last_name, salary
    INTO v_first_name, v_last_name, v_current_sal
    FROM employees
    WHERE employee_id = v_emp_id;
    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_first_name || ' ' || v_last_name);
    DBMS_OUTPUT.PUT_LINE('Starting Salary: RWF ' || TO_CHAR(v_current_sal, '999,999'));
    DBMS_OUTPUT.PUT_LINE('Target Salary: RWF ' || TO_CHAR(v_target_sal, '999,999'));
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    WHILE v_current_sal < v_target_sal LOOP
        v_current_sal := v_current_sal * 1.05;
        v_years := v_years + 1;
        DBMS_OUTPUT.PUT_LINE('Year ' || v_years || ' Projected Salary: RWF ' || TO_CHAR(ROUND(v_current_sal, 2), '999,999.99'));
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Target reached in ' || v_years || ' years.');
END;

-- TASK E3: FOR Loop - Department Statistics Report
-- Student: Isano Manyovu Prince | ID: 29762
-- ===========================================
-- This block uses a numeric FOR loop to iterate through department IDs 1 to 5, 
-- aggregating employee headcounts and total payroll expenses per department.
SET SERVEROUTPUT ON;
DECLARE
    v_dept_name     departments.department_name%TYPE;
    v_budget        departments.budget%TYPE;
    v_emp_count     NUMBER;
    v_total_sal     NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('ID | Department Name      | Employees | Total Salary Bill');
    DBMS_OUTPUT.PUT_LINE('---+--------------------+-----------+-------------------');
    FOR i IN 1..5 LOOP
        BEGIN
            SELECT department_name, budget
            INTO v_dept_name, v_budget
            FROM departments
            WHERE department_id = i;
            SELECT COUNT(*), NVL(SUM(salary), 0)
            INTO v_emp_count, v_total_sal
            FROM employees
            WHERE department = v_dept_name;
            DBMS_OUTPUT.PUT_LINE(RPAD(i, 2) || ' | ' || RPAD(v_dept_name, 18) || ' | ' || LPAD(v_emp_count, 9) || ' | RWF ' || TO_CHAR(v_total_sal, '999,999'));
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                NULL;
        END;
    END LOOP;
END;

-- TASK E4: Nested Loops - Course Enrollments per Student
-- Student: Isano Manyovu Prince | ID: 29762
-- ===========================================
-- This block implements nested cursor loops where an outer loop iterates over students 
-- and an inner loop retrieves all course enrollments for each individual student.
SET SERVEROUTPUT ON;
DECLARE
    CURSOR c_students IS 
        SELECT student_id, first_name, last_name 
        FROM students 
        WHERE student_id BETWEEN 1001 AND 1005;
        
    CURSOR c_courses(p_student_id NUMBER) IS 
        SELECT c.course_id, c.course_name, e.score, e.grade
        FROM enrollments e
        JOIN courses c ON e.course_id = c.course_id
        WHERE e.student_id = p_student_id;
        
    v_course_count NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('STUDENT COURSE ENROLLMENT REPORT');
    DBMS_OUTPUT.PUT_LINE('========================================');

    FOR s IN c_students LOOP
        DBMS_OUTPUT.PUT_LINE(CHR(10) || 'Student ID: ' || s.student_id || ' - ' || s.first_name || ' ' || s.last_name);
        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    
        v_course_count := 0;
    
        FOR crs IN c_courses(s.student_id) LOOP
            v_course_count := v_course_count + 1;
            DBMS_OUTPUT.PUT_LINE('  * [' || crs.course_id || '] ' || crs.course_name || 
                                 ' | Score: ' || NVL(TO_CHAR(crs.score), 'N/A') || 
                                 ' | Grade: ' || NVL(crs.grade, 'N/A'));
        END LOOP;

        IF v_course_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('  * No active course enrollments.');
        END IF;
    END LOOP;
END;

-- ===========================================
-- SECTION E1: Basic LOOP - Tuition Fee Calculator
-- Student: Isano Manyovu Prince | ID: 29762
-- ===========================================
SET SERVEROUTPUT ON;
DECLARE
    v_course_id     courses.course_id%TYPE := 101;
    v_course_name   courses.course_name%TYPE;
    v_credits       courses.credits%TYPE;
    v_total_credits NUMBER := 0;
    v_total_tuition NUMBER := 0;
    v_cost_per_cred NUMBER := 150000;
BEGIN
    LOOP
        BEGIN
            SELECT course_name, credits
            INTO v_course_name, v_credits
            FROM courses
            WHERE course_id = v_course_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                v_course_id := v_course_id + 1;
                IF v_course_id > 120 THEN
                    EXIT;
                END IF;
                CONTINUE;
        END;
        v_total_credits := v_total_credits + v_credits;
        v_total_tuition := v_total_credits * v_cost_per_cred;
        DBMS_OUTPUT.PUT_LINE('Added: ' || v_course_name || ' (' || v_credits || ') | Total: ' || v_total_credits || ' credits | RWF ' || TO_CHAR(v_total_tuition, '999,999'));
        EXIT WHEN v_total_credits >= 15;
        v_course_id := v_course_id + 1;
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Final Total Credits: ' || v_total_credits);
    DBMS_OUTPUT.PUT_LINE('Final Total Tuition: RWF ' || TO_CHAR(v_total_tuition, '999,999'));
    DBMS_OUTPUT.PUT_LINE('Average Cost Per Credit: RWF ' || TO_CHAR(v_cost_per_cred, '999,999'));
END;

-- ===========================================
-- SECTION E2: WHILE Loop - Department Salary Report
-- Student: Isano Manyovu Prince | ID: 29762
-- ===========================================
SET SERVEROUTPUT ON;
DECLARE
    CURSOR c_emp IS
        SELECT first_name || ' ' || last_name AS emp_name, salary
        FROM employees
        WHERE department = 'Computer Science';
    
    v_emp_name     VARCHAR2(100);
    v_salary       employees.salary%TYPE;
    v_count        NUMBER := 0;
    v_total_sal    NUMBER := 0;
    v_avg_sal      NUMBER := 0;
    v_high_count   NUMBER := 0;
    v_low_count    NUMBER := 0;
    v_max_sal      NUMBER := -1;
    v_highest_name VARCHAR2(100) := 'N/A';
BEGIN
    OPEN c_emp;
    LOOP
        FETCH c_emp INTO v_emp_name, v_salary;
        EXIT WHEN c_emp%NOTFOUND;
        
        v_count := v_count + 1;
        v_total_sal := v_total_sal + v_salary;
        
        IF v_salary > 75000 THEN
            v_high_count := v_high_count + 1;
        ELSIF v_salary < 65000 THEN
            v_low_count := v_low_count + 1;
        END IF;

        IF v_salary > v_max_sal THEN
            v_max_sal := v_salary;
            v_highest_name := v_emp_name;
        END IF;
    END LOOP;
    CLOSE c_emp;
    IF v_count > 0 THEN
        v_avg_sal := v_total_sal / v_count;
    END IF;
    DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
    DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_count);
    DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TO_CHAR(v_total_sal, '999,999'));
    DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' || TO_CHAR(v_avg_sal, '999,999'));
    DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high_count);
    DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low_count);
    DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_highest_name || ' - RWF ' || TO_CHAR(v_max_sal, '999,999'));
    DBMS_OUTPUT.PUT_LINE('==========================================');
END;

-- SECTION E3: FOR Loop - Academic Performance Table
-- Student: Isano Manyovu Prince | ID: 29762
-- ===========================================
SET SERVEROUTPUT ON;
DECLARE
    v_first_name      students.first_name%TYPE;
    v_last_name       students.last_name%TYPE;
    v_gpa             students.gpa%TYPE;
    v_enroll_count    NUMBER;
    v_perf_label      VARCHAR2(30);
    v_load_label      VARCHAR2(30);
    v_total_printed   NUMBER := 0;
    
    v_summa_count     NUMBER := 0;
    v_magna_count     NUMBER := 0;
    v_cum_count       NUMBER := 0;
    v_sat_count       NUMBER := 0;
    v_prob_count      NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('ID    | Student Name        | GPA  | Performance Label  | Course Load');
    DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------');

    FOR i IN 1001..1010 LOOP
        BEGIN
            SELECT first_name, last_name, NVL(gpa, 0.0)
            INTO v_first_name, v_last_name, v_gpa
            FROM students
            WHERE student_id = i;

            SELECT COUNT(*)
            INTO v_enroll_count
            FROM enrollments
            WHERE student_id = i;

            IF v_gpa >= 3.9 THEN
                v_perf_label := 'Summa Cum Laude'; v_summa_count := v_summa_count + 1;
            ELSIF v_gpa >= 3.7 THEN
                v_perf_label := 'Magna Cum Laude'; v_magna_count := v_magna_count + 1;
            ELSIF v_gpa >= 3.5 THEN
                v_perf_label := 'Cum Laude'; v_cum_count := v_cum_count + 1;
            ELSIF v_gpa >= 3.0 THEN
                v_perf_label := 'Satisfactory'; v_sat_count := v_sat_count + 1;
            ELSE
                v_perf_label := 'Probation'; v_prob_count := v_prob_count + 1;
            END IF;

            IF v_enroll_count <= 1 THEN
                v_load_label := 'Under-enrolled';
            ELSIF v_enroll_count <= 3 THEN
                v_load_label := 'Normal Load';
            ELSE
                v_load_label := 'Full Load';
            END IF;

            v_total_printed := v_total_printed + 1;
            DBMS_OUTPUT.PUT_LINE('ID:' || i || ' | ' || RPAD(v_first_name || ' ' || v_last_name, 17) || ' | GPA:' || TO_CHAR(v_gpa, '9.9') || ' | ' || RPAD(v_perf_label, 18) || ' | ' || v_load_label);
        EXCEPTION
            WHEN NO_DATA_FOUND THEN NULL;
        END;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Total Students Printed: ' || v_total_printed);
    DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa_count);
    DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_magna_count);
    DBMS_OUTPUT.PUT_LINE('Cum Laude: ' || v_cum_count);
    DBMS_OUTPUT.PUT_LINE('Satisfactory: ' || v_sat_count);
    DBMS_OUTPUT.PUT_LINE('Probation: ' || v_prob_count);
END;

-- ===========================================
-- SECTION F1: Combined Challenge - Employee Profile Report (Tom Engineer)
-- Student: Isano Manyovu Prince | ID: 29762
-- ===========================================
SET SERVEROUTPUT ON;
DECLARE
    v_emp            employees%ROWTYPE;
    v_years_service  NUMBER;
    v_service_status VARCHAR2(30);
    v_pay_grade      NUMBER;
    v_raise_status   VARCHAR2(50);
    v_prop_salary    NUMBER;
    v_colleagues     NUMBER := 0;
    v_dept_max_sal   NUMBER := 0;
    v_earn_more      NUMBER := 0;
BEGIN
    
    SELECT *
    INTO v_emp
    FROM employees
    WHERE employee_id = 5;

    v_years_service := ROUND(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12, 1);

    IF v_years_service < 2 THEN 
        v_service_status := 'Probationary';
    ELSIF v_years_service <= 5 THEN 
        v_service_status := 'Confirmed';
    ELSE 
        v_service_status := 'Senior Staff';
    END IF;

    v_pay_grade := CASE 
        WHEN v_emp.salary < 50000 THEN 1
        WHEN v_emp.salary BETWEEN 50000 AND 69999 THEN 2
        WHEN v_emp.salary BETWEEN 70000 AND 89999 THEN 3
        WHEN v_emp.salary BETWEEN 90000 AND 119999 THEN 4
        ELSE 5
    END;

    IF v_years_service > 3 AND v_emp.salary < 85000 THEN
        v_raise_status := 'Raise recommended';
        v_prop_salary := v_emp.salary * 1.10;
    ELSE
        v_raise_status := 'No raise due';
        v_prop_salary := v_emp.salary;
    END IF;
    
    FOR rec IN (SELECT employee_id, salary FROM employees WHERE department = v_emp.department) LOOP
        IF rec.employee_id != v_emp.employee_id THEN
            v_colleagues := v_colleagues + 1;
            IF rec.salary > v_emp.salary THEN 
                v_earn_more := v_earn_more + 1; 
            END IF;
        END IF;

        IF rec.salary > v_dept_max_sal THEN 
            v_dept_max_sal := rec.salary; 
        END IF;
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('EMPLOYEE PROFILE REPORT');
    DBMS_OUTPUT.PUT_LINE('AUCA Staff Records System');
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
    DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleagues);
    DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TO_CHAR(v_dept_max_sal, '999,999'));
    DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_earn_more);
    DBMS_OUTPUT.PUT_LINE('========================================');
END;

-- ===========================================
-- SECTION G1: Plain SQL Query (E2 Equivalence)
-- Student: Isano Manyovu Prince | ID: 29762
-- ===========================================
SELECT 
    COUNT(*) AS total_employees,
    SUM(salary) AS total_salary_bill,
    ROUND(AVG(salary), 2) AS average_salary,
    SUM(CASE WHEN salary > 75000 THEN 1 ELSE 0 END) AS high_earners,
    SUM(CASE WHEN salary < 65000 THEN 1 ELSE 0 END) AS low_earners,
    MAX(salary) AS highest_paid_salary
FROM employees
WHERE department = 'Computer Science';