-- ===========================================
-- TASK A1(a): Department Summary
-- Student: Timee Niwe | ID: 20251SEN047
-- ===========================================
-- This query displays every department, employee
-- counts, salary totals, average salary and course count.
-- A LEFT JOIN keeps departments with no employees,
-- while a correlated subquery counts courses by department.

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

-- ===========================================
-- TASK A1(b): Departments Over Budget
-- Student: Timee Niwe | ID: 20251SEN047
-- ===========================================
-- This query groups employees by department and
-- uses HAVING to keep only departments whose
-- total salary bill is greater than their budget.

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

-- ===========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: Timee Niwe | ID: 20251SEN047
-- ===========================================
-- This block demonstrates variable declaration,
-- initialization, BOOLEAN logic and DBMS_OUTPUT.

DECLARE
    v_course_name VARCHAR2(100) := 'Database Management Systems';
    v_credits    NUMBER(1) := 4;
    v_start_date DATE := DATE '2024-09-01';
    v_heavy      BOOLEAN;

BEGIN
    -- A course with 3 or more credits is considered heavy.
    IF v_credits >= 3 THEN
        v_heavy := TRUE;
    ELSE
        v_heavy := FALSE;
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Semester Start: ' ||
                         TO_CHAR(v_start_date, 'DD-MON-RR'));

    IF v_heavy THEN
        DBMS_OUTPUT.PUT_LINE('Heavy Course: TRUE');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Heavy Course: FALSE');
    END IF;
END;
/
-- ===========================================
-- TASK B2: SELECT INTO and %TYPE
-- Student: Timee Niwe | ID: 20251SEN047
-- ===========================================
-- This block uses %TYPE variables to match the
-- corresponding COURSES column data types.
-- SELECT INTO retrieves the details of course 110.

DECLARE
    v_course_name   courses.course_name%TYPE;
    v_instructor    courses.instructor%TYPE;
    v_credits       courses.credits%TYPE;
    v_max_students  courses.max_students%TYPE;

BEGIN
    SELECT course_name,
           instructor,
           credits,
           max_students
    INTO   v_course_name,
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
-- ===========================================
-- TASK B3: %ROWTYPE and Years of Service
-- Student: Timee Niwe | ID: 20251SEN047
-- ===========================================
-- %ROWTYPE creates a record containing all columns
-- from the EMPLOYEES table.
-- The record is populated using SELECT INTO.

DECLARE
    v_employee employees%ROWTYPE;
    v_hire_year NUMBER;
    v_years_worked NUMBER;

BEGIN
    SELECT *
    INTO v_employee
    FROM employees
    WHERE employee_id = 22;

    v_hire_year := EXTRACT(YEAR FROM v_employee.hire_date);

    v_years_worked :=
        TRUNC(MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12);

    DBMS_OUTPUT.PUT_LINE('Name: ' ||
                         v_employee.first_name || ' ' ||
                         v_employee.last_name);

    DBMS_OUTPUT.PUT_LINE('Department: ' ||
                         v_employee.department);

    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' ||
                         TO_CHAR(v_employee.salary, '999,999'));

    DBMS_OUTPUT.PUT_LINE('Hire Year: ' || v_hire_year);

    DBMS_OUTPUT.PUT_LINE('Complete Years Worked: ' ||
                         v_years_worked);
END;
/

-- ===========================================
-- TASK C1: Employee Commission Checker
-- Student: Timee Niwe | ID: 20251SEN047
-- ===========================================
-- This block fetches employee 1 and uses IF/ELSIF/ELSE
-- to classify the employee according to salary and commission.

DECLARE
    v_salary employees.salary%TYPE;
    v_commission employees.commission_pct%TYPE;
    v_total_earnings NUMBER;

BEGIN
    SELECT salary, commission_pct
    INTO v_salary, v_commission
    FROM employees
    WHERE employee_id = 1;

    v_total_earnings :=
        v_salary + (v_salary * NVL(v_commission, 0));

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

    DBMS_OUTPUT.PUT_LINE(
        'Total potential earnings: RWF ' ||
        TO_CHAR(v_total_earnings, '999,999.99')
    );
END;
/
-- ===========================================
-- TASK C2: Course Availability Check
-- Student: Timee Niwe | ID: 20251SEN047
-- ===========================================
-- This block fetches course 103, counts its current
-- enrollments, and uses IF/ELSIF to determine availability.

DECLARE
    v_course_name courses.course_name%TYPE;
    v_max_students courses.max_students%TYPE;
    v_enrolled NUMBER;

BEGIN
    SELECT course_name, max_students
    INTO v_course_name, v_max_students
    FROM courses
    WHERE course_id = 103;

    SELECT COUNT(*)
    INTO v_enrolled
    FROM enrollments
    WHERE course_id = 103;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Maximum Capacity: ' || v_max_students);
    DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);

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
-- ===========================================
-- TASK C3: Student Age Check
-- Student: Timee Niwe | ID: 20251SEN047
-- ===========================================
-- This block calculates the student's age in complete
-- years and classifies the student using IF/ELSIF/ELSE.
-- A separate IF checks the enrollment year.

DECLARE
    v_first_name students.first_name%TYPE;
    v_last_name students.last_name%TYPE;
    v_date_of_birth students.date_of_birth%TYPE;
    v_enrollment_date students.enrollment_date%TYPE;
    v_age NUMBER;
    v_enrollment_year NUMBER;

BEGIN
    SELECT first_name,
           last_name,
           date_of_birth,
           enrollment_date
    INTO v_first_name,
         v_last_name,
         v_date_of_birth,
         v_enrollment_date
    FROM students
    WHERE student_id = 1020;

    v_age := TRUNC(
        MONTHS_BETWEEN(SYSDATE, v_date_of_birth) / 12
    );

    v_enrollment_year := EXTRACT(
        YEAR FROM v_enrollment_date
    );

    DBMS_OUTPUT.PUT_LINE(
        'Student: ' || v_first_name || ' ' || v_last_name
    );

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
-- ===========================================
-- TASK D1: Score to Grade Conversion
-- Student: Timee Niwe | ID: 20251SEN047
-- ===========================================
-- This block uses a searched CASE to convert the
-- enrollment score into a letter grade and compares
-- it with the grade stored in the database.

DECLARE
    v_score enrollments.score%TYPE;
    v_stored_grade enrollments.grade%TYPE;
    v_computed_grade VARCHAR2(20);

BEGIN
    SELECT score, grade
    INTO v_score, v_stored_grade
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

    DBMS_OUTPUT.PUT_LINE('Score: ' || NVL(TO_CHAR(v_score), 'NULL'));
    DBMS_OUTPUT.PUT_LINE('Stored Grade: ' || v_stored_grade);
    DBMS_OUTPUT.PUT_LINE('Computed Grade: ' || v_computed_grade);

    IF v_stored_grade = v_computed_grade THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Grade match: NO (stored ' ||
            v_stored_grade ||
            ', computed ' ||
            v_computed_grade || ')'
        );
    END IF;
END;
/
-- ===========================================
-- TASK D2: Department Building and Budget Status
-- Student: Timee Niwe | ID: 20251SEN047
-- ===========================================

DECLARE
    v_department departments%ROWTYPE;
    v_building_code VARCHAR2(50);
    v_budget_status VARCHAR2(50);
BEGIN
    SELECT *
    INTO v_department
    FROM departments
    WHERE department_name = 'Computer Science';

    v_building_code :=
        CASE v_department.department_name
            WHEN 'Computer Science' THEN 'BLD-CS | ICT Wing'
            WHEN 'Mathematics' THEN 'BLD-MT | Science Wing'
            WHEN 'Business' THEN 'BLD-BS | Commerce Wing'
            WHEN 'Engineering' THEN 'BLD-EN | Technical Wing'
            WHEN 'Psychology' THEN 'BLD-PS | Humanities Wing'
            ELSE 'BLD-GN | General Wing'
        END;

    v_budget_status :=
        CASE
            WHEN v_department.budget > 600000 THEN 'Well Funded'
            WHEN v_department.budget >= 400000 THEN 'Adequately Funded'
            ELSE 'Underfunded'
        END;

    DBMS_OUTPUT.PUT_LINE(
        'Department: ' || v_department.department_name
    );

    DBMS_OUTPUT.PUT_LINE(
        'Building: ' || v_building_code
    );

    DBMS_OUTPUT.PUT_LINE(
        'Budget: RWF ' ||
        TO_CHAR(v_department.budget, '999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Budget Status: ' || v_budget_status
    );
END;
/
-- ===========================================
-- TASK D3: Employee Rank and Promotion Check
-- Student: Timee Niwe | ID: 20251SEN047
-- ===========================================

DECLARE
    v_first_name employees.first_name%TYPE;
    v_last_name employees.last_name%TYPE;
    v_job_title employees.job_title%TYPE;
    v_salary employees.salary%TYPE;
    v_rank_number NUMBER;
    v_rank_title VARCHAR2(50);
BEGIN
    SELECT first_name,
           last_name,
           job_title,
           salary
    INTO v_first_name,
         v_last_name,
         v_job_title,
         v_salary
    FROM employees
    WHERE employee_id = 14;

    CASE
        WHEN v_job_title = 'Full Professor' THEN
            v_rank_number := 1;
            v_rank_title := 'Senior Academic';

        WHEN v_job_title = 'Associate Professor' THEN
            v_rank_number := 2;
            v_rank_title := 'Mid Academic';

        WHEN v_job_title = 'Assistant Professor' THEN
            v_rank_number := 3;
            v_rank_title := 'Junior Academic';

        WHEN v_job_title LIKE '%Developer%'
          OR v_job_title LIKE '%Engineer%' THEN
            v_rank_number := 4;
            v_rank_title := 'Technical Staff';

        WHEN v_job_title LIKE '%Admin%'
          OR v_job_title LIKE '%Coordinator%' THEN
            v_rank_number := 5;
            v_rank_title := 'Administrative Staff';

        ELSE
            v_rank_number := 6;
            v_rank_title := 'General Staff';
    END CASE;

    DBMS_OUTPUT.PUT_LINE(
        'Name: ' || v_first_name || ' ' || v_last_name
    );

    DBMS_OUTPUT.PUT_LINE(
        'Title: ' || v_job_title
    );

    DBMS_OUTPUT.PUT_LINE(
        'Rank: ' || v_rank_number || ' - ' || v_rank_title
    );

    DBMS_OUTPUT.PUT_LINE(
        'Salary: RWF ' ||
        TO_CHAR(v_salary, '999,999')
    );

    IF v_rank_number <= 2 AND v_salary < 100000 THEN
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
-- ===========================================
-- TASK E1: Basic LOOP Tuition Fee Calculator
-- Student: Timee Niwe | ID: 20251SEN047
-- ===========================================

DECLARE
    v_course_id courses.course_id%TYPE := 101;
    v_course_name courses.course_name%TYPE;
    v_credits courses.credits%TYPE;

    v_total_credits NUMBER := 0;
    v_total_tuition NUMBER := 0;

    v_tuition_per_credit CONSTANT NUMBER := 150000;
BEGIN
    LOOP
        SELECT course_name, credits
        INTO v_course_name, v_credits
        FROM courses
        WHERE course_id = v_course_id;

        v_total_credits := v_total_credits + v_credits;
        v_total_tuition :=
            v_total_tuition + (v_credits * v_tuition_per_credit);

        DBMS_OUTPUT.PUT_LINE(
            'Course ID: ' || v_course_id ||
            ' | Course: ' || v_course_name ||
            ' | Credits: ' || v_credits ||
            ' | Running Credits: ' || v_total_credits ||
            ' | Running Tuition: RWF ' ||
            TO_CHAR(v_total_tuition, '999,999,999')
        );

        EXIT WHEN v_total_credits >= 15;

        v_course_id := v_course_id + 1;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('-------------------------------------------');

    DBMS_OUTPUT.PUT_LINE(
        'Total Credits: ' || v_total_credits
    );

    DBMS_OUTPUT.PUT_LINE(
        'Total Tuition: RWF ' ||
        TO_CHAR(v_total_tuition, '999,999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Average Cost per Credit: RWF ' ||
        TO_CHAR(
            v_total_tuition / v_total_credits,
            '999,999.99'
        )
    );
END;
/

-- ===========================================
-- TASK E2: Computer Science Salary Report
-- Student: Timee Niwe | ID: 20251SEN047
-- ===========================================

DECLARE
    CURSOR c_employees IS
        SELECT employee_id,
               first_name,
               last_name,
               salary
        FROM employees
        WHERE department = 'Computer Science'
        ORDER BY employee_id;

    v_employee c_employees%ROWTYPE;

    v_total_salary NUMBER := 0;
    v_employee_count NUMBER := 0;
    v_high_earners NUMBER := 0;
    v_low_earners NUMBER := 0;

    v_highest_salary NUMBER := 0;
    v_highest_name VARCHAR2(100);

BEGIN
    OPEN c_employees;

    FETCH c_employees INTO v_employee;

    WHILE c_employees%FOUND LOOP

        v_employee_count := v_employee_count + 1;
        v_total_salary := v_total_salary + v_employee.salary;

        IF v_employee.salary > 75000 THEN
            v_high_earners := v_high_earners + 1;
        END IF;

        IF v_employee.salary < 65000 THEN
            v_low_earners := v_low_earners + 1;
        END IF;

        IF v_employee.salary > v_highest_salary THEN
            v_highest_salary := v_employee.salary;

            v_highest_name :=
                v_employee.first_name || ' ' ||
                v_employee.last_name;
        END IF;

        FETCH c_employees INTO v_employee;

    END LOOP;

    CLOSE c_employees;

    DBMS_OUTPUT.PUT_LINE('Computer Science Salary Report');
    DBMS_OUTPUT.PUT_LINE('-------------------------------------------');

    DBMS_OUTPUT.PUT_LINE(
        'Total Employees: ' || v_employee_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'Total Salary: RWF ' ||
        TO_CHAR(v_total_salary, '999,999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Average Salary: RWF ' ||
        TO_CHAR(
            v_total_salary / v_employee_count,
            '999,999.99'
        )
    );

    DBMS_OUTPUT.PUT_LINE(
        'High Earners (>75,000): ' || v_high_earners
    );

    DBMS_OUTPUT.PUT_LINE(
        'Low Earners (<65,000): ' || v_low_earners
    );

    DBMS_OUTPUT.PUT_LINE(
        'Highest Paid: ' ||
        v_highest_name ||
        ' - RWF ' ||
        TO_CHAR(v_highest_salary, '999,999')
    );
END;
/

-- ===========================================
-- TASK E3: Student Performance and Course Load
-- Student: Timee Niwe | ID: 20251SEN047
-- ===========================================

DECLARE
    v_first_name students.first_name%TYPE;
    v_last_name students.last_name%TYPE;
    v_gpa students.gpa%TYPE;
    v_enrollment_count NUMBER;

    v_performance VARCHAR2(30);
    v_course_load VARCHAR2(30);

    v_total_students NUMBER := 0;

    v_summa NUMBER := 0;
    v_magna NUMBER := 0;
    v_cum_laude NUMBER := 0;
    v_satisfactory NUMBER := 0;
    v_probation NUMBER := 0;
BEGIN
    FOR i IN 1001..1010 LOOP

        SELECT first_name,
               last_name,
               gpa
        INTO v_first_name,
             v_last_name,
             v_gpa
        FROM students
        WHERE student_id = i;

        SELECT COUNT(*)
        INTO v_enrollment_count
        FROM enrollments
        WHERE student_id = i;

        -- Performance classification
        v_performance :=
            CASE
                WHEN v_gpa >= 3.9 THEN 'Summa Cum Laude'
                WHEN v_gpa >= 3.7 THEN 'Magna Cum Laude'
                WHEN v_gpa >= 3.5 THEN 'Cum Laude'
                WHEN v_gpa >= 3.0 THEN 'Satisfactory'
                ELSE 'Probation'
            END;

        -- Course load classification
        v_course_load :=
            CASE
                WHEN v_enrollment_count <= 1 THEN 'Under-enrolled'
                WHEN v_enrollment_count <= 3 THEN 'Normal Load'
                ELSE 'Full Load'
            END;

        -- Count performance categories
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

        v_total_students := v_total_students + 1;

        DBMS_OUTPUT.PUT_LINE(
            'ID: ' || i ||
            ' | Name: ' || v_first_name || ' ' || v_last_name ||
            ' | GPA: ' || TO_CHAR(v_gpa, '0.00') ||
            ' | Courses: ' || v_enrollment_count ||
            ' | Performance: ' || v_performance ||
            ' | Load: ' || v_course_load
        );

    END LOOP;

    DBMS_OUTPUT.PUT_LINE('-------------------------------------------');
    DBMS_OUTPUT.PUT_LINE(
        'Students Printed: ' || v_total_students
    );

    DBMS_OUTPUT.PUT_LINE(
        'Summa Cum Laude: ' || v_summa
    );

    DBMS_OUTPUT.PUT_LINE(
        'Magna Cum Laude: ' || v_magna
    );

    DBMS_OUTPUT.PUT_LINE(
        'Cum Laude: ' || v_cum_laude
    );

    DBMS_OUTPUT.PUT_LINE(
        'Satisfactory: ' || v_satisfactory
    );

    DBMS_OUTPUT.PUT_LINE(
        'Probation: ' || v_probation
    );
END;
/

-- ===========================================
-- TASK F1: Employee Career and Department Report
-- Student: Timee Niwe | ID: 20251SEN047
-- ===========================================
--
-- Pay Grade Ranges Designed for This Assignment:
-- Grade 1: Salary below 60,000
-- Grade 2: 60,000 - 69,999
-- Grade 3: 70,000 - 79,999
-- Grade 4: 80,000 - 89,999
-- Grade 5: 90,000 and above
-- ===========================================

DECLARE
    v_employee employees%ROWTYPE;

    v_years_service NUMBER;
    v_service_status VARCHAR2(30);

    v_pay_grade NUMBER;

    v_raise_message VARCHAR2(100);
    v_proposed_salary NUMBER;

    v_colleague_count NUMBER := 0;
    v_highest_salary NUMBER := 0;
    v_higher_than_tom NUMBER := 0;

BEGIN
    -- Step 1: Fetch Tom's complete employee record
    SELECT *
    INTO v_employee
    FROM employees
    WHERE employee_id = 5;

    v_years_service :=
        TRUNC(
            MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12
        );

    IF v_years_service < 2 THEN
        v_service_status := 'Probationary';
    ELSIF v_years_service <= 5 THEN
        v_service_status := 'Confirmed';
    ELSE
        v_service_status := 'Senior Staff';
    END IF;


    -- Step 2: Determine pay grade
    v_pay_grade :=
        CASE
            WHEN v_employee.salary < 60000 THEN 1
            WHEN v_employee.salary < 70000 THEN 2
            WHEN v_employee.salary < 80000 THEN 3
            WHEN v_employee.salary < 90000 THEN 4
            ELSE 5
        END;


    -- Raise recommendation
    IF v_years_service > 3
       AND v_employee.salary < 85000 THEN

        v_raise_message := 'Raise recommended';
        v_proposed_salary := v_employee.salary * 1.10;

    ELSE

        v_raise_message := 'No raise due';
        v_proposed_salary := v_employee.salary;

    END IF;


    -- Step 3: Process colleagues in Tom's department
    FOR colleague IN (
        SELECT employee_id,
               salary
        FROM employees
        WHERE department = v_employee.department
    )
    LOOP

        IF colleague.employee_id <> v_employee.employee_id THEN

            v_colleague_count := v_colleague_count + 1;

            IF colleague.salary > v_highest_salary THEN
                v_highest_salary := colleague.salary;
            END IF;

            IF colleague.salary > v_employee.salary THEN
                v_higher_than_tom := v_higher_than_tom + 1;
            END IF;

        END IF;

    END LOOP;


    -- Step 4: Final Report
    DBMS_OUTPUT.PUT_LINE('Employee Career Report');
    DBMS_OUTPUT.PUT_LINE('-------------------------------------------');

    DBMS_OUTPUT.PUT_LINE(
        'Name: ' ||
        v_employee.first_name || ' ' ||
        v_employee.last_name
    );

    DBMS_OUTPUT.PUT_LINE(
        'Job Title: ' || v_employee.job_title
    );

    DBMS_OUTPUT.PUT_LINE(
        'Department: ' || v_employee.department
    );

    DBMS_OUTPUT.PUT_LINE(
        'Salary: RWF ' ||
        TO_CHAR(v_employee.salary, '999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Years of Service: ' || v_years_service
    );

    DBMS_OUTPUT.PUT_LINE(
        'Service Status: ' || v_service_status
    );

    DBMS_OUTPUT.PUT_LINE(
        'Pay Grade: ' || v_pay_grade
    );

    DBMS_OUTPUT.PUT_LINE(
        'Raise Status: ' || v_raise_message
    );

    IF v_raise_message = 'Raise recommended' THEN
        DBMS_OUTPUT.PUT_LINE(
            'Proposed Salary: RWF ' ||
            TO_CHAR(v_proposed_salary, '999,999')
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Colleagues: ' || v_colleague_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'Highest Colleague Salary: RWF ' ||
        TO_CHAR(v_highest_salary, '999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Colleagues Earning More Than Tom: ' ||
        v_higher_than_tom
    );

END;
/


-- ===========================================
-- TASK G1: Computer Science Salary Report
-- Student: Timee Niwe | ID: 20251SEN047
-- ===========================================

SELECT
    COUNT(*) AS total_employees,
    SUM(e.salary) AS total_salary,
    ROUND(AVG(e.salary), 2) AS average_salary,

    SUM(CASE
            WHEN e.salary > 75000 THEN 1
            ELSE 0
        END) AS high_earners,

    SUM(CASE
            WHEN e.salary < 65000 THEN 1
            ELSE 0
        END) AS low_earners,

    MAX(e.salary) AS highest_salary,

    MAX(
        CASE
            WHEN e.salary = (
                SELECT MAX(e2.salary)
                FROM employees e2
                WHERE e2.department = 'Computer Science'
            )
            THEN e.first_name || ' ' || e.last_name
        END
    ) AS highest_paid_name

FROM employees e
WHERE e.department = 'Computer Science';