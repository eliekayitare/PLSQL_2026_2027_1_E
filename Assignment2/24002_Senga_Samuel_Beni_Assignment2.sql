/*
======================================================
TASK A1: SQL Recap
Student: Senga Samuel Beni  ID: 24002
======================================================
This script demonstrates multi-table queries using LEFT JOIN,
correlated subqueries, GROUP BY, and HAVING.
*/

-- A1(a): Department Summary Query
SELECT 
    d.department_name,
    d.location,
    COUNT(DISTINCT e.employee_id) AS total_employees,
    NVL(SUM(e.salary), 0) AS total_salary_bill,
    ROUND(NVL(AVG(e.salary), 0), 2) AS average_salary,
    (SELECT COUNT(*) 
     FROM COURSES c 
     WHERE c.department = d.department_name) AS course_count
FROM DEPARTMENTS d
LEFT JOIN EMPLOYEES e 
    ON d.department_name = e.department
GROUP BY 
    d.department_name, 
    d.location
ORDER BY 
    total_salary_bill DESC;

-- A1(b): Over-Budget Departments Query
SELECT 
    d.department_name,
    d.budget,
    SUM(e.salary) AS total_salary_bill,
    (SUM(e.salary) - d.budget) AS amount_over_budget
FROM DEPARTMENTS d
JOIN EMPLOYEES e 
    ON d.department_name = e.department
GROUP BY 
    d.department_name, 
    d.budget
HAVING 
    SUM(e.salary) > d.budget;

--SECTION B
    
/*
======================================================
TASK B1: Variables and DBMS_OUTPUT
Student: Senga Samuel Beni  ID: 24002
======================================================
Demonstrates basic scalar variable declaration, initialization, 
boolean logic conversion, and formatted output.
*/
DECLARE
    v_course_name   VARCHAR2(100) := 'Database Management Systems';
    v_credits       NUMBER(1)     := 4;
    v_semester_start DATE         := DATE '2024-09-01';
    v_is_heavy      BOOLEAN       := (v_credits >= 3);
    v_heavy_text    VARCHAR2(10);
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

/*
======================================================
TASK B2: SELECT INTO with %TYPE
Student: Senga Samuel Beni  ID: 24002
======================================================
Fetches course details using anchored %TYPE declarations and prints 
a conditional message based on max_students.
*/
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


/*
======================================================
TASK B3: %ROWTYPE Record Variable
Student: Senga Samuel Beni  ID: 24002
======================================================
Fetches a full row into an employees record and computes service years.
*/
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
    v_years_worked := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12);

    DBMS_OUTPUT.PUT_LINE('Full Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, '999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Hire Year: ' || v_hire_year);
    DBMS_OUTPUT.PUT_LINE('Years Worked: ' || v_years_worked);
END;
/


--SECTION C
/*
======================================================
TASK C1: Employee Commission Checker
Student: Senga Samuel Beni  ID: 24002
======================================================
Evaluates employee salary and commission conditions using IF/ELSIF/ELSE.
*/
DECLARE
    v_salary         EMPLOYEES.salary%TYPE;
    v_commission_pct EMPLOYEES.commission_pct%TYPE;
    v_potential_earn NUMBER;
BEGIN
    SELECT salary, commission_pct
    INTO v_salary, v_commission_pct
    FROM EMPLOYEES
    WHERE employee_id = 1;

    IF v_commission_pct IS NOT NULL AND v_salary > 80000 THEN
        DBMS_OUTPUT.PUT_LINE('High-value manager with commission');
    ELSIF v_commission_pct IS NOT NULL AND v_salary <= 80000 THEN
        DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');
    ELSIF v_commission_pct IS NULL AND v_salary > 90000 THEN
        DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Standard employee profile');
    END IF;

    v_potential_earn := v_salary + (v_salary * NVL(v_commission_pct, 0));
    DBMS_OUTPUT.PUT_LINE('Total Potential Earnings: RWF ' || TO_CHAR(v_potential_earn, '999,999,999.00'));
END;
/

/*
======================================================
TASK C2: Course Availability Check
Student: Senga Samuel Beni  ID: 24002
======================================================
Calculates course enrollment status against capacity thresholds.
*/
DECLARE
    v_course_name COURSES.course_name%TYPE;
    v_max_seats   COURSES.max_students%TYPE;
    v_enrolled    NUMBER;
    v_status      VARCHAR2(100);
BEGIN
    SELECT course_name, max_students
    INTO v_course_name, v_max_seats
    FROM COURSES
    WHERE course_id = 103;

    SELECT COUNT(*)
    INTO v_enrolled
    FROM ENROLLMENTS
    WHERE course_id = 103;

    IF v_enrolled < (v_max_seats * 0.5) THEN
        v_status := 'Open, plenty of seats available';
    ELSIF v_enrolled >= (v_max_seats * 0.5) AND v_enrolled <= (v_max_seats * 0.8) THEN
        v_status := 'Filling up, limited seats';
    ELSIF v_enrolled > (v_max_seats * 0.8) AND v_enrolled < v_max_seats THEN
        v_status := 'Almost full, enroll soon';
    ELSE
        v_status := 'FULL, enrollment closed';
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course Name: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Max Capacity: ' || v_max_seats);
    DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);
    DBMS_OUTPUT.PUT_LINE('Availability Status: ' || v_status);
END;
/

/*
======================================================
TASK C3: Student Age Check
Student: Senga Samuel Beni  ID: 24002
======================================================
Calculates student age and checks enrollment year using separate IF statements.
*/
DECLARE
    v_first_name      STUDENTS.first_name%TYPE;
    v_last_name       STUDENTS.last_name%TYPE;
    v_dob             STUDENTS.date_of_birth%TYPE;
    v_enroll_date     STUDENTS.enrollment_date%TYPE;
    v_age             NUMBER;
    v_enroll_year     NUMBER;
BEGIN
    SELECT first_name, last_name, date_of_birth, enrollment_date
    INTO v_first_name, v_last_name, v_dob, v_enroll_date
    FROM STUDENTS
    WHERE student_id = 1020;

    v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_dob) / 12);
    v_enroll_year := EXTRACT(YEAR FROM v_enroll_date);

    DBMS_OUTPUT.PUT_LINE('Student: ' || v_first_name || ' ' || v_last_name);
    DBMS_OUTPUT.PUT_LINE('Age: ' || v_age || ' years');

    IF v_age < 18 THEN
        DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');
    ELSIF v_age BETWEEN 18 AND 25 THEN
        DBMS_OUTPUT.PUT_LINE('Traditional student age');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Mature student, eligible for the evening program');
    END IF;

    IF v_enroll_year = 2023 THEN
        DBMS_OUTPUT.PUT_LINE('Note: First-year cohort (2023)');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Note: Joined in ' || v_enroll_year);
    END IF;
END;
/

--SECTION D
/*
======================================================
TASK D1: Score to Grade Conversion
Student: Senga Samuel Beni  ID: 24002
======================================================
Evaluates raw score against thresholds using a searched CASE.
*/
DECLARE
    v_score        ENROLLMENTS.score%TYPE;
    v_stored_grade ENROLLMENTS.grade%TYPE;
    v_comp_grade   VARCHAR2(2);
BEGIN
    SELECT score, grade
    INTO v_score, v_stored_grade
    FROM ENROLLMENTS
    WHERE enrollment_id = 5;

    v_comp_grade := CASE
        WHEN v_score IS NULL THEN 'Not yet graded'
        WHEN v_score >= 90 THEN 'A'
        WHEN v_score >= 80 THEN 'B'
        WHEN v_score >= 70 THEN 'C'
        WHEN v_score >= 60 THEN 'D'
        ELSE 'F'
    END;

    IF NVL(v_stored_grade, 'N/A') = v_comp_grade THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' 
        || NVL(v_stored_grade, 'NULL') 
        || ', computed ' || v_comp_grade || ')');
    END IF;
END;
/


/*
======================================================
TASK D2: Department Building Codes
Student: Senga Samuel Beni  ID: 24002
======================================================
Uses simple CASE for building codes and a CASE expression for budget status.
*/
DECLARE
    v_dept_rec DEPARTMENTS%ROWTYPE;
    v_building VARCHAR2(50);
    v_budget_status VARCHAR2(50);
BEGIN
    SELECT * INTO v_dept_rec
    FROM DEPARTMENTS
    WHERE department_name = 'Computer Science';

    v_building := CASE v_dept_rec.department_name
        WHEN 'Computer Science' THEN 'BLD-CS | ICT Wing'
        WHEN 'Mathematics'      THEN 'BLD-MT | Science Wing'
        WHEN 'Business'         THEN 'BLD-BS | Commerce Wing'
        WHEN 'Engineering'      THEN 'BLD-EN | Technical Wing'
        WHEN 'Psychology'       THEN 'BLD-PS | Humanities Wing'
        ELSE                         'BLD-GN | General Wing'
    END;

    v_budget_status := CASE
        WHEN v_dept_rec.budget > 600000 THEN 'Well Funded'
        WHEN v_dept_rec.budget BETWEEN 400000 AND 600000 THEN 'Adequately Funded'
        ELSE 'Underfunded'
    END;

    DBMS_OUTPUT.PUT_LINE('Department: ' || v_dept_rec.department_name);
    DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_building);
    DBMS_OUTPUT.PUT_LINE('Budget: RWF ' || TO_CHAR(v_dept_rec.budget, '999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Budget Status: ' || v_budget_status);
END;
/

/*
======================================================
TASK D3: Job Title Rank
Student: Senga Samuel Beni  ID: 24002
======================================================
Assigns academic/staff ranks via searched CASE with wildcard checks.
*/
DECLARE
    v_emp EMPLOYEES%ROWTYPE;
    v_rank_num NUMBER;
    v_rank_title VARCHAR2(50);
BEGIN
    SELECT * INTO v_emp
    FROM EMPLOYEES
    WHERE employee_id = 14;

    CASE 
        WHEN v_emp.job_title = 'Full Professor' THEN
            v_rank_num := 1; v_rank_title := 'Senior Academic';
        WHEN v_emp.job_title = 'Associate Professor' THEN
            v_rank_num := 2; v_rank_title := 'Mid Academic';
        WHEN v_emp.job_title = 'Assistant Professor' THEN
            v_rank_num := 3; v_rank_title := 'Junior Academic';
        WHEN v_emp.job_title LIKE '%Developer%' OR v_emp.job_title LIKE '%Engineer%' THEN
            v_rank_num := 4; v_rank_title := 'Technical Staff';
        WHEN v_emp.job_title LIKE '%Admin%' OR v_emp.job_title LIKE '%Coordinator%' THEN
            v_rank_num := 5; v_rank_title := 'Administrative Staff';
        ELSE
            v_rank_num := 6; v_rank_title := 'General Staff';
    END CASE;

    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
    DBMS_OUTPUT.PUT_LINE('Rank Number: ' || v_rank_num);
    DBMS_OUTPUT.PUT_LINE('Rank Title: ' || v_rank_title);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, '999,999,999'));

    IF v_rank_num <= 2 AND v_emp.salary < 100000 THEN
        DBMS_OUTPUT.PUT_LINE('Promotion Status: Promotion eligible');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Promotion Status: Not eligible for promotion yet');
    END IF;
END;
/


--SECTION E
/*
======================================================
TASK E1: Basic LOOP: Tuition Fee Calculator
Student: Senga Samuel Beni  ID: 24002
======================================================
Iterates through courses sequentially using a basic LOOP until tuition credit threshold is met.
*/
DECLARE
    v_curr_id       NUMBER := 101;
    v_course_name   COURSES.course_name%TYPE;
    v_credits       COURSES.credits%TYPE;
    v_total_credits NUMBER := 0;
    v_total_tuition NUMBER := 0;
    c_rate_per_credit CONSTANT NUMBER := 150000;
BEGIN
    LOOP
        SELECT course_name, credits
        INTO v_course_name, v_credits
        FROM COURSES
        WHERE course_id = v_curr_id;

        v_total_credits := v_total_credits + v_credits;
        v_total_tuition := v_total_credits * c_rate_per_credit;

        DBMS_OUTPUT.PUT_LINE('Added: ' || v_course_name || ' (' || 
        v_credits || ' credits) | Total: ' || 
                             v_total_credits || ' credits | RWF ' || 
                             TO_CHAR(v_total_tuition, '999,999,999'));

        EXIT WHEN v_total_credits >= 15;
        v_curr_id := v_curr_id + 1;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('----------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Final Total Credits: ' || v_total_credits);
    DBMS_OUTPUT.PUT_LINE('Final Total Tuition: RWF ' || 
    TO_CHAR(v_total_tuition, '999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Average Cost Per Credit: RWF ' 
    || TO_CHAR(v_total_tuition / v_total_credits, '999,999,999.00'));
END;
/

/*
======================================================
TASK E2: WHILE Loop: Department Salary Report
Student: Senga Samuel Beni  ID: 24002
======================================================
Uses an explicit cursor and a WHILE loop to calculate Computer Science payroll metrics.
*/
DECLARE
    CURSOR c_cs_emp IS
        SELECT first_name, last_name, salary
        FROM EMPLOYEES
        WHERE department = 'Computer Science';

    v_emp_rec      c_cs_emp%ROWTYPE;
    v_total_emp    NUMBER := 0;
    v_total_salary NUMBER := 0;
    v_high_earners NUMBER := 0;
    v_low_earners  NUMBER := 0;
    v_max_salary   NUMBER := -1;
    v_highest_paid VARCHAR2(100);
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

        IF v_emp_rec.salary > v_max_salary THEN
            v_max_salary   := v_emp_rec.salary;
            v_highest_paid := v_emp_rec.first_name || ' ' || v_emp_rec.last_name;
        END IF;

        FETCH c_cs_emp INTO v_emp_rec;
    END LOOP;
    CLOSE c_cs_emp;

    DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
    DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_total_emp);
    DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TO_CHAR(v_total_salary, '999,999,999'));
    IF v_total_emp > 0 THEN
        DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' || TO_CHAR(ROUND(v_total_salary / v_total_emp, 2), '999,999,999.00'));
    ELSE
        DBMS_OUTPUT.PUT_LINE('Average Salary: RWF 0');
    END IF;
    DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high_earners);
    DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low_earners);
    DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_highest_paid || ' RWF ' || TO_CHAR(v_max_salary, '999,999,999'));
    DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/

/*
======================================================
TASK E3: FOR Loop: Academic Performance Table
Student: Senga Samuel Beni  ID: 24002
======================================================
Iterates across student IDs using a FOR loop and formats academic performance.
*/
DECLARE
    v_name         VARCHAR2(100);
    v_gpa          STUDENTS.gpa%TYPE;
    v_enroll_cnt   NUMBER;
    v_perf_label   VARCHAR2(30);
    v_load_label   VARCHAR2(30);
    v_printed_cnt  NUMBER := 0;
    
    v_summa_cnt    NUMBER := 0;
    v_magna_cnt    NUMBER := 0;
    v_cum_cnt      NUMBER := 0;
    v_sat_cnt      NUMBER := 0;
    v_prob_cnt     NUMBER := 0;
BEGIN
    FOR i IN 1001..1010 LOOP
        BEGIN
            SELECT first_name || ' ' || last_name, gpa
            INTO v_name, v_gpa
            FROM STUDENTS
            WHERE student_id = i;

            SELECT COUNT(*)
            INTO v_enroll_cnt
            FROM ENROLLMENTS
            WHERE student_id = i;

            v_perf_label := CASE
                WHEN v_gpa >= 3.90 THEN 'Summa Cum Laude'
                WHEN v_gpa >= 3.70 THEN 'Magna Cum Laude'
                WHEN v_gpa >= 3.50 THEN 'Cum Laude'
                WHEN v_gpa >= 3.00 THEN 'Satisfactory'
                ELSE 'Probation'
            END;

            IF v_perf_label = 'Summa Cum Laude' THEN v_summa_cnt := v_summa_cnt + 1;
            ELSIF v_perf_label = 'Magna Cum Laude' THEN v_magna_cnt := v_magna_cnt + 1;
            ELSIF v_perf_label = 'Cum Laude' THEN v_cum_cnt := v_cum_cnt + 1;
            ELSIF v_perf_label = 'Satisfactory' THEN v_sat_cnt := v_sat_cnt + 1;
            ELSE v_prob_cnt := v_prob_cnt + 1;
            END IF;

            v_load_label := CASE
                WHEN v_enroll_cnt <= 1 THEN 'Under-enrolled'
                WHEN v_enroll_cnt BETWEEN 2 AND 3 THEN 'Normal Load'
                ELSE 'Full Load'
            END;

            DBMS_OUTPUT.PUT_LINE('ID:' || i || ' | ' || RPAD(v_name, 18) || ' | GPA:' || TO_CHAR(v_gpa, '0.0') || 
                                 ' | ' || RPAD(v_perf_label, 16) || ' | ' || v_load_label);

            v_printed_cnt := v_printed_cnt + 1;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                NULL;
        END;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('----------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Total Students Processed: ' || v_printed_cnt);
    DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa_cnt);
    DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_magna_cnt);
    DBMS_OUTPUT.PUT_LINE('Cum Laude: ' || v_cum_cnt);
    DBMS_OUTPUT.PUT_LINE('Satisfactory: ' || v_sat_cnt);
    DBMS_OUTPUT.PUT_LINE('Probation: ' || v_prob_cnt);
END;
/

--SECTION F

/*
======================================================
TASK F1: Employee Profile Report
Student: Senga Samuel Beni  ID: 24002
======================================================
Comprehensive profile report integrating variables, %ROWTYPE, IF conditions, 
CASE expressions, and CURSOR FOR loop metrics.
*/
DECLARE
    -- Step 1 Variables
    v_emp           EMPLOYEES%ROWTYPE;
    v_years_service NUMBER;
    v_service_status VARCHAR2(30);

    -- Step 2 Variables
    v_pay_grade     NUMBER;
    v_raise_status  VARCHAR2(30);
    v_prop_salary   NUMBER;

    -- Step 3 Variables
    v_dept_colleagues NUMBER := 0;
    v_dept_max_sal    NUMBER := 0;
    v_colleagues_more NUMBER := 0;
BEGIN
    -- Step 1: Fetch Profile & Service Classification
    SELECT * INTO v_emp
    FROM EMPLOYEES
    WHERE employee_id = 5;

    v_years_service := MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12;

    IF v_years_service < 2 THEN
        v_service_status := 'Probationary';
    ELSIF v_years_service BETWEEN 2 AND 5 THEN
        v_service_status := 'Confirmed';
    ELSE
        v_service_status := 'Senior Staff';
    END IF;

    -- Step 2: Salary Analysis
    -- Salary Pay Grade Scale: Grade 1 (<50k), Grade 2 (50k-70k), Grade 3 (70k-90k), Grade 4 (90k-110k), Grade 5 (>110k)
    v_pay_grade := CASE
        WHEN v_emp.salary < 50000 THEN 1
        WHEN v_emp.salary BETWEEN 50000 AND 69999 THEN 2
        WHEN v_emp.salary BETWEEN 70000 AND 89999 THEN 3
        WHEN v_emp.salary BETWEEN 90000 AND 109999 THEN 4
        ELSE 5
    END;

    IF v_years_service > 3 AND v_emp.salary < 85000 THEN
        v_raise_status := 'Raise recommended';
        v_prop_salary  := v_emp.salary * 1.10;
    ELSE
        v_raise_status := 'No raise due';
        v_prop_salary  := v_emp.salary;
    END IF;

    -- Step 3: Department Summary
    FOR rec IN (SELECT employee_id, salary FROM EMPLOYEES WHERE department = v_emp.department) LOOP
        IF rec.salary > v_dept_max_sal THEN
            v_dept_max_sal := rec.salary;
        END IF;

        IF rec.employee_id != v_emp.employee_id THEN
            v_dept_colleagues := v_dept_colleagues + 1;
            IF rec.salary > v_emp.salary THEN
                v_colleagues_more := v_colleagues_more + 1;
            END IF;
        END IF;
    END LOOP;

    -- Step 4: Formatted Report Output
    DBMS_OUTPUT.PUT_LINE('====================================================');
    DBMS_OUTPUT.PUT_LINE('EMPLOYEE PROFILE REPORT');
    DBMS_OUTPUT.PUT_LINE('AUCA Staff Records System');
    DBMS_OUTPUT.PUT_LINE('====================================================');
    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name || ' (ID: ' || v_emp.employee_id || ')');
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
    DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(v_emp.hire_date, 'DD-MON-YY') || '  Years of Service: ' || TO_CHAR(v_years_service, '99.0'));
    DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_service_status);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, '999,999') || ' | Pay Grade: ' || v_pay_grade);
    DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_status);
    DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || TO_CHAR(v_prop_salary, '999,999'));
    DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_dept_colleagues);
    DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TO_CHAR(v_dept_max_sal, '999,999'));
    DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_colleagues_more);
    DBMS_OUTPUT.PUT_LINE('====================================================');
END;
/

--SECTION G

/*
======================================================
TASK G1: Equivalent Pure SQL Query
Student: Senga Samuel Beni  ID: 24002
======================================================
Produces identical summary metrics to Task E2 using pure ANSI SQL.
*/
WITH cs_stats AS (
    SELECT 
        COUNT(*) AS total_emp,
        SUM(salary) AS total_salary_bill,
        ROUND(AVG(salary), 2) AS avg_salary,
        COUNT(CASE WHEN salary > 75000 THEN 1 END) AS high_earners,
        COUNT(CASE WHEN salary < 65000 THEN 1 END) AS low_earners,
        MAX(salary) AS max_salary
    FROM EMPLOYEES
    WHERE department = 'Computer Science'
),
highest_emp AS (
    SELECT first_name || ' ' || last_name AS highest_paid_name, salary
    FROM EMPLOYEES
    WHERE department = 'Computer Science'
    AND salary = (SELECT MAX(salary) FROM EMPLOYEES WHERE department = 'Computer Science')
    AND ROWNUM = 1
)
SELECT 
    s.total_emp,
    s.total_salary_bill,
    s.avg_salary,
    s.high_earners,
    s.low_earners,
    h.highest_paid_name || ' RWF ' || TO_CHAR(h.salary, '999,999,999') AS highest_paid
FROM cs_stats s
CROSS JOIN highest_emp h;