SET SERVEROUTPUT ON SIZE UNLIMITED;
SET LINESIZE 200;
SET PAGESIZE 100;

-- ============================================================================
-- Course Code and Name: INSY 8311 – Database Development with PL/SQL
-- Assignment 2: PL/SQL Fundamentals (Variables, Conditions and Loops)
-- Student Name: Ineza Daniella
-- Student ID: 26897
-- File Name: 26897_Ineza_Daniella_assignment2.sql
-- ============================================================================


-- ============================================================================
-- SECTION A: SQL RECAP (10 pts)
-- ============================================================================

-- ===========================================
-- TASK A1(a): Department Summary Query
-- Student: Ineza Daniella | ID: 26897
-- ===========================================
SELECT 
    d.department_name,
    d.location,
    COUNT(e.employee_id) AS employee_count,
    NVL(SUM(e.salary), 0) AS total_salary_bill,
    NVL(ROUND(AVG(e.salary), 2), 0) AS average_salary,
    (SELECT COUNT(*) FROM courses c WHERE c.department = d.department_name) AS course_count
FROM departments d
LEFT JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name, d.location
ORDER BY total_salary_bill DESC;

-- ===========================================
-- TASK A1(b): Over-Budget Departments Query
-- Student: Ineza Daniella | ID: 26897
-- ===========================================
SELECT 
    d.department_name,
    d.budget,
    SUM(e.salary) AS total_salary_bill,
    (SUM(e.salary) - d.budget) AS amount_over_budget
FROM departments d
JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget;


-- ============================================================================
-- SECTION B: VARIABLES, %TYPE, %ROWTYPE AND DBMS_OUTPUT (15 pts)
-- ============================================================================

-- ===========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: Ineza Daniella | ID: 26897
-- ===========================================
DECLARE
    v_course_name VARCHAR2(100) := 'Database Management Systems';
    v_credits NUMBER(1) := 4;
    v_start_date DATE := DATE '2024-09-01';
    v_is_heavy BOOLEAN := (4 >= 3);
BEGIN
    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_start_date, 'DD-MON-YY'));
    DBMS_OUTPUT.PUT_LINE('Heavy Course: ' || CASE WHEN v_is_heavy THEN 'TRUE' ELSE 'FALSE' END);
END;
/

-- ===========================================
-- TASK B2: SELECT INTO with %TYPE
-- Student: Ineza Daniella | ID: 26897
-- ===========================================
DECLARE
    v_course_name courses.course_name%TYPE;
    v_instructor courses.instructor%TYPE;
    v_credits courses.credits%TYPE;
    v_max_students courses.max_students%TYPE;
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
/

-- ===========================================
-- TASK B3: Using %ROWTYPE
-- Student: Ineza Daniella | ID: 26897
-- ===========================================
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
    DBMS_OUTPUT.PUT_LINE('Salary: ' || v_emp.salary);
    DBMS_OUTPUT.PUT_LINE('Hire Year: ' || v_hire_year);
    DBMS_OUTPUT.PUT_LINE('Complete Years Worked: ' || v_years_worked);
END;
/


-- ============================================================================
-- SECTION C: IF / ELSIF / ELSE CONDITIONS (15 pts)
-- ============================================================================

-- ===========================================
-- TASK C1: Employee Commission Checker
-- Student: Ineza Daniella | ID: 26897
-- ===========================================
DECLARE
    v_emp employees%ROWTYPE;
    v_potential_earnings NUMBER;
BEGIN
    SELECT * INTO v_emp
    FROM employees
    WHERE employee_id = 1;

    v_potential_earnings := v_emp.salary + (v_emp.salary * NVL(v_emp.commission_pct, 0));

    IF v_emp.commission_pct IS NOT NULL AND v_emp.salary > 80000 THEN
        DBMS_OUTPUT.PUT_LINE('High-value manager with commission');
    ELSIF v_emp.commission_pct IS NOT NULL AND v_emp.salary <= 80000 THEN
        DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');
    ELSIF v_emp.commission_pct IS NULL AND v_emp.salary > 90000 THEN
        DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Standard employee profile');
    END IF;

    DBMS_OUTPUT.PUT_LINE('Total Potential Earnings: RWF ' || TRIM(TO_CHAR(v_potential_earnings, '999,999.00')));
END;
/

-- ===========================================
-- TASK C2: Course Availability Check
-- Student: Ineza Daniella | ID: 26897
-- ===========================================
DECLARE
    v_course_name courses.course_name%TYPE;
    v_max_students courses.max_students%TYPE;
    v_enrolled NUMBER;
    v_status VARCHAR2(100);
BEGIN
    SELECT course_name, max_students INTO v_course_name, v_max_students
    FROM courses WHERE course_id = 103;

    SELECT COUNT(*) INTO v_enrolled
    FROM enrollments WHERE course_id = 103;

    IF v_enrolled < v_max_students * 0.5 THEN
        v_status := 'Open, plenty of seats available';
    ELSIF v_enrolled >= v_max_students * 0.5 AND v_enrolled <= v_max_students * 0.8 THEN
        v_status := 'Filling up, limited seats';
    ELSIF v_enrolled > v_max_students * 0.8 AND v_enrolled < v_max_students THEN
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

-- ===========================================
-- TASK C3: Student Age Check
-- Student: Ineza Daniella | ID: 26897
-- ===========================================
DECLARE
    v_student students%ROWTYPE;
    v_age NUMBER;
    v_enroll_year NUMBER;
BEGIN
    SELECT * INTO v_student
    FROM students WHERE student_id = 1020;

    v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_student.date_of_birth) / 12);
    v_enroll_year := EXTRACT(YEAR FROM v_student.enrollment_date);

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
-- SECTION D: CASE STATEMENTS AND EXPRESSIONS (15 pts)
-- ============================================================================

-- ===========================================
-- TASK D1: Score to Grade Conversion
-- Student: Ineza Daniella | ID: 26897
-- ===========================================
DECLARE
    v_score enrollments.score%TYPE;
    v_stored_grade enrollments.grade%TYPE;
    v_computed_grade VARCHAR2(15);
BEGIN
    SELECT score, grade INTO v_score, v_stored_grade
    FROM enrollments WHERE enrollment_id = 5;

    CASE 
        WHEN v_score >= 90 THEN v_computed_grade := 'A';
        WHEN v_score >= 80 THEN v_computed_grade := 'B';
        WHEN v_score >= 70 THEN v_computed_grade := 'C';
        WHEN v_score >= 60 THEN v_computed_grade := 'D';
        WHEN v_score < 60 THEN v_computed_grade := 'F';
        WHEN v_score IS NULL THEN v_computed_grade := 'Not yet graded';
    END CASE;

    IF v_computed_grade = v_stored_grade THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || NVL(v_stored_grade, 'NULL') || ', computed ' || v_computed_grade || ')');
    END IF;
END;
/

-- ===========================================
-- TASK D2: Department Building Codes
-- Student: Ineza Daniella | ID: 26897
-- ===========================================
DECLARE
    v_dept departments%ROWTYPE;
    v_bld_code VARCHAR2(50);
    v_budget_status VARCHAR2(50);
BEGIN
    SELECT * INTO v_dept
    FROM departments WHERE department_name = 'Computer Science';

    CASE v_dept.department_name
        WHEN 'Computer Science' THEN v_bld_code := 'BLD-CS | ICT Wing';
        WHEN 'Mathematics' THEN v_bld_code := 'BLD-MT | Science Wing';
        WHEN 'Business' THEN v_bld_code := 'BLD-BS | Commerce Wing';
        WHEN 'Engineering' THEN v_bld_code := 'BLD-EN | Technical Wing';
        WHEN 'Psychology' THEN v_bld_code := 'BLD-PS | Humanities Wing';
        ELSE v_bld_code := 'BLD-GN | General Wing';
    END CASE;

    v_budget_status := CASE 
        WHEN v_dept.budget > 600000 THEN 'Well Funded'
        WHEN v_dept.budget BETWEEN 400000 AND 600000 THEN 'Adequately Funded'
        ELSE 'Underfunded'
    END;

    DBMS_OUTPUT.PUT_LINE('Department: ' || v_dept.department_name);
    DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_bld_code);
    DBMS_OUTPUT.PUT_LINE('Budget Status: ' || v_budget_status);
END;
/

-- ===========================================
-- TASK D3: Job Title Rank
-- Student: Ineza Daniella | ID: 26897
-- ===========================================
DECLARE
    v_emp employees%ROWTYPE;
    v_rank NUMBER;
    v_rank_title VARCHAR2(50);
BEGIN
    SELECT * INTO v_emp
    FROM employees WHERE employee_id = 14;

    CASE 
        WHEN v_emp.job_title = 'Full Professor' THEN 
            v_rank := 1; v_rank_title := 'Senior Academic';
        WHEN v_emp.job_title = 'Associate Professor' THEN 
            v_rank := 2; v_rank_title := 'Mid Academic';
        WHEN v_emp.job_title = 'Assistant Professor' THEN 
            v_rank := 3; v_rank_title := 'Junior Academic';
        WHEN v_emp.job_title LIKE '%Developer%' OR v_emp.job_title LIKE '%Engineer%' THEN 
            v_rank := 4; v_rank_title := 'Technical Staff';
        WHEN v_emp.job_title LIKE '%Admin%' OR v_emp.job_title LIKE '%Coordinator%' THEN 
            v_rank := 5; v_rank_title := 'Administrative Staff';
        ELSE 
            v_rank := 6; v_rank_title := 'General Staff';
    END CASE;

    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
    DBMS_OUTPUT.PUT_LINE('Rank Number: ' || v_rank);
    DBMS_OUTPUT.PUT_LINE('Rank Title: ' || v_rank_title);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TRIM(TO_CHAR(v_emp.salary, '999,999')));

    IF v_rank <= 2 AND v_emp.salary < 100000 THEN
        DBMS_OUTPUT.PUT_LINE('Promotion status: Promotion eligible');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Promotion status: Not eligible for promotion yet');
    END IF;
END;
/


-- ============================================================================
-- SECTION E: LOOPS (25 pts)
-- ============================================================================

-- ===========================================
-- TASK E1: Basic LOOP: Tuition Fee Calculator
-- Student: Ineza Daniella | ID: 26897
-- ===========================================
DECLARE
    v_course_id NUMBER := 101;
    v_course_name courses.course_name%TYPE;
    v_credits NUMBER;
    v_total_credits NUMBER := 0;
    v_total_tuition NUMBER := 0;
    v_cost_per_credit CONSTANT NUMBER := 150000;
    v_course_cost NUMBER;
BEGIN
    LOOP
        SELECT course_name, credits INTO v_course_name, v_credits
        FROM courses WHERE course_id = v_course_id;

        v_total_credits := v_total_credits + v_credits;
        v_course_cost := v_credits * v_cost_per_credit;
        v_total_tuition := v_total_tuition + v_course_cost;

        DBMS_OUTPUT.PUT_LINE('Added: ' || v_course_name || ' (' || v_credits || ') | Total: ' || v_total_credits || ' credits | RWF ' || TRIM(TO_CHAR(v_total_tuition, '999,999,999')));

        EXIT WHEN v_total_credits >= 15;
        v_course_id := v_course_id + 1;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('----------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Final Total Credits: ' || v_total_credits);
    DBMS_OUTPUT.PUT_LINE('Final Total Tuition: RWF ' || TRIM(TO_CHAR(v_total_tuition, '999,999,999')));
    DBMS_OUTPUT.PUT_LINE('Average Cost per Credit: RWF ' || TRIM(TO_CHAR(v_total_tuition / v_total_credits, '999,999.00')));
END;
/

-- ===========================================
-- TASK E2: WHILE Loop: Department Salary Report
-- Student: Ineza Daniella | ID: 26897
-- ===========================================
DECLARE
    CURSOR c_cs_emp IS 
        SELECT first_name, last_name, salary 
        FROM employees 
        WHERE department = 'Computer Science';
    
    v_rec c_cs_emp%ROWTYPE;
    v_total_employees NUMBER := 0;
    v_total_salary NUMBER := 0;
    v_avg_salary NUMBER := 0;
    v_high_earners NUMBER := 0;
    v_low_earners NUMBER := 0;
    v_highest_name VARCHAR2(100) := '';
    v_highest_salary NUMBER := 0;
BEGIN
    OPEN c_cs_emp;
    FETCH c_cs_emp INTO v_rec;
    WHILE c_cs_emp%FOUND LOOP
        v_total_employees := v_total_employees + 1;
        v_total_salary := v_total_salary + v_rec.salary;

        IF v_rec.salary > 75000 THEN
            v_high_earners := v_high_earners + 1;
        END IF;

        IF v_rec.salary < 65000 THEN
            v_low_earners := v_low_earners + 1;
        END IF;

        IF v_rec.salary > v_highest_salary THEN
            v_highest_salary := v_rec.salary;
            v_highest_name := v_rec.first_name || ' ' || v_rec.last_name;
        END IF;

        FETCH c_cs_emp INTO v_rec;
    END LOOP;
    CLOSE c_cs_emp;

    IF v_total_employees > 0 THEN
        v_avg_salary := v_total_salary / v_total_employees;
    END IF;

    DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
    DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_total_employees);
    DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TRIM(TO_CHAR(v_total_salary, '999,999,999')));
    DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' || TRIM(TO_CHAR(v_avg_salary, '999,999.00')));
    DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high_earners);
    DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low_earners);
    DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_highest_name || ' - RWF ' || TRIM(TO_CHAR(v_highest_salary, '999,999')));
    DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/

-- ===========================================
-- TASK E3: FOR Loop: Academic Performance Table
-- Student: Ineza Daniella | ID: 26897
-- ===========================================
DECLARE
    v_name VARCHAR2(100);
    v_gpa NUMBER;
    v_enrollments NUMBER;
    v_perf_label VARCHAR2(30);
    v_load_label VARCHAR2(30);

    v_summa_cnt NUMBER := 0;
    v_magna_cnt NUMBER := 0;
    v_cum_cnt NUMBER := 0;
    v_satis_cnt NUMBER := 0;
    v_prob_cnt NUMBER := 0;
BEGIN
    FOR sid IN 1001..1010 LOOP
        SELECT first_name || ' ' || last_name, gpa
        INTO v_name, v_gpa
        FROM students WHERE student_id = sid;

        SELECT COUNT(*) INTO v_enrollments
        FROM enrollments WHERE student_id = sid;

        CASE 
            WHEN v_gpa >= 3.9 THEN 
                v_perf_label := 'Summa Cum Laude'; v_summa_cnt := v_summa_cnt + 1;
            WHEN v_gpa BETWEEN 3.7 AND 3.89 THEN 
                v_perf_label := 'Magna Cum Laude'; v_magna_cnt := v_magna_cnt + 1;
            WHEN v_gpa BETWEEN 3.5 AND 3.69 THEN 
                v_perf_label := 'Cum Laude'; v_cum_cnt := v_cum_cnt + 1;
            WHEN v_gpa BETWEEN 3.0 AND 3.49 THEN 
                v_perf_label := 'Satisfactory'; v_satis_cnt := v_satis_cnt + 1;
            ELSE 
                v_perf_label := 'Probation'; v_prob_cnt := v_prob_cnt + 1;
        END CASE;

        CASE 
            WHEN v_enrollments BETWEEN 0 AND 1 THEN v_load_label := 'Under-enrolled';
            WHEN v_enrollments BETWEEN 2 AND 3 THEN v_load_label := 'Normal Load';
            ELSE v_load_label := 'Full Load';
        END CASE;

        DBMS_OUTPUT.PUT_LINE('ID:' || sid || ' | ' || RPAD(v_name, 15) || ' | GPA:' || v_gpa || ' | ' || RPAD(v_perf_label, 18) || ' | ' || v_load_label);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('----------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Summary counts by performance:');
    DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa_cnt || ', Magna Cum Laude: ' || v_magna_cnt || 
                         ', Cum Laude: ' || v_cum_cnt || ', Satisfactory: ' || v_satis_cnt || 
                         ', Probation: ' || v_prob_cnt);
END;
/


-- ============================================================================
-- SECTION F: COMBINED CHALLENGE (20 pts)
-- ============================================================================

-- ===========================================
-- TASK F1: Employee Profile Report (Tom Engineer)
-- Student: Ineza Daniella | ID: 26897
-- ===========================================
DECLARE
    v_tom employees%ROWTYPE;
    v_service_years NUMBER(4,1);
    v_service_status VARCHAR2(30);
    v_pay_grade NUMBER;
    v_raise_status VARCHAR2(50);
    v_proposed_salary NUMBER;
    
    v_dept_colleagues NUMBER := 0;
    v_dept_max_salary NUMBER := 0;
    v_colleagues_earn_more NUMBER := 0;

    -- Explicit cursor matching teacher's Case 2 style (parameterized cursor)
    CURSOR dept_emp_cursor(p_dept VARCHAR2) IS
        SELECT employee_id, salary 
        FROM employees 
        WHERE department = p_dept;
BEGIN
    -- Step 1: Profile & Service Status
    SELECT * INTO v_tom FROM employees WHERE employee_id = 5;
    v_service_years := ROUND(MONTHS_BETWEEN(SYSDATE, v_tom.hire_date) / 12, 1);

    IF v_service_years < 2 THEN
        v_service_status := 'Probationary';
    ELSIF v_service_years BETWEEN 2 AND 5 THEN
        v_service_status := 'Confirmed';
    ELSE
        v_service_status := 'Senior Staff';
    END IF;

    -- Step 2: Salary Analysis (Pay Grades: Grade 1 <50k, Grade 2 50k-65k, Grade 3 65k-80k, Grade 4 80k-95k, Grade 5 >95k)
    CASE 
        WHEN v_tom.salary < 50000 THEN v_pay_grade := 1;
        WHEN v_tom.salary BETWEEN 50000 AND 64999 THEN v_pay_grade := 2;
        WHEN v_tom.salary BETWEEN 65000 AND 79999 THEN v_pay_grade := 3;
        WHEN v_tom.salary BETWEEN 80000 AND 94999 THEN v_pay_grade := 4;
        ELSE v_pay_grade := 5;
    END CASE;

    IF v_service_years > 3 AND v_tom.salary < 85000 THEN
        v_raise_status := 'Raise recommended';
        v_proposed_salary := v_tom.salary * 1.10;
    ELSE
        v_raise_status := 'No raise due';
        v_proposed_salary := v_tom.salary;
    END IF;

    -- Step 3: Department Summary via Cursor FOR Loop (Teacher Style Case 2)
    FOR emp IN dept_emp_cursor(v_tom.department) LOOP
        IF emp.salary > v_dept_max_salary THEN
            v_dept_max_salary := emp.salary;
        END IF;

        IF emp.employee_id <> v_tom.employee_id THEN
            v_dept_colleagues := v_dept_colleagues + 1;
            IF emp.salary > v_tom.salary THEN
                v_colleagues_earn_more := v_colleagues_earn_more + 1;
            END IF;
        END IF;
    END LOOP;

    -- Step 4: Printed Report
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE(' EMPLOYEE PROFILE REPORT');
    DBMS_OUTPUT.PUT_LINE(' AUCA Staff Records System');
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_tom.first_name || ' ' || v_tom.last_name || ' (ID: ' || v_tom.employee_id || ')');
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_tom.department);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_tom.job_title);
    DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(v_tom.hire_date, 'DD-MON-YY') || ' | Years of Service: ' || v_service_years);
    DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_service_status);
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TRIM(TO_CHAR(v_tom.salary, '999,999')) || ' | Pay Grade: ' || v_pay_grade);
    DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_status);
    DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || TRIM(TO_CHAR(v_proposed_salary, '999,999')));
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_dept_colleagues);
    DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TRIM(TO_CHAR(v_dept_max_salary, '999,999')));
    DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_colleagues_earn_more);
    DBMS_OUTPUT.PUT_LINE('========================================');
END;
/


-- ============================================================================
-- SECTION G: SQL (5 pts)
-- ============================================================================

-- ===========================================
-- TASK G1: Plain SQL Equivalent of E2 Report
-- Student: Ineza Daniella | ID: 26897
-- ===========================================
SELECT 
    COUNT(*) AS total_employees,
    SUM(salary) AS total_salary_bill,
    ROUND(AVG(salary), 2) AS average_salary,
    COUNT(CASE WHEN salary > 75000 THEN 1 END) AS high_earners,
    COUNT(CASE WHEN salary < 65000 THEN 1 END) AS low_earners,
    MAX(first_name || ' ' || last_name) KEEP (DENSE_RANK LAST ORDER BY salary) AS highest_paid_name,
    MAX(salary) AS highest_paid_salary
FROM employees
WHERE department = 'Computer Science';
