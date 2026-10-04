-- ============================================================================
-- SQL MASTERY ASSIGNMENT 2
-- Student Name: Izere Umwali Christa | Student ID: 28285
-- ============================================================================
-- ============================================================================
-- SECTION A
-- ============================================================================
-- A1 (a). Task: Department Summary with Left Join and Correlated Subquery
-- Student Name: Izere Umwali Christa | ID: 28285
-- This query uses a LEFT JOIN to include all departments (even those with 
-- no employees) to calculate employee counts, total salary, and average salary. A 
-- correlated subquery is used to count courses per department. Results are ordered 
-- by total salary bill descending.
SELECT d.department_name,
       d.location,
       COUNT(e.employee_id) AS num_employees,
       NVL(SUM(e.salary), 0) AS total_salary_bill,
       NVL(ROUND(AVG(e.salary), 2), 0) AS avg_salary,
       (SELECT COUNT(*) FROM courses c WHERE c.department = d.department_name) AS num_courses
FROM departments d
LEFT JOIN employees e ON d.department_name = e.department
GROUP BY d.department_name, d.location
ORDER BY total_salary_bill DESC;

-- A1 (b). Task: Budget vs. Total Salary Bill Analysis using HAVING
-- Name: Izere Umwali Christa | ID: 28285
-- This query aggregates employee salaries per department and filters 
-- using a HAVING clause to isolate departments where the total salary bill exceeds 
-- the allocated budget, calculating the exact over-budget amount.
SELECT d.department_name,
       d.budget,
       SUM(e.salary) AS total_salary_bill,
       (SUM(e.salary) - d.budget) AS amount_over_budget
FROM departments d
JOIN employees e ON d.department_name = e.department
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget;

-- SECTION B: Variables, %TYPE, %ROWTYPE and DBMS_OUTPUT
-- ============================================================================

-- B1. Task: Variables and DBMS_OUTPUT
-- Name: Izere Umwali Christa | ID: 28285
-- Declares a VARCHAR2 course name, a NUMBER credits, a DATE for semester 
-- start, and a BOOLEAN to check heavy course status (>= 3 credits), converting the 
-- boolean to text for printing via DBMS_OUTPUT.
SET SERVEROUTPUT ON;

DECLARE
    v_course_name    VARCHAR2(100) := 'Database Management Systems';
    v_credits        NUMBER(1)     := 4;
    v_semester_start DATE          := DATE '2024-09-01';
    v_is_heavy       BOOLEAN;
    v_heavy_text     VARCHAR2(10);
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
    DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_semester_start, 'DD-MON-YY'));
    DBMS_OUTPUT.PUT_LINE('Heavy Course: ' || v_heavy_text);
END;
/

-- B2. Task: SELECT INTO and %TYPE Variables
-- Name: Izere Umwali Christa | ID: 28285
-- Uses %TYPE attribute to anchor variables to the COURSES table schema, 
-- fetches details for course_id 110 (Machine Learning), and conditionally prints a 
-- seat availability warning if max_students is 25 or fewer.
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
/

-- B3. Task: %ROWTYPE and Years of Service Calculation
-- Name: Izere Umwali Christa | ID: 28285
-- Declares a record variable using employees%ROWTYPE to fetch the complete row 
-- for employee_id 22, extracts the hire year, and computes total complete years worked.
SET SERVEROUTPUT ON;

DECLARE
    v_emp_row       employees%ROWTYPE;
    v_hire_year     NUMBER;
    v_service_years NUMBER;
BEGIN
    SELECT *
    INTO v_emp_row
    FROM employees
    WHERE employee_id = 22;

    v_hire_year := EXTRACT(YEAR FROM v_emp_row.hire_date);
    v_service_years := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp_row.hire_date) / 12);

    DBMS_OUTPUT.PUT_LINE('Full Name: ' || v_emp_row.first_name || ' ' || v_emp_row.last_name);
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp_row.department);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp_row.salary, '999,999'));
    DBMS_OUTPUT.PUT_LINE('Hire Year: ' || v_hire_year);
    DBMS_OUTPUT.PUT_LINE('Completed Years of Service: ' || v_service_years);
END;
/

-- SECTION C: IF/ELSIF/ELSE Conditions
-- ============================================================================

-- C1. Task: Employee Commission Checker
-- Name: Izere Umwali Christa | ID: 28285
-- Fetches employee_id 1 (John Manager) and uses an IF/ELSIF/ELSE 
-- structure to evaluate commission percentage and salary thresholds, printing the 
-- correct status message and total potential earnings.
SET SERVEROUTPUT ON;

DECLARE
    v_emp_row        employees%ROWTYPE;
    v_potential_earn NUMBER;
    v_message        VARCHAR2(100);
BEGIN
    SELECT *
    INTO v_emp_row
    FROM employees
    WHERE employee_id = 1;

    -- Evaluate commission and salary conditions
    IF v_emp_row.commission_pct IS NOT NULL AND v_emp_row.salary > 80000 THEN
        v_message := 'High-value manager with commission';
    ELSIF v_emp_row.commission_pct IS NOT NULL AND v_emp_row.salary <= 80000 THEN
        v_message := 'Manager with commission, standard tier';
    ELSIF v_emp_row.commission_pct IS NULL AND v_emp_row.salary > 90000 THEN
        v_message := 'Senior employee, consider adding a commission incentive';
    ELSE
        v_message := 'Standard employee profile';
    END IF;

    -- Calculate total potential earnings
    v_potential_earn := v_emp_row.salary + (v_emp_row.salary * NVL(v_emp_row.commission_pct, 0));

    DBMS_OUTPUT.PUT_LINE('Status Message: ' || v_message);
    DBMS_OUTPUT.PUT_LINE('Total Potential Earnings: RWF ' || TO_CHAR(v_potential_earn, '999,999'));
END;
/

-- C2. Task: Course Availability Check
-- Name: Izere Umwali Christa | ID: 28285
-- Fetches course details for course_id 103 (PL/SQL Programming), counts 
-- current enrollments, and uses an IF/ELSIF structure to categorize availability 
-- based on capacity thresholds.
SET SERVEROUTPUT ON;

DECLARE
    v_course_name  courses.course_name%TYPE;
    v_max_students courses.max_students%TYPE;
    v_enrolled     NUMBER;
    v_status       VARCHAR2(50);
BEGIN
    SELECT course_name, max_students
    INTO v_course_name, v_max_students
    FROM courses
    WHERE course_id = 103;

    SELECT COUNT(*)
    INTO v_enrolled
    FROM enrollments
    WHERE course_id = 103;

    -- Determine availability status
    IF v_enrolled < v_max_students * 0.5 THEN
        v_status := 'Open, plenty of seats available';
    ELSIF v_enrolled BETWEEN v_max_students * 0.5 AND v_max_students * 0.8 THEN
        v_status := 'Filling up, limited seats';
    ELSIF v_enrolled > v_max_students * 0.8 AND v_enrolled < v_max_students THEN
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

-- C3. Task: Student Age Check
-- Name: Izere Umwali Christa | ID: 28285
-- Fetches student_id 1020 (Tom Clark), calculates age using MONTHS_BETWEEN, 
-- applies IF/ELSIF/ELSE conditions for age categories, and a separate IF condition 
-- to check the enrollment cohort year.
SET SERVEROUTPUT ON;

DECLARE
    v_first_name      students.first_name%TYPE;
    v_last_name       students.last_name%TYPE;
    v_dob             students.date_of_birth%TYPE;
    v_enroll_date     students.enrollment_date%TYPE;
    v_age             NUMBER;
    v_age_category    VARCHAR2(100);
    v_cohort_note     VARCHAR2(100);
    v_enroll_year     NUMBER;
BEGIN
    SELECT first_name, last_name, date_of_birth, enrollment_date
    INTO v_first_name, v_last_name, v_dob, v_enroll_date
    FROM students
    WHERE student_id = 1020;

    -- Calculate age in whole years
    v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_dob) / 12);
    v_enroll_year := EXTRACT(YEAR FROM v_enroll_date);

    -- Age classification condition
    IF v_age < 18 THEN
        v_age_category := 'Minor student, parental consent required';
    ELSIF v_age BETWEEN 18 AND 25 THEN
        v_age_category := 'Traditional student age';
    ELSE
        v_age_category := 'Mature student, eligible for the evening program';
    END IF;

    -- Enrollment year cohort condition
    IF v_enroll_year = 2023 THEN
        v_cohort_note := 'First-year cohort (2023)';
    ELSE
        v_cohort_note := 'Joined in ' || v_enroll_year;
    END IF;

    DBMS_OUTPUT.PUT_LINE('Student: ' || v_first_name || ' ' || v_last_name);
    DBMS_OUTPUT.PUT_LINE('Age: ' || v_age || ' years');
    DBMS_OUTPUT.PUT_LINE('Category: ' || v_age_category);
    DBMS_OUTPUT.PUT_LINE('Cohort Status: ' || v_cohort_note);
END;
/

-- SECTION D: CASE Statements and Expressions
-- ============================================================================

-- D1. Task: Score to Grade Conversion
-- Name: Izere Umwali Christa | ID: 28285
-- Fetches the score and stored grade for enrollment_id 5, uses a 
-- searched CASE statement to compute the letter grade, and compares it against 
-- the stored grade to print a match verification message.
SET SERVEROUTPUT ON;

DECLARE
    v_score        enrollments.score%TYPE;
    v_stored_grade enrollments.grade%TYPE;
    v_computed     VARCHAR2(20);
BEGIN
    SELECT score, grade
    INTO v_score, v_stored_grade
    FROM enrollments
    WHERE enrollment_id = 5;

    -- Searched CASE statement for score to grade conversion
    v_computed := CASE 
                    WHEN v_score >= 90 THEN 'A'
                    WHEN v_score >= 80 AND v_score < 90 THEN 'B'
                    WHEN v_score >= 70 AND v_score < 80 THEN 'C'
                    WHEN v_score >= 60 AND v_score < 70 THEN 'D'
                    WHEN v_score < 60 THEN 'F'
                    ELSE 'Not yet graded'
                  END;

    DBMS_OUTPUT.PUT_LINE('Score: ' || NVL(TO_CHAR(v_score), 'NULL'));
    DBMS_OUTPUT.PUT_LINE('Stored Grade: ' || NVL(v_stored_grade, 'NULL'));
    DBMS_OUTPUT.PUT_LINE('Computed Grade: ' || v_computed);

    -- Compare computed grade with stored grade
    IF NVL(v_stored_grade, 'X') = NVL(v_computed, 'Y') THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || NVL(v_stored_grade, 'NULL') || ', computed ' || v_computed || ')');
    END IF;
END;
/

-- D2. Task: Department Building Codes
-- Name: Izere Umwali Christa | ID: 28285
-- Fetches the Computer Science department row, uses a simple CASE on 
-- department_name to assign a building code, and a CASE expression inside PUT_LINE 
-- to evaluate the department's budget status.
SET SERVEROUTPUT ON;

DECLARE
    v_dept_name  departments.department_name%TYPE;
    v_budget     departments.budget%TYPE;
    v_building   VARCHAR2(100);
    v_bldg_status VARCHAR2(50);
BEGIN
    SELECT department_name, budget
    INTO v_dept_name, v_budget
    FROM departments
    WHERE department_name = 'Computer Science';

    -- Simple CASE on department name
    v_building := CASE v_dept_name
                    WHEN 'Computer Science' THEN 'BLD-CS | ICT Wing'
                    WHEN 'Mathematics' THEN 'BLD-MT | Science Wing'
                    WHEN 'Business' THEN 'BLD-BS | Commerce Wing'
                    WHEN 'Engineering' THEN 'BLD-EN | Technical Wing'
                    WHEN 'Psychology' THEN 'BLD-PS | Humanities Wing'
                    ELSE 'BLD-GN | General Wing'
                  END;

    -- CASE expression for budget status
    v_bldg_status := CASE 
                       WHEN v_budget > 600000 THEN 'Well Funded'
                       WHEN v_budget BETWEEN 400000 AND 600000 THEN 'Adequately Funded'
                       ELSE 'Underfunded'
                     END;

    DBMS_OUTPUT.PUT_LINE('Department: ' || v_dept_name);
    DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_building);
    DBMS_OUTPUT.PUT_LINE('Budget: RWF ' || TO_CHAR(v_budget, '999,999'));
    DBMS_OUTPUT.PUT_LINE('Budget Status: ' || v_bldg_status);
END;
/

-- D3. Task: Job Title Rank
-- Name: Izere Umwali Christa | ID: 28285
-- Fetches employee_id 14 (Nina, Assistant Professor), uses a searched 
-- CASE on job_title to determine rank number and title, and applies an IF condition 
-- to evaluate promotion eligibility.
SET SERVEROUTPUT ON;

DECLARE
    v_emp_row    employees%ROWTYPE;
    v_rank_num   NUMBER;
    v_rank_title VARCHAR2(50);
    v_promo_status VARCHAR2(50);
BEGIN
    SELECT *
    INTO v_emp_row
    FROM employees
    WHERE employee_id = 14;

    -- Searched CASE on job_title
    IF v_emp_row.job_title = 'Full Professor' THEN
        v_rank_num := 1; v_rank_title := 'Senior Academic';
    ELSIF v_emp_row.job_title = 'Associate Professor' THEN
        v_rank_num := 2; v_rank_title := 'Mid Academic';
    ELSIF v_emp_row.job_title = 'Assistant Professor' THEN
        v_rank_num := 3; v_rank_title := 'Junior Academic';
    ELSIF v_emp_row.job_title LIKE '%Developer%' OR v_emp_row.job_title LIKE '%Engineer%' THEN
        v_rank_num := 4; v_rank_title := 'Technical Staff';
    ELSIF v_emp_row.job_title LIKE '%Admin%' OR v_emp_row.job_title LIKE '%Coordinator%' THEN
        v_rank_num := 5; v_rank_title := 'Administrative Staff';
    ELSE
        v_rank_num := 6; v_rank_title := 'General Staff';
    END IF;

    -- Promotion eligibility condition
    IF v_rank_num <= 2 AND v_emp_row.salary < 100000 THEN
        v_promo_status := 'Promotion eligible';
    ELSE
        v_promo_status := 'Not eligible for promotion yet';
    END IF;

    DBMS_OUTPUT.PUT_LINE('Employee Name: ' || v_emp_row.first_name || ' ' || v_emp_row.last_name);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp_row.job_title);
    DBMS_OUTPUT.PUT_LINE('Rank Number: ' || v_rank_num);
    DBMS_OUTPUT.PUT_LINE('Rank Title: ' || v_rank_title);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp_row.salary, '999,999'));
    DBMS_OUTPUT.PUT_LINE('Promotion Status: ' || v_promo_status);
END;
/

-- SECTION E: Loops
-- ============================================================================

-- E1. Task: Basic LOOP - Tuition Fee Calculator
-- Name: Izere Umwali Christa | ID: 28285
-- Uses a basic LOOP to iterate through courses starting from course_id 101, 
-- fetching names and credits, calculating tuition at RWF 150,000 per credit, keeping a running 
-- total, and exiting once total credits reach or exceed 15.
SET SERVEROUTPUT ON;

DECLARE
    v_course_id     courses.course_id%TYPE := 101;
    v_course_name   courses.course_name%TYPE;
    v_credits       courses.credits%TYPE;
    v_total_credits NUMBER := 0;
    v_total_tuition NUMBER := 0;
    c_cost_per_cred CONSTANT NUMBER := 150000;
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
                CONTINUE;
        END;

        v_total_credits := v_total_credits + v_credits;
        v_total_tuition := v_total_tuition + (v_credits * c_cost_per_cred);

        -- Using wider format mask '9,999,999' to prevent ######## display overflow
        DBMS_OUTPUT.PUT_LINE('Added: ' || v_course_name || ' (' || v_credits || ')  Total: ' || v_total_credits || ' credits | RWF ' || TO_CHAR(v_total_tuition, '9,999,999'));

        EXIT WHEN v_total_credits >= 15;

        v_course_id := v_course_id + 1;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Final Total Credits: ' || v_total_credits);
    DBMS_OUTPUT.PUT_LINE('Final Total Tuition: RWF ' || TO_CHAR(v_total_tuition, '9,999,999'));
    DBMS_OUTPUT.PUT_LINE('Average Cost Per Credit: RWF ' || TO_CHAR(v_total_tuition / v_total_credits, '9,999,999'));
END;
/

-- E2. Task: WHILE Loop - Department Salary Report
-- Name: Izere Umwali Christa | ID: 28285
-- Uses an explicit cursor with a WHILE loop to process employees in the 
-- Computer Science department, tracking total salary, earner tiers, and the highest-paid employee.
SET SERVEROUTPUT ON;

DECLARE
    CURSOR c_cs_emps IS
        SELECT first_name, last_name, salary
        FROM employees
        WHERE department = 'Computer Science';

    v_emp           c_cs_emps%ROWTYPE;
    v_total_emps    NUMBER := 0;
    v_total_salary  NUMBER := 0;
    v_high_earners  NUMBER := 0;
    v_low_earners   NUMBER := 0;
    v_max_sal       NUMBER := -1;
    v_highest_name  VARCHAR2(100);
BEGIN
    OPEN c_cs_emps;
    LOOP
        FETCH c_cs_emps INTO v_emp;
        EXIT WHEN c_cs_emps%NOTFOUND;

        v_total_emps := v_total_emps + 1;
        v_total_salary := v_total_salary + v_emp.salary;

        IF v_emp.salary > 75000 THEN
            v_high_earners := v_high_earners + 1;
        END IF;

        IF v_emp.salary < 65000 THEN
            v_low_earners := v_low_earners + 1;
        END IF;

        IF v_emp.salary > v_max_sal THEN
            v_max_sal := v_emp.salary;
            v_highest_name := v_emp.first_name || ' ' || v_emp.last_name;
        END IF;
    END LOOP;
    CLOSE c_cs_emps;

    DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
    DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_total_emps);
    DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TO_CHAR(v_total_salary, '9,999,999'));
    IF v_total_emps > 0 THEN
        DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' || TO_CHAR(ROUND(v_total_salary / v_total_emps, 2), '9,999,999.00'));
    ELSE
        DBMS_OUTPUT.PUT_LINE('Average Salary: RWF 0');
    END IF;
    DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high_earners);
    DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low_earners);
    DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_highest_name || ' RWF ' || TO_CHAR(v_max_sal, '9,999,999'));
    DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/

-- E3. Task: FOR Loop - Academic Performance Table
-- Name: Izere Umwali Christa | ID: 28285
-- Uses a numeric FOR loop over student IDs 1001 to 1010, fetches name, 
-- GPA, and enrollment count, applies CASE statements for performance labels and course load, 
-- and summarizes counts.
SET SERVEROUTPUT ON;

DECLARE
    v_name          VARCHAR2(100);
    v_gpa           NUMBER;
    v_enroll_count  NUMBER;
    v_perf_label    VARCHAR2(50);
    v_load_label    VARCHAR2(50);
    v_printed_count NUMBER := 0;
    
    v_summa         NUMBER := 0;
    v_magna         NUMBER := 0;
    v_cum_laude     NUMBER := 0;
    v_satisfactory  NUMBER := 0;
    v_probation     NUMBER := 0;
BEGIN
    FOR i IN 1001..1010 LOOP
        BEGIN
            SELECT first_name || ' ' || last_name, NVL(gpa, 3.0)
            INTO v_name, v_gpa
            FROM students
            WHERE student_id = i;

            SELECT COUNT(*)
            INTO v_enroll_count
            FROM enrollments
            WHERE student_id = i;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                CONTINUE;
        END;

        v_printed_count := v_printed_count + 1;

        v_perf_label := CASE 
                          WHEN v_gpa >= 3.9 THEN 'Summa Cum Laude'
                          WHEN v_gpa BETWEEN 3.7 AND 3.89 THEN 'Magna Cum Laude'
                          WHEN v_gpa BETWEEN 3.5 AND 3.69 THEN 'Cum Laude'
                          WHEN v_gpa BETWEEN 3.0 AND 3.49 THEN 'Satisfactory'
                          ELSE 'Probation'
                        END;

        IF v_gpa >= 3.9 THEN v_summa := v_summa + 1;
        ELSIF v_gpa >= 3.7 THEN v_magna := v_magna + 1;
        ELSIF v_gpa >= 3.5 THEN v_cum_laude := v_cum_laude + 1;
        ELSIF v_gpa >= 3.0 THEN v_satisfactory := v_satisfactory + 1;
        ELSE v_probation := v_probation + 1;
        END IF;

        v_load_label := CASE 
                          WHEN v_enroll_count BETWEEN 0 AND 1 THEN 'Under-enrolled'
                          WHEN v_enroll_count BETWEEN 2 AND 3 THEN 'Normal Load'
                          ELSE 'Full Load'
                        END;

        DBMS_OUTPUT.PUT_LINE('ID:' || i || ' | ' || v_name);
        DBMS_OUTPUT.PUT_LINE(' | | GPA:' || v_gpa);
        DBMS_OUTPUT.PUT_LINE(' | | ' || v_perf_label);
        DBMS_OUTPUT.PUT_LINE(' | ' || v_load_label);
        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Total Students Printed: ' || v_printed_count);
    DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa);
    DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_magna);
    DBMS_OUTPUT.PUT_LINE('Cum Laude: ' || v_cum_laude);
    DBMS_OUTPUT.PUT_LINE('Satisfactory: ' || v_satisfactory);
    DBMS_OUTPUT.PUT_LINE('Probation: ' || v_probation);
END;
/

-- SECTION F: Combined Challenge
-- ============================================================================

-- F1. Task: Employee Profile Report
-- Name: Izere Umwali Christa | ID: 28285
-- Produces a comprehensive employee profile report for employee_id 5 
-- (Tom Engineer). It combines %ROWTYPE fetching, date calculations for service years, 
-- searched conditions for service status, a CASE statement for pay grades (Grade 1: <50k, 
-- Grade 2: 50k-75k, Grade 3: 75k-100k, Grade 4: 100k-130k, Grade 5: >130k), raise 
-- recommendations based on service and salary, and a FOR loop to analyze department colleagues.
SET SERVEROUTPUT ON;

DECLARE
    v_emp_row          employees%ROWTYPE;
    v_service_years    NUMBER;
    v_service_status   VARCHAR2(50);
    v_pay_grade        NUMBER;
    v_raise_status     VARCHAR2(50);
    v_proposed_sal     NUMBER;
    
    -- Department analysis variables
    v_colleagues_count NUMBER := 0;
    v_dept_max_sal     NUMBER := -1;
    v_higher_earn_cnt  NUMBER := 0;
BEGIN
    -- Step 1: Fetch employee profile
    SELECT *
    INTO v_emp_row
    FROM employees
    WHERE employee_id = 5;

    v_service_years := ROUND(MONTHS_BETWEEN(SYSDATE, v_emp_row.hire_date) / 12, 1);

    -- Service classification
    IF v_service_years < 2 THEN
        v_service_status := 'Probationary';
    ELSIF v_service_years BETWEEN 2 AND 5 THEN
        v_service_status := 'Confirmed';
    ELSE
        v_service_status := 'Senior Staff';
    END IF;

    -- Step 2: Salary Analysis & Pay Grade (Pay Grades: 1: <50k, 2: 50k-75k, 3: 75-100k, 4: 100k-130k, 5: >130k)
    v_pay_grade := CASE 
                    WHEN v_emp_row.salary < 50000 THEN 1
                    WHEN v_emp_row.salary BETWEEN 50000 AND 74999 THEN 2
                    WHEN v_emp_row.salary BETWEEN 75000 AND 99999 THEN 3
                    WHEN v_emp_row.salary BETWEEN 100000 AND 129999 THEN 4
                    ELSE 5
                   END;

    IF v_service_years > 3 AND v_emp_row.salary < 85000 THEN
        v_raise_status := 'Raise recommended';
        v_proposed_sal := v_emp_row.salary * 1.10;
    ELSE
        v_raise_status := 'No raise due';
        v_proposed_sal := v_emp_row.salary;
    END IF;

    -- Step 3: Department Summary using a FOR loop
    FOR r_colleague IN (
        SELECT employee_id, first_name, last_name, salary 
        FROM employees 
        WHERE department = v_emp_row.department
    ) LOOP
        -- Find department maximum salary
        IF r_colleague.salary > v_dept_max_sal THEN
            v_dept_max_sal := r_colleague.salary;
        END IF;

        -- Count colleagues excluding Tom himself
        IF r_colleague.employee_id <> v_emp_row.employee_id THEN
            v_colleagues_count := v_colleagues_count + 1;
            
            -- Count colleagues earning more than Tom
            IF r_colleague.salary > v_emp_row.salary THEN
                v_higher_earn_cnt := v_higher_earn_cnt + 1;
            END IF;
        END IF;
    END LOOP;

    -- Step 4: Output Report Layout
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('          EMPLOYEE PROFILE REPORT       ');
    DBMS_OUTPUT.PUT_LINE('         AUCA Staff Records System      ');
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp_row.first_name || ' ' || v_emp_row.last_name || ' (ID: ' || v_emp_row.employee_id || ')');
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp_row.department);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp_row.job_title);
    DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(v_emp_row.hire_date, 'DD-MON-YY') || ' Years of Service: ' || v_service_years);
    DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_service_status);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp_row.salary, '999,999') || ' | Pay Grade: ' || v_pay_grade);
    DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_status);
    DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || TO_CHAR(v_proposed_sal, '999,999'));
    DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleagues_count);
    DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TO_CHAR(v_dept_max_sal, '999,999'));
    DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_higher_earn_cnt);
    DBMS_OUTPUT.PUT_LINE('========================================');
END;
/


-- SECTION G: SQL (Comparison with PL/SQL)
-- ============================================================================

-- G1. Task: Plain SQL Equivalent to Task E2 Report
-- Name: Izere Umwali Christa | ID: 28285
-- This query calculates aggregate figures for the Computer Science 
-- department in a single SQL statement, matching the metrics generated in Task E2.
SELECT 
    COUNT(*) AS total_employees,
    SUM(salary) AS total_salary_bill,
    ROUND(AVG(salary), 2) AS average_salary,
    SUM(CASE WHEN salary > 75000 THEN 1 ELSE 0 END) AS high_earners_gt_75k,
    SUM(CASE WHEN salary < 65000 THEN 1 ELSE 0 END) AS low_earners_lt_65k,
    MAX(salary) AS max_salary
FROM employees
WHERE department = 'Computer Science';
/
