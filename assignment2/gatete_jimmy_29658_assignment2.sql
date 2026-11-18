
-- TASK A1(a): Department Summary
-- Student: [gatete jimmy] | ID: [29658]

-- Show every department, location, employee count, total salary,
-- average salary and number of courses.
-- LEFT JOIN employees and use a correlated subquery for courses.
SELECT
    d.department_name,
    d.location,
    COUNT(e.employee_id) AS employee_count,
    NVL(SUM(e.salary), 0) AS total_salary_bill,
    NVL(ROUND(AVG(e.salary), 2), 0) AS average_salary,
    (
        SELECT COUNT(*)
        FROM courses c
        WHERE c.department = d.department_name
    ) AS course_count
FROM departments d
LEFT JOIN employees e
    ON e.department = d.department_name
GROUP BY
    d.department_name,
    d.location
ORDER BY total_salary_bill DESC;

-- TASK A1(b): Departments Over Budget
-- Student: [gatete jimmy] | ID: [29658]

-- Use GROUP BY and HAVING to show departments whose salary
-- bill is greater than their budget.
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


-- SECTION B

-- TASK B1: Variables and DBMS_OUTPUT
-- Student: [gatete jimmy] | ID: [29658]

-- Declare and initialize:
-- 1. VARCHAR2(100) course name
-- 2. NUMBER(1) credits between 1 and 5
-- 3. DATE initialized to DATE '2024-09-01'
-- 4. BOOLEAN based on credits
-- A course name is obtained from the COURSES table so that the
-- value is guaranteed to correspond to a course in this schema.

DECLARE
    v_course_name   VARCHAR2(100);
    v_credits       NUMBER(1);
    v_semester_start DATE := DATE '2024-09-01';
    v_heavy_course  BOOLEAN;
    v_heavy_text    VARCHAR2(5);
BEGIN
    -- Get any course name from the COURSES table.
    SELECT course_name
    INTO v_course_name
    FROM courses
    WHERE ROWNUM = 1;

    -- Give the course a credit value between 1 and 5.
    v_credits := 4;

    -- Determine whether it is a heavy course.
    IF v_credits >= 3 THEN
        v_heavy_course := TRUE;
        v_heavy_text := 'TRUE';
    ELSE
        v_heavy_course := FALSE;
        v_heavy_text := 'FALSE';
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE(
        'Semester Start: ' ||
        TO_CHAR(v_semester_start, 'DD-MON-YY')
    );
    DBMS_OUTPUT.PUT_LINE('Heavy Course: ' || v_heavy_text);
END;
/


-- TASK B2: SELECT INTO and %TYPE
-- Student: [gatete jimmy] | ID: [29658]


DECLARE
    v_course_name   courses.course_name%TYPE;
    v_instructor    courses.instructor%TYPE;
    v_credits       courses.credits%TYPE;
    v_max_students  courses.max_students%TYPE;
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
-- Student: [gatete jimmy] | ID: [29658]

DECLARE
    v_employee employees%ROWTYPE;
    v_years_worked NUMBER;
BEGIN
    SELECT *
    INTO v_employee
    FROM employees
    WHERE employee_id = 22;

    v_years_worked :=
        TRUNC(MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12);

    DBMS_OUTPUT.PUT_LINE(
        'Full Name: ' ||
        v_employee.first_name || ' ' ||
        v_employee.last_name
    );

    DBMS_OUTPUT.PUT_LINE(
        'Department: ' || v_employee.department
    );

    DBMS_OUTPUT.PUT_LINE(
        'Salary: RWF ' || TO_CHAR(v_employee.salary, '999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Hire Year: ' ||
        EXTRACT(YEAR FROM v_employee.hire_date)
    );

    DBMS_OUTPUT.PUT_LINE(
        'Complete Years Worked: ' || v_years_worked
    );
END;
/
-- TASK C1: Employee Commission Checker
-- Student: [gatete jimmy] | ID: [29658]

DECLARE
    v_salary         employees.salary%TYPE;
    v_commission_pct employees.commission_pct%TYPE;
    v_total_earnings NUMBER;
BEGIN
    SELECT
        salary,
        commission_pct
    INTO
        v_salary,
        v_commission_pct
    FROM employees
    WHERE employee_id = 1;

    IF v_commission_pct IS NOT NULL
       AND v_salary > 80000 THEN

        DBMS_OUTPUT.PUT_LINE(
            'High-value manager with commission'
        );

    ELSIF v_commission_pct IS NOT NULL
          AND v_salary <= 80000 THEN

        DBMS_OUTPUT.PUT_LINE(
            'Manager with commission, standard tier'
        );

    ELSIF v_commission_pct IS NULL
          AND v_salary > 90000 THEN

        DBMS_OUTPUT.PUT_LINE(
            'Senior employee, consider adding a commission incentive'
        );

    ELSE

        DBMS_OUTPUT.PUT_LINE(
            'Standard employee profile'
        );

    END IF;

    v_total_earnings :=
        v_salary + (v_salary * NVL(v_commission_pct, 0));

    DBMS_OUTPUT.PUT_LINE(
        'Total Potential Earnings: RWF ' ||
        TO_CHAR(v_total_earnings, '999,999.99')
    );
END;
/
-- TASK C2: Course Availability Check
-- Student: [gatete jimmy] | ID: [29658]

DECLARE
    v_course_name   courses.course_name%TYPE;
    v_max_students  courses.max_students%TYPE;
    v_enrolled      NUMBER;
    v_status        VARCHAR2(100);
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

    IF v_enrolled < v_max_students * 0.5 THEN

        v_status := 'Open, plenty of seats available';

    ELSIF v_enrolled <= v_max_students * 0.8 THEN

        v_status := 'Filling up, limited seats';

    ELSIF v_enrolled < v_max_students THEN

        v_status := 'Almost full, enroll soon';

    ELSE

        v_status := 'FULL, enrollment closed';

    END IF;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Maximum Capacity: ' || v_max_students);
    DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);
    DBMS_OUTPUT.PUT_LINE('Availability: ' || v_status);
END;
/
-- TASK C3: Student Age Check
-- Student: [gatete jimmy] | ID: [29658]
DECLARE
    v_date_of_birth   students.date_of_birth%TYPE;
    v_enrollment_date students.enrollment_date%TYPE;
    v_age             NUMBER;
    v_join_year       NUMBER;
BEGIN
    SELECT
        date_of_birth,
        enrollment_date
    INTO
        v_date_of_birth,
        v_enrollment_date
    FROM students
    WHERE student_id = 1020;

    v_age :=
        TRUNC(
            MONTHS_BETWEEN(SYSDATE, v_date_of_birth) / 12
        );

    DBMS_OUTPUT.PUT_LINE('Student: Tom Clark');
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

    v_join_year := EXTRACT(YEAR FROM v_enrollment_date);

    IF v_join_year = 2023 THEN

        DBMS_OUTPUT.PUT_LINE(
            'First-year cohort (2023)'
        );

    ELSE

        DBMS_OUTPUT.PUT_LINE(
            'Joined in ' || v_join_year
        );

    END IF;
END;
/
-- TASK D1: Score to Grade Conversion
-- Student: [gatete jimmy] | ID: [29658]
DECLARE
    v_score         enrollments.score%TYPE;
    v_stored_grade  enrollments.grade%TYPE;
    v_computed_grade VARCHAR2(20);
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

    DBMS_OUTPUT.PUT_LINE(
        'Score: ' || NVL(TO_CHAR(v_score), 'NULL')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Stored Grade: ' || NVL(v_stored_grade, 'NULL')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Computed Grade: ' || v_computed_grade
    );

    IF NVL(v_stored_grade, 'NULL') = v_computed_grade THEN

        DBMS_OUTPUT.PUT_LINE('Grade match: YES');

    ELSE

        DBMS_OUTPUT.PUT_LINE(
            'Grade match: NO (stored ' ||
            NVL(v_stored_grade, 'NULL') ||
            ', computed ' ||
            v_computed_grade || ')'
        );

    END IF;
END;
/
-- TASK D2: Department Building Codes
-- Student: [gatete jimmy] | ID: [29658]
DECLARE
    v_department departments%ROWTYPE;
    v_building_code VARCHAR2(50);
    v_budget_status VARCHAR2(50);
BEGIN
    SELECT *
    INTO v_department
    FROM departments
    WHERE department_name = 'Computer Science';

    -- Simple CASE for building code.
    v_building_code :=
        CASE v_department.department_name
            WHEN 'Computer Science' THEN 'BLD-CS | ICT Wing'
            WHEN 'Mathematics' THEN 'BLD-MT | Science Wing'
            WHEN 'Business' THEN 'BLD-BS | Commerce Wing'
            WHEN 'Engineering' THEN 'BLD-EN | Technical Wing'
            WHEN 'Psychology' THEN 'BLD-PS | Humanities Wing'
            ELSE 'BLD-GN | General Wing'
        END;

    -- CASE expression for budget status.
    v_budget_status :=
        CASE
            WHEN v_department.budget > 600000
                THEN 'Well Funded'
            WHEN v_department.budget >= 400000
                THEN 'Adequately Funded'
            ELSE 'Underfunded'
        END;

    DBMS_OUTPUT.PUT_LINE(
        'Department: ' || v_department.department_name
    );

    DBMS_OUTPUT.PUT_LINE(
        'Location: ' || v_department.location
    );

    DBMS_OUTPUT.PUT_LINE(
        'Budget: RWF ' ||
        TO_CHAR(v_department.budget, '999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Building Code: ' || v_building_code
    );

    DBMS_OUTPUT.PUT_LINE(
        'Budget Status: ' || v_budget_status
    );
END;
/
-- TASK D3: Job Title Rank
-- Student: [gatete jimmy] | ID: [29658]
DECLARE
    v_employee employees%ROWTYPE;
    v_rank NUMBER;
    v_rank_title VARCHAR2(50);
BEGIN
    SELECT *
    INTO v_employee
    FROM employees
    WHERE employee_id = 14;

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

    DBMS_OUTPUT.PUT_LINE(
        'Employee: ' ||
        v_employee.first_name || ' ' ||
        v_employee.last_name
    );

    DBMS_OUTPUT.PUT_LINE(
        'Job Title: ' || v_employee.job_title
    );

    DBMS_OUTPUT.PUT_LINE(
        'Rank Number: ' || v_rank
    );

    DBMS_OUTPUT.PUT_LINE(
        'Rank Title: ' || v_rank_title
    );

    DBMS_OUTPUT.PUT_LINE(
        'Salary: RWF ' ||
        TO_CHAR(v_employee.salary, '999,999')
    );

    IF v_rank <= 2
       AND v_employee.salary < 100000 THEN

        DBMS_OUTPUT.PUT_LINE('Promotion eligible');

    ELSE

        DBMS_OUTPUT.PUT_LINE(
            'Not eligible for promotion yet'
        );

    END IF;
END;
/
-- TASK E1: Basic LOOP - Tuition Fee Calculator
-- Student: [gatete jimmy] | ID: [29658]

-- Tuition = RWF 150,000 per credit.
-- Courses start at course_id 101 and continue until the
-- accumulated credits reach 15 or more.
DECLARE
    v_course_id      courses.course_id%TYPE := 101;
    v_course_name    courses.course_name%TYPE;
    v_credits        courses.credits%TYPE;

    v_total_credits  NUMBER := 0;
    v_total_tuition  NUMBER := 0;

    v_tuition_per_credit CONSTANT NUMBER := 150000;
BEGIN
    LOOP

        SELECT
            course_name,
            credits
        INTO
            v_course_name,
            v_credits
        FROM courses
        WHERE course_id = v_course_id;

        v_total_credits :=
            v_total_credits + v_credits;

        v_total_tuition :=
            v_total_tuition +
            (v_credits * v_tuition_per_credit);

        DBMS_OUTPUT.PUT_LINE(
            'Added: ' || v_course_name ||
            ' (' || v_credits || ')' ||
            ' | Total: ' || v_total_credits ||
            ' credits | RWF ' ||
            TO_CHAR(v_total_tuition, '999,999')
        );

        EXIT WHEN v_total_credits >= 15;

        v_course_id := v_course_id + 1;

    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        '------------------------------------------'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Final Total Credits: ' || v_total_credits
    );

    DBMS_OUTPUT.PUT_LINE(
        'Final Tuition: RWF ' ||
        TO_CHAR(v_total_tuition, '999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Average Cost Per Credit: RWF ' ||
        TO_CHAR(
            v_total_tuition / v_total_credits,
            '999,999.99'
        )
    );
END;
/
-- TASK E2: WHILE LOOP - Department Salary Report
-- Student: [gatete jimmy] | ID: [29658]
DECLARE
    CURSOR c_employees IS
        SELECT
            employee_id,
            first_name,
            last_name,
            salary
        FROM employees
        WHERE department = 'Computer Science'
        ORDER BY employee_id;

    v_employee_id employees.employee_id%TYPE;
    v_first_name  employees.first_name%TYPE;
    v_last_name   employees.last_name%TYPE;
    v_salary      employees.salary%TYPE;

    v_total_employees NUMBER := 0;
    v_total_salary    NUMBER := 0;
    v_high_earners    NUMBER := 0;
    v_low_earners     NUMBER := 0;

    v_highest_salary  NUMBER := 0;
    v_highest_name    VARCHAR2(200);

    v_cursor_open BOOLEAN := FALSE;
BEGIN
    OPEN c_employees;
    v_cursor_open := TRUE;

    FETCH c_employees
    INTO
        v_employee_id,
        v_first_name,
        v_last_name,
        v_salary;

    WHILE c_employees%FOUND LOOP

        v_total_employees :=
            v_total_employees + 1;

        v_total_salary :=
            v_total_salary + v_salary;

        IF v_salary > 75000 THENa
            v_high_earners :=
                v_high_earners + 1;
        END IF;

        IF v_salary < 65000 THEN
            v_low_earners :=
                v_low_earners + 1;
        END IF;

        IF v_salary > v_highest_salary THEN
            v_highest_salary := v_salary;

            v_highest_name :=
                v_first_name || ' ' || v_last_name;
        END IF;

        FETCH c_employees
        INTO
            v_employee_id,
            v_first_name,
            v_last_name,
            v_salary;

    END LOOP;

    CLOSE c_employees;
    v_cursor_open := FALSE;

    DBMS_OUTPUT.PUT_LINE(
        '===== Computer Science Salary Report ====='
    );

    DBMS_OUTPUT.PUT_LINE(
        'Total Employees: ' ||
        v_total_employees
    );

    DBMS_OUTPUT.PUT_LINE(
        'Total Salary Bill: RWF ' ||
        TO_CHAR(v_total_salary, '999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Average Salary: RWF ' ||
        TO_CHAR(
            v_total_salary / v_total_employees,
            '999,999.99'
        )
    );

    DBMS_OUTPUT.PUT_LINE(
        'High Earners (>75k): ' ||
        v_high_earners
    );

    DBMS_OUTPUT.PUT_LINE(
        'Low Earners (<65k): ' ||
        v_low_earners
    );

    DBMS_OUTPUT.PUT_LINE(
        'Highest Paid: ' ||
        v_highest_name ||
        ' - RWF ' ||
        TO_CHAR(v_highest_salary, '999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        '=========================================='
    );

EXCEPTION
    WHEN OTHERS THEN
        IF v_cursor_open THEN
            CLOSE c_employees;
        END IF;

        RAISE;
END;
/
-- TASK E3: FOR LOOP - Academic Performance Table
-- Student: [gatete jimmy] | ID: [29658]
DECLARE
    v_student_name  VARCHAR2(200);
    v_gpa           students.gpa%TYPE;
    v_enrollments   NUMBER;

    v_performance   VARCHAR2(50);
    v_course_load   VARCHAR2(30);

    v_students_printed NUMBER := 0;

    v_summa_count NUMBER := 0;
    v_magna_count NUMBER := 0;
    v_cum_count   NUMBER := 0;
    v_satisfactory_count NUMBER := 0;
    v_probation_count NUMBER := 0;
BEGIN

    FOR i IN 1001..1010 LOOP

        SELECT
            first_name || ' ' || last_name,
            gpa
        INTO
            v_student_name,
            v_gpa
        FROM students
        WHERE student_id = i;

        SELECT COUNT(*)
        INTO v_enrollments
        FROM enrollments
        WHERE student_id = i;

        -- Performance classification.
        v_performance :=
            CASE
                WHEN v_gpa >= 3.9 THEN
                    'Summa Cum Laude'

                WHEN v_gpa >= 3.7 THEN
                    'Magna Cum Laude'

                WHEN v_gpa >= 3.5 THEN
                    'Cum Laude'

                WHEN v_gpa >= 3.0 THEN
                    'Satisfactory'

                ELSE
                    'Probation'
            END;

        -- Course load classification.
        v_course_load :=
            CASE
                WHEN v_enrollments <= 1 THEN
                    'Under-enrolled'

                WHEN v_enrollments <= 3 THEN
                    'Normal Load'

                ELSE
                    'Full Load'
            END;

        DBMS_OUTPUT.PUT_LINE(
            'ID:' || i ||
            ' | ' || v_student_name ||
            ' | GPA:' || TO_CHAR(v_gpa, '0.0') ||
            ' | ' || v_performance ||
            ' | ' || v_course_load
        );

        v_students_printed :=
            v_students_printed + 1;

        -- Count each performance category.
        CASE v_performance
            WHEN 'Summa Cum Laude' THEN
                v_summa_count :=
                    v_summa_count + 1;

            WHEN 'Magna Cum Laude' THEN
                v_magna_count :=
                    v_magna_count + 1;

            WHEN 'Cum Laude' THEN
                v_cum_count :=
                    v_cum_count + 1;

            WHEN 'Satisfactory' THEN
                v_satisfactory_count :=
                    v_satisfactory_count + 1;

            WHEN 'Probation' THEN
                v_probation_count :=
                    v_probation_count + 1;
        END CASE;

    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        '------------------------------------------'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Students Printed: ' ||
        v_students_printed
    );

    DBMS_OUTPUT.PUT_LINE(
        'Summa Cum Laude: ' ||
        v_summa_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'Magna Cum Laude: ' ||
        v_magna_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'Cum Laude: ' ||
        v_cum_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'Satisfactory: ' ||
        v_satisfactory_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'Probation: ' ||
        v_probation_count
    );
END;
/
-- TASK F1: Combined Employee Profile Report
-- Student: [gatete jimmy] | ID: [29658]
DECLARE
    -- STEP 1: Employee profile

    v_employee employees%ROWTYPE;

    v_years_service NUMBER;
    v_service_status VARCHAR2(30);

    -- STEP 2: Salary analysis

    v_pay_grade NUMBER;
    v_raise_status VARCHAR2(50);
    v_proposed_salary NUMBER;

    -- Pay grade ranges designed for this assignment:
    -- Grade 1: salary >= 120,000
    -- Grade 2: salary 100,000 - 119,999
    -- Grade 3: salary 85,000 - 99,999
    -- Grade 4: salary 70,000 - 84,999
    -- Grade 5: salary < 70,000

    -- STEP 3: Department summary

    v_colleagues NUMBER := 0;
    v_highest_department_salary NUMBER := 0;
    v_colleagues_earning_more NUMBER := 0;

BEGIN
    -- STEP 1: Fetch Tom's full row using %ROWTYPE
    SELECT *
    INTO v_employee
    FROM employees
    WHERE employee_id = 5;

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
    -- STEP 2: Salary analysis
    v_pay_grade :=
        CASE
            WHEN v_employee.salary >= 120000 THEN 1
            WHEN v_employee.salary >= 100000 THEN 2
            WHEN v_employee.salary >= 85000 THEN 3
            WHEN v_employee.salary >= 70000 THEN 4
            ELSE 5
        END;

    IF v_years_service > 3
       AND v_employee.salary < 85000 THEN

        v_raise_status := 'Raise recommended';

        v_proposed_salary :=
            v_employee.salary * 1.10;

    ELSE

        v_raise_status := 'No raise due';

        v_proposed_salary :=
            v_employee.salary;

    END IF;
    -- STEP 3: Department summary
    FOR emp IN (
        SELECT
            employee_id,
            salary
        FROM employees
        WHERE department = v_employee.department
    )
    LOOP

        -- Exclude Tom himself.
        IF emp.employee_id <> v_employee.employee_id THEN

            v_colleagues :=
                v_colleagues + 1;

            IF emp.salary > v_employee.salary THEN
                v_colleagues_earning_more :=
                    v_colleagues_earning_more + 1;
            END IF;

        END IF;

        -- Find highest salary in the department.
        IF emp.salary > v_highest_department_salary THEN
            v_highest_department_salary :=
                emp.salary;
        END IF;

    END LOOP;
    -- STEP 4: Employee Profile Report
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
        'Employee: ' ||
        v_employee.first_name || ' ' ||
        v_employee.last_name ||
        ' (ID: ' ||
        v_employee.employee_id || ')'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Department: ' ||
        v_employee.department
    );

    DBMS_OUTPUT.PUT_LINE(
        'Job Title: ' ||
        v_employee.job_title
    );

    DBMS_OUTPUT.PUT_LINE(
        'Hire Date: ' ||
        TO_CHAR(
            v_employee.hire_date,
            'DD-MON-YY'
        ) ||
        ' | Years of Service: ' ||
        TO_CHAR(v_years_service, '0.0')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Service Status: ' ||
        v_service_status
    );

    DBMS_OUTPUT.PUT_LINE(
        '----------------------------------------'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Salary: RWF ' ||
        TO_CHAR(
            v_employee.salary,
            '999,999'
        ) ||
        ' | Pay Grade: ' ||
        v_pay_grade
    );

    DBMS_OUTPUT.PUT_LINE(
        'Raise Status: ' ||
        v_raise_status
    );

    DBMS_OUTPUT.PUT_LINE(
        'Proposed Salary: RWF ' ||
        TO_CHAR(
            v_proposed_salary,
            '999,999'
        )
    );

    DBMS_OUTPUT.PUT_LINE(
        '----------------------------------------'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Dept. Colleagues: ' ||
        v_colleagues
    );

    DBMS_OUTPUT.PUT_LINE(
        'Dept. Highest Salary: RWF ' ||
        TO_CHAR(
            v_highest_department_salary,
            '999,999'
        )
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
-- TASK G1: Computer Science Salary Report Using SQL
-- Student: [gatete jimmy] | ID: [29658]

SELECT
    COUNT(*) AS total_employees,

    SUM(salary) AS total_salary_bill,

    ROUND(AVG(salary), 2) AS average_salary,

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

    MAX(salary) AS highest_paid_salary,

    (
        SELECT first_name || ' ' || last_name
        FROM employees e2
        WHERE e2.department = 'Computer Science'
          AND e2.salary = 
              SELECT MAX(e3.salary)
              FROM employees e3
              WHERE e3.department = 'Computer Science'
          )
          AND ROWNUM = 1
     AS highest_paid_employee

FROM employees
WHERE department = 'Computer Science';