-- =====================================================
-- AUCA - INSY 8311
-- ASSIGNMENT 2: PL/SQL FUNDAMENTALS
-- Student: Jarwin Worquie Monboe | ID: 26233
-- Schema: LECTURER | Database: XEPDB1
-- =====================================================

SET SERVEROUTPUT ON;

-- =====================================================
-- TASK A1(a): Department SQL Summary
-- Student: Jarwin Worquie Monboe | ID: 26233
-- Show employees, salary totals, average salary and courses.
-- LEFT JOIN keeps departments with no employees.
-- Correlated subquery counts courses for each department.
-- =====================================================

SELECT
    d.department_name,
    d.location,
    -- COUNT(e.employee_id) ignores NULLs, so departments with no employees show 0.
    COUNT(e.employee_id) AS number_of_employees,
    -- NVL replaces the NULL totals of employee-less departments with 0.
    NVL(SUM(e.salary), 0) AS total_salary_bill,
    NVL(ROUND(AVG(e.salary), 2), 0) AS average_salary,
    -- Correlated subquery counts courses separately so the join cannot multiply rows.
    (
        SELECT COUNT(*)
        FROM courses c
        WHERE c.department = d.department_name
    ) AS number_of_courses
FROM departments d
LEFT JOIN employees e
    ON e.department = d.department_name
GROUP BY d.department_name, d.location
ORDER BY total_salary_bill DESC;


-- =====================================================
-- TASK A1(b): Departments Over Budget
-- Student: Jarwin Worquie Monboe | ID: 26233
-- GROUP BY calculates each department's salary bill.
-- HAVING keeps only departments above their budget.
-- =====================================================

SELECT
    d.department_name,
    d.budget,
    SUM(e.salary) AS total_salary_bill,
    -- Amount by which the salary bill is over the budget.
    SUM(e.salary) - d.budget AS amount_over_budget
FROM departments d
JOIN employees e
    ON e.department = d.department_name
GROUP BY d.department_name, d.budget
-- HAVING filters after grouping: only departments whose salary bill exceeds budget.
HAVING SUM(e.salary) > d.budget
ORDER BY amount_over_budget DESC;


-- =====================================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: Jarwin Worquie Monboe | ID: 26233
-- Declare and initialize four different variable types.
-- =====================================================

DECLARE
    v_course_name VARCHAR2(100) := 'Database Management Systems';
    v_credits NUMBER(1) := 4;
    v_semester_start DATE := DATE '2024-09-01';
    v_heavy_course BOOLEAN;
    v_heavy_text VARCHAR2(5);
BEGIN
    -- A course with 3 or more credits counts as heavy.
    v_heavy_course := (v_credits >= 3);

    -- DBMS_OUTPUT cannot print a BOOLEAN, so convert it to text first.
    IF v_heavy_course THEN
        v_heavy_text := 'TRUE';
    ELSE
        v_heavy_text := 'FALSE';
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE(
        'Semester Start: ' || TO_CHAR(v_semester_start, 'DD-MON-RR')
    );
    DBMS_OUTPUT.PUT_LINE('Heavy Course: ' || v_heavy_text);
END;
/


-- =====================================================
-- TASK B2: SELECT INTO and %TYPE
-- Student: Jarwin Worquie Monboe | ID: 26233
-- Fetch course_id 110 using variables based on column types.
-- Print a warning when the course has 25 or fewer seats.
-- =====================================================

DECLARE
    v_course_name courses.course_name%TYPE;
    v_instructor courses.instructor%TYPE;
    v_credits courses.credits%TYPE;
    v_max_students courses.max_students%TYPE;
BEGIN
    -- SELECT INTO fetches one row; the %TYPE variables match the column datatypes.
    SELECT course_name, instructor, credits, max_students
    INTO v_course_name, v_instructor, v_credits, v_max_students
    FROM courses
    WHERE course_id = 110;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Maximum Students: ' || v_max_students);

    -- Warn when the course has 25 or fewer seats.
    IF v_max_students <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Limited seats available!');
    END IF;
END;
/


-- =====================================================
-- TASK B3: Employees %ROWTYPE
-- Student: Jarwin Worquie Monboe | ID: 26233
-- Fetch the complete employee row for employee_id 22.
-- Calculate complete years worked at the university.
-- =====================================================

DECLARE
    v_employee employees%ROWTYPE;
    -- v_employee above uses %ROWTYPE to hold one whole employees row.
    v_full_name VARCHAR2(200);
    v_years_worked NUMBER;
BEGIN
    SELECT *
    INTO v_employee
    FROM employees
    WHERE employee_id = 22;

    v_full_name := v_employee.first_name || ' ' || v_employee.last_name;

    -- MONTHS_BETWEEN / 12 gives years; TRUNC keeps only complete years.
    v_years_worked :=
        TRUNC(MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12);

    DBMS_OUTPUT.PUT_LINE('Full Name: ' || v_full_name);
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_employee.department);
    DBMS_OUTPUT.PUT_LINE('Salary: ' ||
        TO_CHAR(v_employee.salary, 'FM999,999,990'));
    DBMS_OUTPUT.PUT_LINE('Hire Year: ' ||
        EXTRACT(YEAR FROM v_employee.hire_date));
    DBMS_OUTPUT.PUT_LINE('Completed Years Worked: ' || v_years_worked);
END;
/


-- =====================================================
-- TASK C1: Employee Commission Checker
-- Student: Jarwin Worquie Monboe | ID: 26233
-- Fetch John Manager and classify his commission status.
-- Calculate salary plus potential commission.
-- =====================================================

DECLARE
    v_first_name employees.first_name%TYPE;
    v_last_name employees.last_name%TYPE;
    v_job_title employees.job_title%TYPE;
    v_salary employees.salary%TYPE;
    v_commission employees.commission_pct%TYPE;
    v_total_earnings NUMBER;
BEGIN
    SELECT first_name, last_name, job_title, salary, commission_pct
    INTO v_first_name, v_last_name, v_job_title, v_salary, v_commission
    FROM employees
    WHERE employee_id = 1;

    -- NVL treats a missing commission as 0 so the total is never NULL.
    v_total_earnings := v_salary + (v_salary * NVL(v_commission, 0));

    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_first_name || ' ' || v_last_name);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_job_title);
    DBMS_OUTPUT.PUT_LINE('Salary: ' ||
        TO_CHAR(v_salary, 'FM999,999,990'));

    -- Classify by commission status first, then by salary tier.
    IF v_commission IS NOT NULL AND v_salary > 80000 THEN
        DBMS_OUTPUT.PUT_LINE('High-value manager with commission');
    ELSIF v_commission IS NOT NULL AND v_salary <= 80000 THEN
        DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');
    ELSIF v_commission IS NULL AND v_salary > 90000 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Senior employee, consider adding a commission incentive'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Standard employee profile');
    END IF;

    DBMS_OUTPUT.PUT_LINE('Total Potential Earnings: ' ||
        TO_CHAR(v_total_earnings, 'FM999,999,990.00'));
END;
/


-- =====================================================
-- TASK C2: Course Availability Check
-- Student: Jarwin Worquie Monboe | ID: 26233
-- Fetch course_id 103 and count its enrollments.
-- IF/ELSIF classifies the course's availability.
-- =====================================================

DECLARE
    v_course_name courses.course_name%TYPE;
    v_max_students courses.max_students%TYPE;
    v_enrolled NUMBER;
    v_status VARCHAR2(60);
BEGIN
    SELECT course_name, max_students
    INTO v_course_name, v_max_students
    FROM courses
    WHERE course_id = 103;

    -- Count how many students are enrolled in course 103.
    SELECT COUNT(*)
    INTO v_enrolled
    FROM enrollments
    WHERE course_id = 103;

    -- Compare enrollment with capacity: full, over 80%, at least 50%, otherwise open.
    IF v_enrolled >= v_max_students THEN
        v_status := 'FULL, enrollment closed';
    ELSIF v_enrolled > v_max_students * 0.8 THEN
        v_status := 'Almost full, enroll soon';
    ELSIF v_enrolled >= v_max_students * 0.5 THEN
        v_status := 'Filling up, limited seats';
    ELSE
        v_status := 'Open, plenty of seats available';
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Maximum Capacity: ' || v_max_students);
    DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);
    DBMS_OUTPUT.PUT_LINE('Availability Status: ' || v_status);
END;
/


-- =====================================================
-- TASK C3: Student Age Check
-- Student: Jarwin Worquie Monboe | ID: 26233
-- Fetch Tom Clark and calculate age in whole years.
-- Use the student's own enrollment_date for the cohort note.
-- =====================================================

DECLARE
    v_first_name students.first_name%TYPE;
    v_last_name students.last_name%TYPE;
    v_date_of_birth students.date_of_birth%TYPE;
    v_enrollment_date students.enrollment_date%TYPE;
    v_age NUMBER;
BEGIN
    SELECT first_name, last_name, date_of_birth, enrollment_date
    INTO v_first_name, v_last_name, v_date_of_birth, v_enrollment_date
    FROM students
    WHERE student_id = 1020;

    -- Age in whole years, calculated from the date of birth.
    v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_date_of_birth) / 12);

    DBMS_OUTPUT.PUT_LINE('Student: ' || v_first_name || ' ' || v_last_name);
    DBMS_OUTPUT.PUT_LINE('Age: ' || v_age);

    -- Age-group classification.
    IF v_age < 18 THEN
        DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');
    ELSIF v_age <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Traditional student age');
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Mature student, eligible for the evening program'
        );
    END IF;

    -- Cohort note uses the student's own enrollment_date.
    IF EXTRACT(YEAR FROM v_enrollment_date) = 2023 THEN
        DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Joined in ' || EXTRACT(YEAR FROM v_enrollment_date)
        );
    END IF;
END;
/


-- =====================================================
-- TASK D1: Score to Grade Conversion
-- Student: Jarwin Worquie Monboe | ID: 26233
-- Fetch enrollment_id 5 and use a searched CASE.
-- Compare the computed grade with the stored grade.
-- =====================================================

DECLARE
    v_score enrollments.score%TYPE;
    v_stored_grade enrollments.grade%TYPE;
    v_computed_grade VARCHAR2(20);
BEGIN
    SELECT score, grade
    INTO v_score, v_stored_grade
    FROM enrollments
    WHERE enrollment_id = 5;

    -- Searched CASE converts the score to a letter grade; NULL means not yet graded.
    v_computed_grade :=
        CASE
            WHEN v_score IS NULL THEN 'Not yet graded'
            WHEN v_score >= 90 THEN 'A'
            WHEN v_score >= 80 THEN 'B'
            WHEN v_score >= 70 THEN 'C'
            WHEN v_score >= 60 THEN 'D'
            ELSE 'F'
        END;

    DBMS_OUTPUT.PUT_LINE('Enrollment ID: 5');
    DBMS_OUTPUT.PUT_LINE('Score: ' ||
        NVL(TO_CHAR(v_score), 'Not yet graded'));
    DBMS_OUTPUT.PUT_LINE('Calculated Grade: ' || v_computed_grade);
    DBMS_OUTPUT.PUT_LINE('Stored Grade: ' ||
        NVL(v_stored_grade, 'NULL'));

    -- Compare the computed grade with the grade stored in the table.
    IF v_computed_grade = v_stored_grade THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Grade match: NO (stored ' ||
            NVL(v_stored_grade, 'NULL') ||
            ', computed ' || v_computed_grade || ')'
        );
    END IF;
END;
/


-- =====================================================
-- TASK D2: Department Building Codes
-- Student: Jarwin Worquie Monboe | ID: 26233
-- Fetch Computer Science and use a simple CASE.
-- A second CASE expression classifies its budget.
-- =====================================================

DECLARE
    v_department departments%ROWTYPE;
    v_building_code VARCHAR2(60);
    v_budget_status VARCHAR2(30);
BEGIN
    SELECT *
    INTO v_department
    FROM departments
    WHERE department_name = 'Computer Science';

    -- Simple CASE: one expression compared with several constant values.
    v_building_code :=
        CASE v_department.department_name
            WHEN 'Computer Science' THEN 'BLD-CS | ICT Wing'
            WHEN 'Mathematics' THEN 'BLD-MT | Science Wing'
            WHEN 'Business' THEN 'BLD-BS | Commerce Wing'
            WHEN 'Engineering' THEN 'BLD-EN | Technical Wing'
            WHEN 'Psychology' THEN 'BLD-PS | Humanities Wing'
            ELSE 'BLD-GN | General Wing'
        END;

    -- Searched CASE classifies the budget by amount.
    v_budget_status :=
        CASE
            WHEN v_department.budget > 600000 THEN 'Well Funded'
            WHEN v_department.budget >= 400000 THEN 'Adequately Funded'
            ELSE 'Underfunded'
        END;

    DBMS_OUTPUT.PUT_LINE('Department: ' || v_department.department_name);
    DBMS_OUTPUT.PUT_LINE('Location: ' || v_department.location);
    DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_building_code);
    DBMS_OUTPUT.PUT_LINE('Budget: ' ||
        TO_CHAR(v_department.budget, 'FM999,999,990'));
    DBMS_OUTPUT.PUT_LINE('Budget Status: ' || v_budget_status);
END;
/


-- =====================================================
-- TASK D3: Job Title Rank
-- Student: Jarwin Worquie Monboe | ID: 26233
-- Fetch employee_id 14 and classify the job title.
-- Promotion depends on rank and salary.
-- =====================================================

DECLARE
    v_employee employees%ROWTYPE;
    v_rank NUMBER;
    v_rank_title VARCHAR2(40);
BEGIN
    SELECT *
    INTO v_employee
    FROM employees
    WHERE employee_id = 14;

    -- Searched CASE statement sets both the rank number and the rank title.
    CASE
        WHEN v_employee.job_title = 'Full Professor' THEN
            v_rank := 1;
            v_rank_title := 'Senior Academic';
        WHEN v_employee.job_title = 'Associate Professor' THEN
            v_rank := 2;
            v_rank_title := 'Mid Academic';
        WHEN v_employee.job_title = 'Assistant Professor' THEN
            v_rank := 3;
            v_rank_title := 'Junior Academic';
        WHEN v_employee.job_title LIKE '%Developer%'
          OR v_employee.job_title LIKE '%Engineer%' THEN
            v_rank := 4;
            v_rank_title := 'Technical Staff';
        WHEN v_employee.job_title LIKE '%Admin%'
          OR v_employee.job_title LIKE '%Coordinator%' THEN
            v_rank := 5;
            v_rank_title := 'Administrative Staff';
        ELSE
            v_rank := 6;
            v_rank_title := 'General Staff';
    END CASE;

    DBMS_OUTPUT.PUT_LINE('Employee: ' ||
        v_employee.first_name || ' ' || v_employee.last_name);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_employee.job_title);
    DBMS_OUTPUT.PUT_LINE('Rank: ' || v_rank);
    DBMS_OUTPUT.PUT_LINE('Rank Title: ' || v_rank_title);
    DBMS_OUTPUT.PUT_LINE('Salary: ' ||
        TO_CHAR(v_employee.salary, 'FM999,999,990'));

    -- Promotion only for senior ranks (1 and 2) earning under 100,000.
    IF v_rank <= 2 AND v_employee.salary < 100000 THEN
        DBMS_OUTPUT.PUT_LINE('Promotion eligible');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
    END IF;
END;
/


-- =====================================================
-- TASK E1: Basic LOOP - Tuition Fee Calculator
-- Student: Jarwin Worquie Monboe | ID: 26233
-- Add courses in course_id order until at least 15 credits.
-- Tuition is RWF 150,000 per credit.
-- =====================================================

DECLARE
    v_course_id courses.course_id%TYPE := 101;
    v_course_name courses.course_name%TYPE;
    v_credits courses.credits%TYPE;
    v_total_credits NUMBER := 0;
    v_total_tuition NUMBER := 0;
    v_tuition_per_credit CONSTANT NUMBER := 150000;
BEGIN
    -- Basic LOOP: add the next course on every pass until there are 15 credits.
    LOOP
        SELECT course_name, credits
        INTO v_course_name, v_credits
        FROM courses
        WHERE course_id = v_course_id;

        v_total_credits := v_total_credits + v_credits;
        v_total_tuition := v_total_tuition +
                           (v_credits * v_tuition_per_credit);

        DBMS_OUTPUT.PUT_LINE(
            'Added: ' || v_course_name || ' (' || v_credits ||
            ') | Total: ' || v_total_credits ||
            ' credits | RWF ' ||
            TO_CHAR(v_total_tuition, 'FM999,999,990')
        );

        -- Leave the loop once the credit target is reached.
        EXIT WHEN v_total_credits >= 15;

        -- Move on to the next course_id.
        v_course_id := v_course_id + 1;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('--------------------------------');
    DBMS_OUTPUT.PUT_LINE('Total Credits: ' || v_total_credits);
    DBMS_OUTPUT.PUT_LINE('Total Tuition: RWF ' ||
        TO_CHAR(v_total_tuition, 'FM999,999,990'));
    DBMS_OUTPUT.PUT_LINE('Average Cost per Credit: RWF ' ||
        TO_CHAR(v_total_tuition / v_total_credits, 'FM999,999,990.00'));
END;
/


-- =====================================================
-- TASK E2: WHILE Loop - Department Salary Report
-- Student: Jarwin Worquie Monboe | ID: 26233
-- Explicit cursor fetches Computer Science employees.
-- The WHILE loop calculates salary totals and counts.
-- =====================================================

DECLARE
    -- Explicit cursor over the Computer Science employees, ordered by employee_id.
    CURSOR c_employees IS
        SELECT employee_id, first_name, last_name, salary
        FROM employees
        WHERE department = 'Computer Science'
        ORDER BY employee_id;

    v_employee_id employees.employee_id%TYPE;
    v_first_name employees.first_name%TYPE;
    v_last_name employees.last_name%TYPE;
    v_salary employees.salary%TYPE;

    v_total_employees NUMBER := 0;
    v_total_salary NUMBER := 0;
    v_high_earners NUMBER := 0;
    v_low_earners NUMBER := 0;
    v_highest_salary employees.salary%TYPE := 0;
    v_highest_paid_name VARCHAR2(200);
BEGIN
    -- Priming FETCH before the WHILE loop so that %FOUND is set.
    OPEN c_employees;

    FETCH c_employees
    INTO v_employee_id, v_first_name, v_last_name, v_salary;

    -- Keep looping while the last FETCH returned a row.
    WHILE c_employees%FOUND LOOP
        v_total_employees := v_total_employees + 1;
        v_total_salary := v_total_salary + v_salary;

        IF v_salary > 75000 THEN
            v_high_earners := v_high_earners + 1;
        END IF;

        IF v_salary < 65000 THEN
            v_low_earners := v_low_earners + 1;
        END IF;

        -- Strictly greater, so on a tie the first employee_id stays the highest paid.
        IF v_salary > v_highest_salary THEN
            v_highest_salary := v_salary;
            v_highest_paid_name := v_first_name || ' ' || v_last_name;
        END IF;

        FETCH c_employees
        INTO v_employee_id, v_first_name, v_last_name, v_salary;
    END LOOP;

    -- Always close the cursor when done.
    CLOSE c_employees;

    DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
    DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_total_employees);
    DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' ||
        TO_CHAR(v_total_salary, 'FM999,999,990'));

    IF v_total_employees > 0 THEN
        DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' ||
            TO_CHAR(v_total_salary / v_total_employees, 'FM999,999,990.00'));
    ELSE
        DBMS_OUTPUT.PUT_LINE('Average Salary: RWF 0');
    END IF;

    DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high_earners);
    DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low_earners);
    DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_highest_paid_name ||
        ' - RWF ' || TO_CHAR(v_highest_salary, 'FM999,999,990'));
    DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/


-- =====================================================
-- TASK E3: FOR Loop - Academic Performance Table
-- Student: Jarwin Worquie Monboe | ID: 26233
-- Numeric FOR loop processes student IDs 1001 to 1010.
-- CASE expressions classify GPA and course load.
-- =====================================================

DECLARE
    v_first_name students.first_name%TYPE;
    v_last_name students.last_name%TYPE;
    v_gpa students.gpa%TYPE;
    v_enrollment_count NUMBER;

    v_performance VARCHAR2(30);
    v_course_load VARCHAR2(30);

    v_students_processed NUMBER := 0;
    v_summa NUMBER := 0;
    v_magna NUMBER := 0;
    v_cum_laude NUMBER := 0;
    v_satisfactory NUMBER := 0;
    v_probation NUMBER := 0;
BEGIN
    -- Numeric FOR loop: the loop variable is declared automatically.
    FOR student_number IN 1001..1010 LOOP
        SELECT first_name, last_name, gpa
        INTO v_first_name, v_last_name, v_gpa
        FROM students
        WHERE student_id = student_number;

        SELECT COUNT(*)
        INTO v_enrollment_count
        FROM enrollments
        WHERE student_id = student_number;

        -- Classify the GPA with a searched CASE.
        v_performance :=
            CASE
                WHEN v_gpa >= 3.9 THEN 'Summa Cum Laude'
                WHEN v_gpa >= 3.7 THEN 'Magna Cum Laude'
                WHEN v_gpa >= 3.5 THEN 'Cum Laude'
                WHEN v_gpa >= 3.0 THEN 'Satisfactory'
                ELSE 'Probation'
            END;

        -- Classify the course load from the number of enrollments.
        v_course_load :=
            CASE
                WHEN v_enrollment_count <= 1 THEN 'Under-enrolled'
                WHEN v_enrollment_count <= 3 THEN 'Normal Load'
                ELSE 'Full Load'
            END;

        DBMS_OUTPUT.PUT_LINE(
            'ID:' || student_number || ' | ' ||
            RPAD(v_first_name || ' ' || v_last_name, 15) ||
            ' | GPA:' || TO_CHAR(v_gpa, 'TM9') ||
            ' | ' || RPAD(v_performance, 18) ||
            ' | ' || v_course_load
        );

        v_students_processed := v_students_processed + 1;

        -- Increase the counter that matches this student's classification.
        CASE v_performance
            WHEN 'Summa Cum Laude' THEN
                v_summa := v_summa + 1;
            WHEN 'Magna Cum Laude' THEN
                v_magna := v_magna + 1;
            WHEN 'Cum Laude' THEN
                v_cum_laude := v_cum_laude + 1;
            WHEN 'Satisfactory' THEN
                v_satisfactory := v_satisfactory + 1;
            WHEN 'Probation' THEN
                v_probation := v_probation + 1;
        END CASE;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('--------------------------------');
    DBMS_OUTPUT.PUT_LINE('Total Students Processed: ' || v_students_processed);
    DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa);
    DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_magna);
    DBMS_OUTPUT.PUT_LINE('Cum Laude: ' || v_cum_laude);
    DBMS_OUTPUT.PUT_LINE('Satisfactory: ' || v_satisfactory);
    DBMS_OUTPUT.PUT_LINE('Probation: ' || v_probation);
END;
/


-- =====================================================
-- TASK F1: Combined Employee Profile Challenge
-- Student: Jarwin Worquie Monboe | ID: 26233
-- Fetch Tom Engineer with %ROWTYPE.
-- Pay grades are defined in the CASE expression:
-- Grade 1: below 50,000
-- Grade 2: 50,000 to below 65,000
-- Grade 3: 65,000 to below 80,000
-- Grade 4: 80,000 to below 100,000
-- Grade 5: 100,000 and above
-- A FOR loop summarizes employees in his department.
-- =====================================================

DECLARE
    v_employee employees%ROWTYPE;
    v_years_service NUMBER;
    v_service_status VARCHAR2(30);
    v_pay_grade NUMBER;
    v_raise_status VARCHAR2(40);
    v_proposed_salary NUMBER;

    v_department_colleagues NUMBER := 0;
    v_department_highest_salary employees.salary%TYPE := 0;
    v_colleagues_earning_more NUMBER := 0;
BEGIN
    -- Step 1: Fetch Tom's full employee record.
    SELECT *
    INTO v_employee
    FROM employees
    WHERE employee_id = 5;

    -- Years of service as a decimal, not truncated, for the service rules.
    v_years_service :=
        MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12;

    IF v_years_service < 2 THEN
        v_service_status := 'Probationary';
    ELSIF v_years_service <= 5 THEN
        v_service_status := 'Confirmed';
    ELSE
        v_service_status := 'Senior Staff';
    END IF;

    -- Step 2: Assign a pay grade from 1 to 5 based on salary.
    -- The salary ranges are defined in the task header comment.
    v_pay_grade :=
        CASE
            WHEN v_employee.salary < 50000 THEN 1
            WHEN v_employee.salary < 65000 THEN 2
            WHEN v_employee.salary < 80000 THEN 3
            WHEN v_employee.salary < 100000 THEN 4
            ELSE 5
        END;

    -- Raise rule: over 3 years of service and salary under 85,000 gives a 10% raise.
    IF v_years_service > 3 AND v_employee.salary < 85000 THEN
        v_raise_status := 'Raise recommended';
        v_proposed_salary := v_employee.salary * 1.10;
    ELSE
        v_raise_status := 'No raise due';
        v_proposed_salary := v_employee.salary;
    END IF;

    -- Step 3: Examine all employees in Tom's department.
    FOR colleague IN (
        SELECT employee_id, salary
        FROM employees
        WHERE department = v_employee.department
    ) LOOP
        IF colleague.employee_id <> v_employee.employee_id THEN
            v_department_colleagues := v_department_colleagues + 1;

            IF colleague.salary > v_employee.salary THEN
                v_colleagues_earning_more :=
                    v_colleagues_earning_more + 1;
            END IF;
        END IF;

        IF colleague.salary > v_department_highest_salary THEN
            v_department_highest_salary := colleague.salary;
        END IF;
    END LOOP;

    -- Step 4: Print the employee profile report.
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('       EMPLOYEE PROFILE REPORT');
    DBMS_OUTPUT.PUT_LINE('       AUCA Staff Records System');
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('Employee: ' ||
        v_employee.first_name || ' ' || v_employee.last_name ||
        ' (ID: ' || v_employee.employee_id || ')');
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_employee.department);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_employee.job_title);
    DBMS_OUTPUT.PUT_LINE('Hire Date: ' ||
        TO_CHAR(v_employee.hire_date, 'DD-MON-RR') ||
        ' | Years of Service: ' || TO_CHAR(v_years_service, 'FM990.0'));
    DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_service_status);
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' ||
        TO_CHAR(v_employee.salary, 'FM999,999,990') ||
        ' | Pay Grade: ' || v_pay_grade);
    DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_status);
    DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' ||
        TO_CHAR(v_proposed_salary, 'FM999,999,990'));
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_department_colleagues);
    DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' ||
        TO_CHAR(v_department_highest_salary, 'FM999,999,990'));
    DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' ||
        v_colleagues_earning_more);
    DBMS_OUTPUT.PUT_LINE('========================================');
END;
/


-- =====================================================
-- TASK G1: SQL Verification of E2
-- Student: Jarwin Worquie Monboe | ID: 26233
-- Plain SQL query reproduces the Computer Science report.
-- Compare these figures with the E2 WHILE loop output.
-- =====================================================

SELECT
    COUNT(*) AS total_employees,
    SUM(salary) AS total_salary_bill,
    ROUND(AVG(salary), 2) AS average_salary,
    -- Conditional aggregation counts the rows that meet each condition.
    SUM(CASE WHEN salary > 75000 THEN 1 ELSE 0 END) AS high_earners,
    SUM(CASE WHEN salary < 65000 THEN 1 ELSE 0 END) AS low_earners,
    -- Match E2's tie rule: among equal top salaries, choose the lowest employee_id.
    MAX(first_name || ' ' || last_name)
        KEEP (DENSE_RANK FIRST ORDER BY salary DESC, employee_id ASC) AS highest_paid_employee,
    MAX(salary) AS highest_salary
FROM employees
WHERE department = 'Computer Science';

-- =====================================================
-- END OF ASSIGNMENT 2
-- =====================================================