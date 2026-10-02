 INSY 8311 : Assignment 2: 
 Student: Bintou Adam Abakar | ID: 28878

SET SERVEROUTPUT ON;


 TASK A1(a): Department Summary

SELECT
    d.department_name,
    d.location,
    COUNT(e.employee_id) AS number_of_employees,
    NVL(SUM(e.salary), 0) AS total_salary_bill,
    NVL(ROUND(AVG(e.salary), 2), 0) AS average_salary,
    (
        SELECT COUNT(*)
        FROM courses c
        WHERE c.department = d.department_name
    ) AS number_of_courses
FROM departments d
LEFT JOIN employees e
    ON e.department = d.department_name
GROUP BY
    d.department_name,
    d.location
ORDER BY total_salary_bill DESC;


-- TASK A1(b): Departments Over Budget
-- Student: Bintou Adam Abakar | ID: 28878
-- GROUP BY calculates each department's salary bill.
-- HAVING keeps only departments whose salary bill exceeds budget.

SELECT
    d.department_name,
    d.budget,
    SUM(e.salary) AS total_salary_bill,
    SUM(e.salary) - d.budget AS amount_over_budget
FROM departments d
JOIN employees e
    ON e.department = d.department_name
GROUP BY
    d.department_name,
    d.budget
HAVING SUM(e.salary) > d.budget
ORDER BY amount_over_budget DESC;


-- TASK B1: Variables and DBMS_OUTPUT
-- Student: Bintou Adam Abakar | ID: 28878
-- This block demonstrates VARCHAR2, NUMBER, DATE and BOOLEAN
-- variables. A Boolean is converted to text before printing.

DECLARE
    v_course_name VARCHAR2(100) := 'Database Management Systems';
    v_credits NUMBER(1) := 4;
    v_start_date DATE := DATE '2024-09-01';
    v_heavy_course BOOLEAN;
BEGIN
    -- Three or more credits means the course is heavy.
    IF v_credits >= 3 THEN
        v_heavy_course := TRUE;
    ELSE
        v_heavy_course := FALSE;
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE(
        'Semester Start: ' || TO_CHAR(v_start_date, 'DD-MON-YY')
    );

    -- BOOLEAN values cannot be printed directly by DBMS_OUTPUT.
    IF v_heavy_course THEN
        DBMS_OUTPUT.PUT_LINE('Heavy Course: TRUE');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Heavy Course: FALSE');
    END IF;
END;
/


-- TASK B2: SELECT INTO and %TYPE
-- Student: Bintou Adam Abakar | ID: 28878
-- %TYPE gives each variable the same data type as its column.
-- SELECT INTO retrieves the row for course_id 110.

DECLARE
    v_course_name  courses.course_name%TYPE;
    v_instructor   courses.instructor%TYPE;
    v_credits      courses.credits%TYPE;
    v_max_students courses.max_students%TYPE;
BEGIN
    SELECT
        course_name,
        instructor,
        credits,
        max_students
    INTO
        v_course_name,
        v_instructor,
        v_credits,
        v_max_students
    FROM courses
    WHERE course_id = 110;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Maximum Students: ' || v_max_students);

    IF v_max_students <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Limited seats available!');
    END IF;
END;
/


-- TASK B3: %ROWTYPE Employee Record
-- Student: Bintou Adam Abakar | ID: 28878
-- %ROWTYPE stores the complete employee row in one variable.
-- The number of complete years is calculated from the hire date.

DECLARE
    v_employee employees%ROWTYPE;
    v_years_worked NUMBER;
BEGIN
    SELECT *
    INTO v_employee
    FROM employees
    WHERE employee_id = 22;

    v_years_worked :=
        TRUNC(
            MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12
        );

    DBMS_OUTPUT.PUT_LINE('Full Name: ' || v_employee.first_name || ' ' || v_employee.last_name);
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_employee.department);
    DBMS_OUTPUT.PUT_LINE(
        'Salary: RWF ' || TO_CHAR(v_employee.salary, 'FM999,999,999.99')
    );
    DBMS_OUTPUT.PUT_LINE(
        'Hire Year: ' || EXTRACT(YEAR FROM v_employee.hire_date)
    );
    DBMS_OUTPUT.PUT_LINE(
        'Complete Years Worked: ' || v_years_worked
    );
END;
/


-- TASK C1: Employee Commission Checker
-- Student: Bintou Adam Abakar | ID: 28878
-- IF/ELSIF/ELSE selects exactly one profile message.
-- NVL treats a NULL commission as zero for total earnings.

DECLARE
    v_salary employees.salary%TYPE;
    v_commission employees.commission_pct%TYPE;
    v_total_earnings NUMBER;
BEGIN
    SELECT
        salary,
        commission_pct
    INTO
        v_salary,
        v_commission
    FROM employees
    WHERE employee_id = 1;

    IF v_commission IS NOT NULL AND v_salary > 80000 THEN
        DBMS_OUTPUT.PUT_LINE(
            'High-value manager with commission'
        );
    ELSIF v_commission IS NOT NULL AND v_salary <= 80000 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Manager with commission, standard tier'
        );
    ELSIF v_commission IS NULL AND v_salary > 90000 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Senior employee, consider adding a commission incentive'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Standard employee profile'
        );
    END IF;

    v_total_earnings :=
        v_salary + (v_salary * NVL(v_commission, 0));

    DBMS_OUTPUT.PUT_LINE(
        'Total potential earnings: RWF ' ||
        TO_CHAR(v_total_earnings, 'FM999,999,999.99')
    );
END;
/


-- TASK C2: Course Availability Check
-- Student: Bintou Adam Abakar | ID: 28878
-- The first SELECT gets the course capacity and the second
-- SELECT counts enrollments. IF/ELSIF classifies availability.

DECLARE
    v_course_name courses.course_name%TYPE;
    v_max_students courses.max_students%TYPE;
    v_enrolled NUMBER;
BEGIN
    SELECT
        course_name,
        max_students
    INTO
        v_course_name,
        v_max_students
    FROM courses
    WHERE course_id = 103;

    SELECT COUNT(*)
    INTO v_enrolled
    FROM enrollments
    WHERE course_id = 103;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE(
        'Maximum Capacity: ' || v_max_students
    );
    DBMS_OUTPUT.PUT_LINE(
        'Current Enrollment: ' || v_enrolled
    );

    IF v_enrolled < v_max_students * 0.5 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Availability: Open, plenty of seats available'
        );
    ELSIF v_enrolled <= v_max_students * 0.8 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Availability: Filling up, limited seats'
        );
    ELSIF v_enrolled < v_max_students THEN
        DBMS_OUTPUT.PUT_LINE(
            'Availability: Almost full, enroll soon'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Availability: FULL, enrollment closed'
        );
    END IF;
END;
/


-- TASK C3: Student Age Check
-- Student: Bintou Adam Abakar | ID: 28878
-- The required MONTHS_BETWEEN expression calculates whole years.
-- A separate IF checks the enrollment year.

DECLARE
    v_student_name VARCHAR2(101);
    v_date_of_birth students.date_of_birth%TYPE;
    v_enrollment_date students.enrollment_date%TYPE;
    v_age NUMBER;
    v_enrollment_year NUMBER;
BEGIN
    SELECT
        first_name || ' ' || last_name,
        date_of_birth,
        enrollment_date
    INTO
        v_student_name,
        v_date_of_birth,
        v_enrollment_date
    FROM students
    WHERE student_id = 1020;

    v_age :=
        TRUNC(
            MONTHS_BETWEEN(SYSDATE, v_date_of_birth) / 12
        );

    v_enrollment_year :=
        EXTRACT(YEAR FROM v_enrollment_date);

    DBMS_OUTPUT.PUT_LINE('Student: ' || v_student_name);
    DBMS_OUTPUT.PUT_LINE('Age: ' || v_age);

    IF v_age < 18 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Minor student, parental consent required'
        );
    ELSIF v_age <= 25 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Traditional student age'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Mature student, eligible for the evening program'
        );
    END IF;

    IF v_enrollment_year = 2023 THEN
        DBMS_OUTPUT.PUT_LINE(
            'First-year cohort (2023)'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Joined in ' || v_enrollment_year
        );
    END IF;
END;
/


-- TASK D1: Score to Grade Conversion
-- Student: Bintou Adam Abakar | ID: 28878
-- This searched CASE checks score ranges in descending order.
-- NULL stored grades are treated as "Not yet graded" for comparison.

DECLARE
    v_score enrollments.score%TYPE;
    v_stored_grade enrollments.grade%TYPE;
    v_computed_grade VARCHAR2(20);
    v_stored_grade_for_check VARCHAR2(20);
BEGIN
    SELECT
        score,
        grade
    INTO
        v_score,
        v_stored_grade
    FROM enrollments
    WHERE enrollment_id = 5;

    v_computed_grade :=
        CASE
            WHEN v_score IS NULL THEN 'Not yet graded'
            WHEN v_score >= 90 THEN 'A'
            WHEN v_score >= 80 THEN 'B'
            WHEN v_score >= 70 THEN 'C'
            WHEN v_score >= 60 THEN 'D'
            ELSE 'F'
        END;

    v_stored_grade_for_check :=
        NVL(v_stored_grade, 'Not yet graded');

    DBMS_OUTPUT.PUT_LINE(
        'Score: ' || NVL(TO_CHAR(v_score), 'NULL')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Stored Grade: ' || v_stored_grade_for_check
    );

    DBMS_OUTPUT.PUT_LINE(
        'Computed Grade: ' || v_computed_grade
    );

    IF v_stored_grade_for_check = v_computed_grade THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Grade match: NO (stored ' ||
            v_stored_grade_for_check ||
            ', computed ' ||
            v_computed_grade || ')'
        );
    END IF;
END;
/


-- TASK D2: Department Building Codes
-- Student: Bintou Adam Abakar | ID: 28878
-- A simple CASE assigns the building code from department_name.
-- A searched CASE classifies the budget status.

DECLARE
    v_department_name departments.department_name%TYPE;
    v_budget departments.budget%TYPE;
    v_building_code VARCHAR2(50);
    v_budget_status VARCHAR2(30);
BEGIN
    SELECT
        department_name,
        budget
    INTO
        v_department_name,
        v_budget
    FROM departments
    WHERE department_name = 'Computer Science';

    v_building_code :=
        CASE v_department_name
            WHEN 'Computer Science' THEN 'BLD-CS | ICT Wing'
            WHEN 'Mathematics' THEN 'BLD-MT | Science Wing'
            WHEN 'Business' THEN 'BLD-BS | Commerce Wing'
            WHEN 'Engineering' THEN 'BLD-EN | Technical Wing'
            WHEN 'Psychology' THEN 'BLD-PS | Humanities Wing'
            ELSE 'BLD-GN | General Wing'
        END;

    v_budget_status :=
        CASE
            WHEN v_budget > 600000 THEN 'Well Funded'
            WHEN v_budget >= 400000 THEN 'Adequately Funded'
            ELSE 'Underfunded'
        END;

    DBMS_OUTPUT.PUT_LINE(
        'Department: ' || v_department_name
    );
    DBMS_OUTPUT.PUT_LINE(
        'Building Code: ' || v_building_code
    );
    DBMS_OUTPUT.PUT_LINE(
        'Budget: RWF ' ||
        TO_CHAR(v_budget, 'FM999,999,999.99')
    );
    DBMS_OUTPUT.PUT_LINE(
        'Budget Status: ' || v_budget_status
    );
END;
/


-- TASK D3: Job Title Rank
-- Student: Bintou Adam Abakar | ID: 28878
-- A searched CASE assigns rank and rank title.
-- INSTR checks whether a title contains the required keywords.

DECLARE
    v_full_name VARCHAR2(101);
    v_job_title employees.job_title%TYPE;
    v_salary employees.salary%TYPE;
    v_rank NUMBER;
    v_rank_title VARCHAR2(50);
BEGIN
    SELECT
        first_name || ' ' || last_name,
        job_title,
        salary
    INTO
        v_full_name,
        v_job_title,
        v_salary
    FROM employees
    WHERE employee_id = 14;

    CASE
        WHEN v_job_title = 'Full Professor' THEN
            v_rank := 1;
            v_rank_title := 'Senior Academic';

        WHEN v_job_title = 'Associate Professor' THEN
            v_rank := 2;
            v_rank_title := 'Mid Academic';

        WHEN v_job_title = 'Assistant Professor' THEN
            v_rank := 3;
            v_rank_title := 'Junior Academic';

        WHEN INSTR(v_job_title, 'Developer') > 0
          OR INSTR(v_job_title, 'Engineer') > 0 THEN
            v_rank := 4;
            v_rank_title := 'Technical Staff';

        WHEN INSTR(v_job_title, 'Admin') > 0
          OR INSTR(v_job_title, 'Coordinator') > 0 THEN
            v_rank := 5;
            v_rank_title := 'Administrative Staff';

        ELSE
            v_rank := 6;
            v_rank_title := 'General Staff';
    END CASE;

    DBMS_OUTPUT.PUT_LINE(
        'Employee: ' || v_full_name
    );
    DBMS_OUTPUT.PUT_LINE(
        'Job Title: ' || v_job_title
    );
    DBMS_OUTPUT.PUT_LINE(
        'Rank Number: ' || v_rank
    );
    DBMS_OUTPUT.PUT_LINE(
        'Rank Title: ' || v_rank_title
    );
    DBMS_OUTPUT.PUT_LINE(
        'Salary: RWF ' ||
        TO_CHAR(v_salary, 'FM999,999,999.99')
    );

    IF v_rank <= 2 AND v_salary < 100000 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Promotion eligible'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Not eligible for promotion yet'
        );
    END IF;
END;
/


-- TASK E1: Basic LOOP - Tuition Fee Calculator
-- Student: Bintou Adam Abakar | ID: 28878
-- The basic LOOP adds courses in course_id order until the
-- total reaches 15 credits or more. Named constants make the
-- tuition rate and target visible. NO_DATA_FOUND stops cleanly
-- if a requested course_id is missing.

DECLARE
    c_tuition_per_credit CONSTANT NUMBER := 150000;
    c_target_credits CONSTANT NUMBER := 15;

    v_course_id NUMBER := 101;
    v_course_name courses.course_name%TYPE;
    v_credits courses.credits%TYPE;
    v_total_credits NUMBER := 0;
    v_total_tuition NUMBER := 0;
    v_course_cost NUMBER;
BEGIN
    LOOP
        BEGIN
            SELECT
                course_name,
                credits
            INTO
                v_course_name,
                v_credits
            FROM courses
            WHERE course_id = v_course_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                DBMS_OUTPUT.PUT_LINE(
                    'Course ID ' || v_course_id ||
                    ' was not found. Loop stopped.'
                );
                EXIT;
        END;

        v_total_credits :=
            v_total_credits + v_credits;

        v_course_cost :=
            v_credits * c_tuition_per_credit;

        v_total_tuition :=
            v_total_tuition + v_course_cost;

        DBMS_OUTPUT.PUT_LINE(
            'Added: ' || v_course_name ||
            ' (' || v_credits || ')' ||
            ' | Total: ' || v_total_credits ||
            ' credits | RWF ' ||
            TO_CHAR(v_total_tuition, 'FM999,999,999')
        );

        EXIT WHEN v_total_credits >= c_target_credits;

        v_course_id := v_course_id + 1;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        'Final Total Credits: ' || v_total_credits
    );

    DBMS_OUTPUT.PUT_LINE(
        'Final Tuition: RWF ' ||
        TO_CHAR(v_total_tuition, 'FM999,999,999')
    );

    -- Prevent division by zero if no course was found.
    IF v_total_credits > 0 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Average Cost per Credit: RWF ' ||
            TO_CHAR(
                ROUND(
                    v_total_tuition / v_total_credits,
                    2
                ),
                'FM999,999.90'
            )
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Average Cost per Credit: RWF 0.00'
        );
    END IF;
END;
/


-- TASK E2: WHILE Loop - Department Salary Report
-- Student: Bintou Adam Abakar | ID: 28878
-- The explicit cursor retrieves Computer Science employees one
-- at a time. ORDER BY salary DESC, last_name ASC, first_name ASC
-- makes ties deterministic, so the strict ">" test keeps the first
-- alphabetical name among employees tied for highest salary.

DECLARE
    CURSOR c_employees IS
        SELECT
            first_name || ' ' || last_name AS full_name,
            salary
        FROM employees
        WHERE department = 'Computer Science'
        ORDER BY salary DESC, last_name ASC, first_name ASC;

    v_name VARCHAR2(101);
    v_salary employees.salary%TYPE;

    v_total_employees NUMBER := 0;
    v_total_salary NUMBER := 0;
    v_high_earners NUMBER := 0;
    v_low_earners NUMBER := 0;
    v_highest_salary NUMBER := 0;
    v_highest_name VARCHAR2(101);
BEGIN
    OPEN c_employees;

    FETCH c_employees INTO v_name, v_salary;

    WHILE NOT c_employees%NOTFOUND LOOP
        v_total_employees :=
            v_total_employees + 1;

        v_total_salary :=
            v_total_salary + v_salary;

        IF v_salary > 75000 THEN
            v_high_earners :=
                v_high_earners + 1;
        END IF;

        IF v_salary < 65000 THEN
            v_low_earners :=
                v_low_earners + 1;
        END IF;

        IF v_salary > v_highest_salary THEN
            v_highest_salary := v_salary;
            v_highest_name := v_name;
        END IF;

        FETCH c_employees INTO v_name, v_salary;
    END LOOP;

    CLOSE c_employees;

    DBMS_OUTPUT.PUT_LINE(
        '===== Computer Science Salary Report ====='
    );

    DBMS_OUTPUT.PUT_LINE(
        'Total Employees: ' || v_total_employees
    );

    DBMS_OUTPUT.PUT_LINE(
        'Total Salary Bill: RWF ' ||
        TO_CHAR(v_total_salary, 'FM999,999,999')
    );

    IF v_total_employees > 0 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Average Salary: RWF ' ||
            TO_CHAR(
                ROUND(
                    v_total_salary / v_total_employees,
                    2
                ),
                'FM999,999.90'
            )
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Average Salary: RWF 0.00'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'High Earners (>75k): ' || v_high_earners
    );

    DBMS_OUTPUT.PUT_LINE(
        'Low Earners (<65k): ' || v_low_earners
    );

    DBMS_OUTPUT.PUT_LINE(
        'Highest Paid: ' || v_highest_name ||
        ' - RWF ' ||
        TO_CHAR(v_highest_salary, 'FM999,999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        '=========================================='
    );
END;
/


-- TASK E3: FOR Loop - Academic Performance Table
-- Student: Bintou Adam Abakar | ID: 28878
-- The numeric FOR loop processes IDs 1001 through 1010.
-- The first CASE assigns the required performance label from GPA.
-- The second CASE assigns the required course-load label.
-- Counters track the number of students in each performance group.

DECLARE
    v_full_name VARCHAR2(101);
    v_gpa students.gpa%TYPE;
    v_enrollment_count NUMBER;

    v_performance VARCHAR2(30);
    v_course_load VARCHAR2(30);

    v_students_printed NUMBER := 0;
    v_summa_count NUMBER := 0;
    v_magna_count NUMBER := 0;
    v_cum_count NUMBER := 0;
    v_satisfactory_count NUMBER := 0;
    v_probation_count NUMBER := 0;
BEGIN
    FOR v_student_id IN 1001..1010 LOOP

        SELECT
            first_name || ' ' || last_name,
            gpa
        INTO
            v_full_name,
            v_gpa
        FROM students
        WHERE student_id = v_student_id;

        SELECT COUNT(*)
        INTO v_enrollment_count
        FROM enrollments
        WHERE student_id = v_student_id;

        v_performance :=
            CASE
                WHEN v_gpa >= 3.9 THEN 'Summa Cum Laude'
                WHEN v_gpa >= 3.7 THEN 'Magna Cum Laude'
                WHEN v_gpa >= 3.5 THEN 'Cum Laude'
                WHEN v_gpa >= 3.0 THEN 'Satisfactory'
                ELSE 'Probation'
            END;

        v_course_load :=
            CASE
                WHEN v_enrollment_count <= 1 THEN 'Under-enrolled'
                WHEN v_enrollment_count <= 3 THEN 'Normal Load'
                ELSE 'Full Load'
            END;

        CASE v_performance
            WHEN 'Summa Cum Laude' THEN
                v_summa_count := v_summa_count + 1;
            WHEN 'Magna Cum Laude' THEN
                v_magna_count := v_magna_count + 1;
            WHEN 'Cum Laude' THEN
                v_cum_count := v_cum_count + 1;
            WHEN 'Satisfactory' THEN
                v_satisfactory_count :=
                    v_satisfactory_count + 1;
            ELSE
                v_probation_count :=
                    v_probation_count + 1;
        END CASE;

        v_students_printed :=
            v_students_printed + 1;

        DBMS_OUTPUT.PUT_LINE(
            'ID:' || v_student_id ||
            ' | ' || v_full_name ||
            ' | GPA:' || TO_CHAR(v_gpa, 'FM0.00') ||
            ' | ' || v_performance ||
            ' | ' || v_course_load
        );
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        'Students Printed: ' || v_students_printed
    );

    DBMS_OUTPUT.PUT_LINE(
        'Summa Cum Laude: ' || v_summa_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'Magna Cum Laude: ' || v_magna_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'Cum Laude: ' || v_cum_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'Satisfactory: ' || v_satisfactory_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'Probation: ' || v_probation_count
    );
END;
/


-- TASK F1: Combined Challenge - Employee Profile
-- Student: Bintou Adam Abakar | ID: 28878
-- Step 1 uses %ROWTYPE and the unrounded service value for logic.
-- Step 2 assigns a pay grade using the ranges stated below.
-- Step 3 uses a FOR loop over employees in Tom's department.

DECLARE
    -- Step 1: Profile
    v_employee employees%ROWTYPE;
    v_years_service NUMBER;
    v_service_status VARCHAR2(30);

    -- Step 2: Salary analysis
    v_pay_grade NUMBER;
    v_raise_status VARCHAR2(50);
    v_proposed_salary NUMBER;

    -- Step 3: Department summary
    v_colleagues NUMBER := 0;
    v_dept_highest_salary NUMBER := 0;
    v_colleagues_earning_more NUMBER := 0;
BEGIN
    -- Fetch the complete row for employee_id 5.
    SELECT *
    INTO v_employee
    FROM employees
    WHERE employee_id = 5;

    -- Keep the exact value for IF/ELSIF and raise logic.
    v_years_service :=
        MONTHS_BETWEEN(
            SYSDATE,
            v_employee.hire_date
        ) / 12;

    IF v_years_service < 2 THEN
        v_service_status := 'Probationary';
    ELSIF v_years_service <= 5 THEN
        v_service_status := 'Confirmed';
    ELSE
        v_service_status := 'Senior Staff';
    END IF;

    -- Pay grade ranges designed for this solution:
    -- Grade 1: below 60,000
    -- Grade 2: 60,000 to 74,999
    -- Grade 3: 75,000 to 89,999
    -- Grade 4: 90,000 to 109,999
    -- Grade 5: 110,000 and above
    v_pay_grade :=
        CASE
            WHEN v_employee.salary < 60000 THEN 1
            WHEN v_employee.salary < 75000 THEN 2
            WHEN v_employee.salary < 90000 THEN 3
            WHEN v_employee.salary < 110000 THEN 4
            ELSE 5
        END;

    IF v_years_service > 3
       AND v_employee.salary < 85000 THEN

        v_raise_status := 'Raise recommended';
        v_proposed_salary :=
            v_employee.salary * 1.10;
    ELSE
        -- When no raise is due, proposed salary is the current
        -- salary for reporting purposes.
        v_raise_status := 'No raise due';
        v_proposed_salary :=
            v_employee.salary;
    END IF;

    -- Process all employees in Tom's department.
    FOR r_employee IN (
        SELECT
            employee_id,
            salary
        FROM employees
        WHERE department = v_employee.department
        ORDER BY salary DESC, employee_id ASC
    )
    LOOP
        IF r_employee.employee_id <>
           v_employee.employee_id THEN

            v_colleagues :=
                v_colleagues + 1;

            IF r_employee.salary > v_employee.salary THEN
                v_colleagues_earning_more :=
                    v_colleagues_earning_more + 1;
            END IF;
        END IF;

        IF r_employee.salary > v_dept_highest_salary THEN
            v_dept_highest_salary :=
                r_employee.salary;
        END IF;
    END LOOP;

    -- Report required by the assignment.
    DBMS_OUTPUT.PUT_LINE(
        '========================================'
    );

    DBMS_OUTPUT.PUT_LINE(
        ' EMPLOYEE PROFILE REPORT'
    );

    DBMS_OUTPUT.PUT_LINE(
        ' AUCA Staff Records System'
    );

    DBMS_OUTPUT.PUT_LINE(
        '========================================'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Employee: ' || v_employee.first_name || ' ' || v_employee.last_name ||
        ' (ID: ' || v_employee.employee_id || ')'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Department: ' || v_employee.department
    );

    DBMS_OUTPUT.PUT_LINE(
        'Job Title: ' || v_employee.job_title
    );

    DBMS_OUTPUT.PUT_LINE(
        'Hire Date: ' ||
        TO_CHAR(v_employee.hire_date, 'DD-MON-YY') ||
        ' | Years of Service: ' ||
        TO_CHAR(v_years_service, 'FM990.0')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Service Status: ' || v_service_status
    );

    DBMS_OUTPUT.PUT_LINE(
        '----------------------------------------'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Salary: RWF ' ||
        TO_CHAR(v_employee.salary, 'FM999,999') ||
        ' | Pay Grade: ' || v_pay_grade
    );

    DBMS_OUTPUT.PUT_LINE(
        'Raise Status: ' || v_raise_status
    );

    DBMS_OUTPUT.PUT_LINE(
        'Proposed Salary: RWF ' ||
        TO_CHAR(v_proposed_salary, 'FM999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        '----------------------------------------'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Dept. Colleagues: ' || v_colleagues
    );

    DBMS_OUTPUT.PUT_LINE(
        'Dept. Highest Salary: RWF ' ||
        TO_CHAR(v_dept_highest_salary, 'FM999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Colleagues Earning More: ' ||
        v_colleagues_earning_more
    );

    DBMS_OUTPUT.PUT_LINE(
        '========================================'
    );
END;
/


-- TASK G1: Plain SQL Equivalent of E2
-- Student: Bintou Adam Abakar | ID: 28878
-- This plain SQL query returns the E2 figures for Computer Science.
-- The ORDER BY inside DENSE_RANK makes the highest-paid name
-- deterministic when more than one employee has the same salary.

SELECT
    COUNT(*) AS total_employees,
    NVL(SUM(salary), 0) AS total_salary_bill,
    NVL(ROUND(AVG(salary), 2), 0) AS average_salary,
    SUM(
        CASE
            WHEN salary > 75000 THEN 1
            ELSE 0
        END
    ) AS high_earners,
    SUM(
        CASE
            WHEN salary < 65000 THEN 1
            ELSE 0
        END
    ) AS low_earners,
    MAX(salary) AS highest_salary,
    MAX(first_name || ' ' || last_name) KEEP (
        DENSE_RANK FIRST
        ORDER BY salary DESC, last_name ASC, first_name ASC
    ) AS highest_paid_employee
FROM employees
WHERE department = 'Computer Science';
