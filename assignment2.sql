--Names:CYOMORO Bruce ID:29843
--SECTION 1:TASK A1:The Task Show Department Summary with Aggregates.

--This query retrieves summary information for every department.
--It uses a LEFT JOIN with EMPLOYEES to ensure departments without employees are included.
--A correlated subquery is used to calculate course counts independently to avoid cartesian product inflation.
SELECT d.department_name, d.location, COUNT(e.employee_id) AS number_of_employees, NVL(SUM(e.salary), 0) AS total_salary_bill, NVL(ROUND(AVG(e.salary), 2), 0) AS average_salary, (SELECT COUNT(*) FROM COURSES c WHERE c.department = d.department_name) AS number_of_courses FROM DEPARTMENTS d LEFT JOIN EMPLOYEES e ON d.department_name = e.department GROUP BY d.department_name, d.location ORDER BY total_salary_bill DESC;
--TASK A2:Departments Over Budget
--This query filters departments where the combined salary of all employees exceeds the department budget.
--It joins DEPARTMENTS and EMPLOYEES, aggregates salary per department, and applies the HAVING clause.
SELECT d.department_name, d.budget, SUM(e.salary) AS total_salary_bill, (SUM(e.salary) - d.budget) AS amount_over_budget FROM DEPARTMENTS d JOIN EMPLOYEES e ON d.department_name = e.department GROUP BY d.department_name, d.budget HAVING SUM(e.salary) > d.budget;


--TASK B1: Variables and DBMS_OUTPUT
-- Student: [CYOMORO Bruce] | ID: [Reg :29843]
--what query will do:Demonstrates scalar PL/SQL variable declarations (VARCHAR2, 
--NUMBER, DATE, BOOLEAN), explicit conversion of BOOLEAN 
--for DBMS_OUTPUT, and formatted output printing.
SET SERVEROUTPUT ON;

DECLARE
    v_course_name VARCHAR2(100) := 'Database Management Systems';
    v_credits     NUMBER(1)     := 4;
    v_start_date  DATE          := DATE '2024-09-01';
    v_is_heavy    BOOLEAN       := (v_credits >= 3);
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

-- TASK B2: %TYPE and SELECT INTO
-- Student: [CYOMORO Bruce] | ID: [Reg :29843]
-- whatquery will do: Fetches course details for course_id 110 using %TYPE variable 
-- declarations and conditional logic (IF statement) based on seat count.
DECLARE
    v_course_name  COURSES.course_name%TYPE;
    v_instructor   COURSES.instructor%TYPE;
    v_credits      COURSES.credits%TYPE;
    v_max_students COURSES.max_students%TYPE;
BEGIN
    SELECT course_name, instructor, credits, max_students
    INTO v_course_name, v_instructor, v_credits, v_max_students
    FROM COURSES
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

-- TASK B3: %ROWTYPE and Date Manipulation
-- Student: [CYOMORO Bruce] | ID: [Reg :29843]
-- what query will do date manipulation: Demonstrates %ROWTYPE to store a full row record for employee 22, 
-- uses EXTRACT to retrieve hire year, and calculates completed tenure.
DECLARE
    v_emp EMPLOYEES%ROWTYPE;
    v_hire_year NUMBER;
    v_years_worked NUMBER;
BEGIN
    SELECT *
    INTO v_emp
    FROM EMPLOYEES
    WHERE employee_id = 22;

    v_hire_year := EXTRACT(YEAR FROM v_emp.hire_date);
    v_years_worked := FLOOR(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12);

    DBMS_OUTPUT.PUT_LINE('Full Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
    DBMS_OUTPUT.PUT_LINE('Salary: $' || v_emp.salary);
    DBMS_OUTPUT.PUT_LINE('Hire Year: ' || v_hire_year);
    DBMS_OUTPUT.PUT_LINE('Complete Years Worked: ' || v_years_worked);
END;
/

-- TASK C1: Employee Commission Checker
-- Student: [CYOMORO Bruce] | ID: [Reg :29843]
-- Evaluates salary and commission for employee 1 using 
-- IF/ELSIF/ELSE and calculates total potential earnings.
SET SERVEROUTPUT ON;

DECLARE
    v_emp               EMPLOYEES%ROWTYPE;
    v_total_earnings    NUMBER;
BEGIN
    SELECT * INTO v_emp FROM EMPLOYEES WHERE employee_id = 1;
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
    DBMS_OUTPUT.PUT_LINE('Total Potential Earnings: $' || TO_CHAR(v_total_earnings, '999,999.00'));
END;
/

-- TASK C2: Course Availability Check
-- Student: [CYOMORO Bruce] | ID: [Reg :29843]
-- Counts enrollments for course_id 103 and evaluates course 
-- capacity status using IF/ELSIF threshold logic.
DECLARE
    v_course_name   COURSES.course_name%TYPE;
    v_max_students  COURSES.max_students%TYPE;
    v_enrolled      NUMBER := 0;
    v_status        VARCHAR2(100);
BEGIN
    SELECT course_name, max_students INTO v_course_name, v_max_students
    FROM COURSES WHERE course_id = 103;
    SELECT COUNT(*) INTO v_enrolled
    FROM ENROLLMENTS WHERE course_id = 103;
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
    DBMS_OUTPUT.PUT_LINE('Status: ' || v_status);
END;
/

-- TASK C3: Student Age and Cohort Check
-- Student: [CYOMORO Bruce] | ID: [Reg :29843]
-- Calculates age for student 1020, categorizes age group via 
-- IF/ELSIF, and evaluates enrollment cohort in a separate IF.
DECLARE
    v_student         STUDENTS%ROWTYPE;
    v_age             NUMBER;
    v_enroll_year     NUMBER;
BEGIN
    SELECT * INTO v_student FROM STUDENTS WHERE student_id = 1020;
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
-- TASK D1: Score to Grade Conversion
-- Student: [CYOMORO Bruce] | ID: [Reg :29843]
--This block fetches the numeric score and existing stored grade for enrollment_id 5.
--It uses a searched CASE statement (checking conditions sequentially) to calculate
--the computed grade based on score thresholds.
SET SERVEROUTPUT ON;
DECLARE
    v_score        lecturer.enrollments.score%TYPE;
    v_stored_grade lecturer.enrollments.grade%TYPE;
    v_computed_grade VARCHAR2(10);
BEGIN
    SELECT score, grade
    INTO v_score, v_stored_grade
    FROM lecturer.enrollments
    WHERE enrollment_id = 5;
    CASE
        WHEN v_score IS NULL THEN
            v_computed_grade := 'Not yet graded';
        WHEN v_score >= 90 THEN
            v_computed_grade := 'A';
        WHEN v_score >= 80 AND v_score < 90 THEN
            v_computed_grade := 'B';
        WHEN v_score >= 70 AND v_score < 80 THEN
            v_computed_grade := 'C';
        WHEN v_score >= 60 AND v_score < 70 THEN
            v_computed_grade := 'D';
        ELSE
            v_computed_grade := 'F';
    END CASE;
    IF v_stored_grade IS NOT NULL AND v_stored_grade = v_computed_grade THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || NVL(v_stored_grade, 'NULL') || 
                             ', computed ' || v_computed_grade || ')');
    END IF;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Error: Enrollment ID 5 was not found.');
END;
/
SET SERVEROUTPUT ON;
-- TASK D2: Department Building Codes
-- Student: [CYOMORO Bruce] | ID: [Reg :29843]
--This block fetches the complete department row for 'Computer Science' using %ROWTYPE.
--It applies a simple CASE statement on department_name to assign a specific building code.

DECLARE
    r_dept         departments%ROWTYPE;
    v_bld_code     VARCHAR2(50);
BEGIN
    SELECT *
    INTO r_dept
    FROM departments
    WHERE department_name = 'Computer Science';
    CASE r_dept.department_name
        WHEN 'Computer Science' THEN
            v_bld_code := 'BLD-CS | ICT Wing';
        WHEN 'Mathematics' THEN
            v_bld_code := 'BLD-MT | Science Wing';
        WHEN 'Business' THEN
            v_bld_code := 'BLD-BS | Commerce Wing';
        WHEN 'Engineering' THEN
            v_bld_code := 'BLD-EN | Technical Wing';
        WHEN 'Psychology' THEN
            v_bld_code := 'BLD-PS | Humanities Wing';
        ELSE
            v_bld_code := 'BLD-GN | General Wing';
    END CASE;
    DBMS_OUTPUT.PUT_LINE('Department: ' || r_dept.department_name);
    DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_bld_code);
    DBMS_OUTPUT.PUT_LINE('Budget Status: ' || 
        CASE 
            WHEN r_dept.budget > 600000 THEN 'Well Funded'
            WHEN r_dept.budget BETWEEN 400000 AND 600000 THEN 'Adequately Funded'
            ELSE 'Underfunded'
        END
    );

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Error: Department Computer Science not found.');
END;
/

SET SERVEROUTPUT ON;
-- TASK D3: Job Title Rank
-- Student: [CYOMORO Bruce] | ID: [Reg :29843]
--This block fetches employee details for ID 14 using %ROWTYPE. It evaluates job_title
---with pattern-matching conditions inside a searched CASE statement to assign a rank number and title.
DECLARE
    r_emp   employees%ROWTYPE;
    v_rank_num   NUMBER;
    v_rank_title VARCHAR2(50);
BEGIN
    SELECT *
    INTO r_emp
    FROM employees
    WHERE employee_id = 14;
    CASE
        WHEN r_emp.job_title = 'Full Professor' THEN
            v_rank_num   := 1;
            v_rank_title := 'Senior Academic';
        WHEN r_emp.job_title = 'Associate Professor' THEN
            v_rank_num   := 2;
            v_rank_title := 'Mid Academic';
        WHEN r_emp.job_title = 'Assistant Professor' THEN
            v_rank_num   := 3;
            v_rank_title := 'Junior Academic';
        WHEN r_emp.job_title LIKE '%Developer%' OR r_emp.job_title LIKE '%Engineer%' THEN
            v_rank_num   := 4;
            v_rank_title := 'Technical Staff';
        WHEN r_emp.job_title LIKE '%Admin%' OR r_emp.job_title LIKE '%Coordinator%' THEN
            v_rank_num   := 5;
            v_rank_title := 'Administrative Staff';
        ELSE
            v_rank_num   := 6;
            v_rank_title := 'General Staff';
    END CASE;
    DBMS_OUTPUT.PUT_LINE('Employee Name: ' || r_emp.first_name || ' ' || r_emp.last_name);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || r_emp.job_title);
    DBMS_OUTPUT.PUT_LINE('Rank Number: ' || v_rank_num);
    DBMS_OUTPUT.PUT_LINE('Rank Title: ' || v_rank_title);
    DBMS_OUTPUT.PUT_LINE('Salary: ' || TO_CHAR(r_emp.salary, '$999,999.00'));
    IF v_rank_num <= 2 AND r_emp.salary < 100000 THEN
        DBMS_OUTPUT.PUT_LINE('Promotion Status: Promotion eligible');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Promotion Status: Not eligible for promotion yet');
    END IF;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Error: Employee ID 14 not found.');
END;
/

SET SERVEROUTPUT ON;

-- TASK E1: Basic LOOP - Tuition Fee Calculator
-- Student: [CYOMORO Bruce] | ID: [Reg :29843]
--This block calculates cumulative tuition fees using a basic LOOP structure.
--It fetches course names and credits starting from course_id 101, adding them 
--to a running total.After loop exit, it outputs the grand total and average cost per credits

DECLARE
    v_course_id     courses.course_id%TYPE := 101;
    v_course_name   courses.course_name%TYPE;
    v_credits       courses.credits%TYPE
    v_total_credits NUMBER := 0;
    v_total_tuition NUMBER := 0;
    v_cost_per_cred CONSTANT NUMBER := 150000;
BEGIN
    LOOP
        BEGIN
            SELECT course_name, credits
            INTO v_course_name, v_credits
            FROM courses
            WHERE course_id = v_course_id;
            v_total_credits := v_total_credits + v_credits;
            v_total_tuition := v_total_credits * v_cost_per_cred;
            DBMS_OUTPUT.PUT_LINE('Added: ' || v_course_name || ' (' || v_credits || ') | Total: ' || 
                                 v_total_credits || ' credits | RWF ' || 
                                 TO_CHAR(v_total_credits * v_cost_per_cred, 'FM999,999,999'));
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                NULL;
        END;
        EXIT WHEN v_total_credits >= 15;
        v_course_id := v_course_id + 1;
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('--------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Final Total Credits: ' || v_total_credits);
    DBMS_OUTPUT.PUT_LINE('Final Total Tuition: RWF ' || TO_CHAR(v_total_tuition, 'FM999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Average Cost per Credit: RWF ' || TO_CHAR(v_total_tuition / v_total_credits, 'FM999,999,999.00'));
END;
/
SET SERVEROUTPUT ON;

-- TASK E2: WHILE Loop - Department Salary Report
-- Student: [CYOMORO Bruce] | ID: [Reg :29843]
--This block uses a WHILE loop with an explicit cursor to process Computer Science employees.
--It tracks total salary, high/low earners, and the highest-paid employee.

SET SERVEROUTPUT ON;

DECLARE
    v_total_employees   NUMBER := 0;
    v_total_salary      NUMBER := 0;
    v_high_earners      NUMBER := 0;
    v_low_earners       NUMBER := 0;
    v_highest_name      VARCHAR2(100) := 'N/A';
    v_highest_salary    NUMBER := 0;
    CURSOR c_cs_emps IS
        SELECT e.first_name, e.last_name, e.salary
        FROM employees e
        JOIN departments d ON e.department = d.department_name
        WHERE d.department_name = 'Computer Science';
    r_emp c_cs_emps%ROWTYPE;
BEGIN
    OPEN c_cs_emps;
    FETCH c_cs_emps INTO r_emp;
    WHILE c_cs_emps%FOUND LOOP
        v_total_employees := v_total_employees + 1;
        v_total_salary    := v_total_salary + r_emp.salary;
        IF r_emp.salary > 75000 THEN
            v_high_earners := v_high_earners + 1;
        ELSIF r_emp.salary < 65000 THEN
            v_low_earners := v_low_earners + 1;
        END IF;
        IF r_emp.salary > v_highest_salary THEN
            v_highest_salary := r_emp.salary;
            v_highest_name   := r_emp.first_name || ' ' || r_emp.last_name;
        END IF;
        FETCH c_cs_emps INTO r_emp;
    END LOOP;
    
    CLOSE c_cs_emps;
    DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
    DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_total_employees);
    DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TO_CHAR(v_total_salary, 'FM999,999,999'));
    
    IF v_total_employees > 0 THEN
        DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' || TO_CHAR(v_total_salary / v_total_employees, 'FM999,999,999.00'));
    ELSE
        DBMS_OUTPUT.PUT_LINE('Average Salary: RWF 0');
    END IF;
    DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high_earners);
    DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low_earners);
    DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_highest_name || ' - RWF ' || TO_CHAR(v_highest_salary, 'FM999,999,999'));
    DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/

SET SERVEROUTPUT ON;
-- TASK E3: FOR Loop - Academic Performance Table
-- Student: [CYOMORO Bruce] | ID: [Reg :29843]
--This block uses a numeric FOR loop over student IDs 1001 to 1010. For each student, 
--it fetches their name, GPA, and enrollment count. 
DECLARE
    v_student_name   VARCHAR2(100);
    v_gpa            students.gpa%TYPE;
    v_enroll_count   NUMBER;
    v_perf_label     VARCHAR2(30);
    v_load_label     VARCHAR2(20);
    v_total_students NUMBER := 0;
    v_summa_count    NUMBER := 0;
    v_magna_count    NUMBER := 0;
    v_cum_count      NUMBER := 0;
    v_sat_count      NUMBER := 0;
    v_prob_count     NUMBER := 0;
BEGIN
    FOR i IN 1001..1010 LOOP
        BEGIN
            SELECT first_name || ' ' || last_name, gpa
            INTO v_student_name, v_gpa
            FROM students
            WHERE student_id = i;
            SELECT COUNT(*)
            INTO v_enroll_count
            FROM enrollments
            WHERE student_id = i;
            CASE
                WHEN v_gpa >= 3.9 THEN
                    v_perf_label  := 'Summa Cum Laude';
                    v_summa_count := v_summa_count + 1;
                WHEN v_gpa >= 3.7 AND v_gpa < 3.9 THEN
                    v_perf_label  := 'Magna Cum Laude';
                    v_magna_count := v_magna_count + 1;
                WHEN v_gpa >= 3.5 AND v_gpa < 3.7 THEN
                    v_perf_label  := 'Cum Laude';
                    v_cum_count   := v_cum_count + 1;
                WHEN v_gpa >= 3.0 AND v_gpa < 3.5 THEN
                    v_perf_label  := 'Satisfactory';
                    v_sat_count   := v_sat_count + 1;
                ELSE
                    v_perf_label  := 'Probation';
                    v_prob_count  := v_prob_count + 1;
            END CASE;
            CASE
                WHEN v_enroll_count <= 1 THEN
                    v_load_label := 'Under-enrolled';
                WHEN v_enroll_count BETWEEN 2 AND 3 THEN
                    v_load_label := 'Normal Load';
                ELSE
                    v_load_label := 'Full Load';
            END CASE;
            
            DBMS_OUTPUT.PUT_LINE('ID:' || i || ' | ' || RPAD(v_student_name, 18) || 
                                 ' | GPA:' || TO_CHAR(v_gpa, '0.0') || ' | ' || RPAD(v_perf_label, 18) || 
                                 ' | ' || v_load_label);
                                 
            v_total_students := v_total_students + 1;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                NULL;
        END;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('--------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Total Students Processed: ' || v_total_students);
    DBMS_OUTPUT.PUT_LINE('Summa Cum Laude : ' || v_summa_count);
    DBMS_OUTPUT.PUT_LINE('Magna Cum Laude : ' || v_magna_count);
    DBMS_OUTPUT.PUT_LINE('Cum Laude       : ' || v_cum_count);
    DBMS_OUTPUT.PUT_LINE('Satisfactory    : ' || v_sat_count);
    DBMS_OUTPUT.PUT_LINE('Probation       : ' || v_prob_count);
END;
/
SET SERVEROUTPUT ON;


-- TASK F1: Combined Challenge - Employee Profile Report
-- Student: [CYOMORO Bruce] | ID: [Reg :29843]
-- Student: [Your Name] | ID: [Your ID]
--This block generates a complete profile report for employee_id = 5 (Tom Engineer).
-- Step 1: Uses %ROWTYPE to fetch Tom's full row, computes tenure using MONTHS_BETWEEN, 
--and classifies service status via IF/ELSIF/ELSE.
-- Step 2: Uses a searched CASE statement to assign Pay Grades 1-5 based on salary ranges:
-- Grade 1: < 50k | Grade 2: 50k-69,999 | Grade 3: 70k-89,999 | Grade 4: 90k-110k | Grade 5: > 110k.
-- Evaluates raise eligibility (tenure > 3 yrs AND salary < 85,000).
--Step 3: Uses a cursor FOR loop over all colleagues in Tom's department to calculate
-- colleague count, department max salary, and higher-earning colleagues.
--Step 4: Prints the structured report formatted with TO_CHAR.
DECLARE
   
    r_emp   employees%ROWTYPE;
    v_years_service     NUMBER(4, 1);
    v_service_status    VARCHAR2(20);
    
    
    v_pay_grade         NUMBER(1);
    v_raise_status      VARCHAR2(30);
    v_proposed_salary   NUMBER;
    
   
    v_dept_colleagues   NUMBER := 0;
    v_dept_max_salary   NUMBER := 0;
    v_earning_more      NUMBER := 0;
BEGIN
    SELECT *
    INTO r_emp
    FROM employees
    WHERE employee_id = 5;

    v_years_service := MONTHS_BETWEEN(SYSDATE, r_emp.hire_date) / 12;


    IF v_years_service < 2 THEN
        v_service_status := 'Probationary';
    ELSIF v_years_service BETWEEN 2 AND 5 THEN
        v_service_status := 'Confirmed';
    ELSE
        v_service_status := 'Senior Staff';
    END IF;


    CASE
        WHEN r_emp.salary < 50000 THEN
            v_pay_grade := 1;
        WHEN r_emp.salary BETWEEN 50000 AND 69999 THEN
            v_pay_grade := 2;
        WHEN r_emp.salary BETWEEN 70000 AND 89999 THEN
            v_pay_grade := 3;
        WHEN r_emp.salary BETWEEN 90000 AND 109999 THEN
            v_pay_grade := 4;
        ELSE
            v_pay_grade := 5;
    END CASE;

   
    IF v_years_service > 3 AND r_emp.salary < 85000 THEN
        v_raise_status    := 'Raise recommended';
        v_proposed_salary := r_emp.salary * 1.10;
    ELSE
        v_raise_status    := 'No raise due';
        v_proposed_salary := r_emp.salary;
    END IF;

    FOR col IN (
        SELECT employee_id, salary
        FROM employees
        WHERE department = r_emp.department
    ) LOOP
        
        IF col.employee_id != r_emp.employee_id THEN
            v_dept_colleagues := v_dept_colleagues + 1;
            
            IF col.salary > r_emp.salary THEN
                v_earning_more := v_earning_more + 1;
            END IF;
        END IF;

        IF col.salary > v_dept_max_salary THEN
            v_dept_max_salary := col.salary;
        END IF;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('EMPLOYEE PROFILE REPORT');
    DBMS_OUTPUT.PUT_LINE('AUCA Staff Records System');
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('Employee: ' || r_emp.first_name || ' ' || r_emp.last_name || ' (ID: ' || r_emp.employee_id || ')');
    DBMS_OUTPUT.PUT_LINE('Department: ' || r_emp.department);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || r_emp.job_title);
    DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(r_emp.hire_date, 'DD-MON-YY') || ' | Years of Service: ' || TO_CHAR(v_years_service, 'FM990.0'));
    DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_service_status);
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(r_emp.salary, 'FM999,999,999') || ' | Pay Grade: ' || v_pay_grade);
    DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_status);
    IF v_raise_status = 'Raise recommended' THEN
        DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || TO_CHAR(v_proposed_salary, 'FM999,999,999'));
    ELSE
        DBMS_OUTPUT.PUT_LINE('Proposed Salary: N/A');
    END IF;
    DBMS_OUTPUT.PUT_LINE('-------------------------');
    DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_dept_colleagues);
    DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TO_CHAR(v_dept_max_salary, 'FM999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_earning_more);
    DBMS_OUTPUT.PUT_LINE('========================================');

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Error: Employee ID 5 was not found in the database.');
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('Execution Error: ' || SQLERRM);
END;
/

--Section G: SQL
--Task G1  Plain SQL Aggregation
-- Student: [CYOMORO Bruce] | ID: [Reg :29843]
SELECT 
    COUNT(*) AS total_employees,
    NVL(SUM(salary), 0) AS total_salary_bill,
    NVL(ROUND(AVG(salary), 2), 0) AS average_salary,
    COUNT(CASE WHEN salary > 75000 THEN 1 END) AS high_earners,
    COUNT(CASE WHEN salary < 65000 THEN 1 END) AS low_earners,
    MAX(first_name || ' ' || last_name) KEEP (DENSE_RANK LAST ORDER BY salary) AS highest_paid_name,
    MAX(salary) AS highest_paid_salary
FROM employees
WHERE department = 'Computer Science';

























