-- ===========================================
-- TASK A1(a): Department Summary
-- Student: Umwali Keza Kenia | ID: 29079
-- ===========================================

-- Select every department and its location.
-- A LEFT JOIN is used so departments with no employees
-- are still included in the result.
-- The correlated subquery counts the courses offered
-- by each department.

SELECT
    d.department_name,
    d.location,
    COUNT(e.employee_id) AS number_of_employees,
    NVL(SUM(e.salary), 0) AS total_salary_bill,
    ROUND(NVL(AVG(e.salary), 0), 2) AS average_salary,

    -- Count courses belonging to the current department.
    (
        SELECT COUNT(*)
        FROM courses c
        WHERE c.department = d.department_name
    ) AS number_of_courses

FROM departments d

-- Keep all departments, even those without employees.
LEFT JOIN employees e
    ON e.department = d.department_name

GROUP BY
    d.department_name,
    d.location

-- Show departments with the highest salary bill first.
ORDER BY total_salary_bill DESC;


-- ===========================================
-- TASK A1(b): Departments Over Budget
-- Student: Umwali Keza Kenia | ID: 29079
-- ===========================================

-- Calculate the total salary bill for each department.
-- GROUP BY groups employees by department.
-- HAVING keeps only departments whose salary bill
-- is greater than their budget.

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
HAVING SUM(e.salary) > d.budget;


-- ===========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: Umwali Keza Kenia | ID: 29079
-- ===========================================

-- Declare the variables required by the task.
DECLARE
    -- Store the name of the course.
    v_course_name VARCHAR2(100) := 'Database Management Systems';

    -- Store the number of credits.
    v_credits NUMBER(1) := 4;

    -- Store the semester start date.
    v_semester_start DATE := DATE '2024-09-01';

    -- Store whether the course has 3 or more credits.
    v_heavy_course BOOLEAN;

BEGIN
    -- A course with 3 or more credits is considered heavy.
    IF v_credits >= 3 THEN
        v_heavy_course := TRUE;
    ELSE
        v_heavy_course := FALSE;
    END IF;

    -- Print the course information.
    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);

    -- Format the date before printing it.
    DBMS_OUTPUT.PUT_LINE(
        'Semester Start: ' || TO_CHAR(v_semester_start, 'DD-MON-YY')
    );

    -- BOOLEAN cannot be printed directly.
    -- Convert it to text using IF/ELSE.
    IF v_heavy_course THEN
        DBMS_OUTPUT.PUT_LINE('Heavy Course: TRUE');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Heavy Course: FALSE');
    END IF;

END;
/



-- ===========================================
-- TASK B2: SELECT INTO and %TYPE
-- Student: Umwali Keza Kenia | ID: 29079
-- ===========================================

-- Declare variables using %TYPE so that their
-- data types match the corresponding table columns.
DECLARE
    v_course_name courses.course_name%TYPE;
    v_instructor courses.instructor%TYPE;
    v_credits courses.credits%TYPE;
    v_max_students courses.max_students%TYPE;

BEGIN
    -- Fetch the details of course_id 110
    -- using SELECT INTO.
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

    -- Display the course information.
    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Maximum Students: ' || v_max_students);

    -- Check whether the course has limited seats.
    IF v_max_students <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Limited seats available!');
    END IF;

END;
/


-- ===========================================
-- TASK B3: %ROWTYPE
-- Student: Umwali Keza Kenia | ID: 29079
-- ===========================================

-- Declare a record that can hold the complete
-- row structure of the EMPLOYEES table.
DECLARE
    v_employee employees%ROWTYPE;

    -- Variable to store the complete years of service.
    v_years_worked NUMBER;

BEGIN
    -- Fetch the complete employee record for employee_id 22.
    SELECT *
    INTO v_employee
    FROM employees
    WHERE employee_id = 22;

    -- Calculate the number of complete years
    -- the employee has worked at the university.
    v_years_worked := TRUNC(
        MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12
    );

    -- Display the employee information.
    DBMS_OUTPUT.PUT_LINE(
        'Full Name: ' || v_employee.first_name || ' ' ||
        v_employee.last_name
    );

    DBMS_OUTPUT.PUT_LINE(
        'Department: ' || v_employee.department
    );

    DBMS_OUTPUT.PUT_LINE(
        'Salary: RWF ' || TO_CHAR(v_employee.salary, '999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Hire Year: ' || EXTRACT(YEAR FROM v_employee.hire_date)
    );

    DBMS_OUTPUT.PUT_LINE(
        'Complete Years Worked: ' || v_years_worked
    );

END;
/

-- ===========================================
-- TASK C1: Employee Commission Checker
-- Student: Umwali Keza Kenia | ID: 29079
-- ===========================================

-- Declare variables using %TYPE so their data types
-- match the EMPLOYEES table columns.
DECLARE
    v_salary employees.salary%TYPE;
    v_commission_pct employees.commission_pct%TYPE;
    v_total_earnings NUMBER;
    v_message VARCHAR2(100);

BEGIN
    -- Fetch the salary and commission percentage
    -- for employee_id 1.
    SELECT salary, commission_pct
    INTO v_salary, v_commission_pct
    FROM employees
    WHERE employee_id = 1;

    -- Use IF/ELSIF/ELSE to determine the employee category.
    IF v_commission_pct IS NOT NULL AND v_salary > 80000 THEN
        v_message := 'High-value manager with commission';

    ELSIF v_commission_pct IS NOT NULL AND v_salary <= 80000 THEN
        v_message := 'Manager with commission, standard tier';

    ELSIF v_commission_pct IS NULL AND v_salary > 90000 THEN
        v_message := 'Senior employee, consider adding a commission incentive';

    ELSE
        v_message := 'Standard employee profile';
    END IF;

    -- Calculate total potential earnings.
    -- NVL changes a NULL commission to 0.
    v_total_earnings :=
        v_salary + (v_salary * NVL(v_commission_pct, 0));

    -- Display the result.
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' ||
                         TO_CHAR(v_salary, '999,999'));

    DBMS_OUTPUT.PUT_LINE('Commission: ' ||
                         NVL(TO_CHAR(v_commission_pct), 'NULL'));

    DBMS_OUTPUT.PUT_LINE('Category: ' || v_message);

    DBMS_OUTPUT.PUT_LINE('Total Potential Earnings: RWF ' ||
                         TO_CHAR(v_total_earnings, '999,999.99'));

END;
/

-- ===========================================
-- TASK C2: Course Availability Check
-- Student: Umwali Keza Kenia | ID: 29079
-- ===========================================

-- Declare variables using %TYPE so their data types
-- match the COURSES table columns.
DECLARE
    v_course_name courses.course_name%TYPE;
    v_max_students courses.max_students%TYPE;
    v_enrolled NUMBER;
    v_status VARCHAR2(100);

BEGIN
    -- Fetch the course name and maximum capacity
    -- for course_id 103.
    SELECT course_name, max_students
    INTO v_course_name, v_max_students
    FROM courses
    WHERE course_id = 103;

    -- Count the students currently enrolled in the course.
    SELECT COUNT(*)
    INTO v_enrolled
    FROM enrollments
    WHERE course_id = 103;

    -- Determine the availability using IF/ELSIF.
    IF v_enrolled < v_max_students * 0.5 THEN
        v_status := 'Open, plenty of seats available';

    ELSIF v_enrolled <= v_max_students * 0.8 THEN
        v_status := 'Filling up, limited seats';

    ELSIF v_enrolled < v_max_students THEN
        v_status := 'Almost full, enroll soon';

    ELSE
        v_status := 'FULL, enrollment closed';
    END IF;

    -- Display the course information and availability.
    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Maximum Capacity: ' || v_max_students);
    DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);
    DBMS_OUTPUT.PUT_LINE('Availability Status: ' || v_status);

END;
/

-- ===========================================
-- TASK C3: Student Age and Cohort
-- Student: Umwali Keza Kenia | ID: 29079
-- ===========================================

-- Declare variables using %TYPE so their data types
-- match the STUDENTS table columns.
DECLARE
    v_first_name students.first_name%TYPE;
    v_last_name students.last_name%TYPE;
    v_date_of_birth students.date_of_birth%TYPE;
    v_enrollment_date students.enrollment_date%TYPE;
    v_age NUMBER;
    v_category VARCHAR2(50);

BEGIN
    -- Fetch the student's information for student_id 1020.
    SELECT first_name, last_name, date_of_birth, enrollment_date
    INTO v_first_name, v_last_name, v_date_of_birth, v_enrollment_date
    FROM students
    WHERE student_id = 1020;

    -- Calculate the student's age in complete years.
    v_age := TRUNC(
        MONTHS_BETWEEN(SYSDATE, v_date_of_birth) / 12
    );

    -- Classify the student according to age.
    IF v_age < 18 THEN
        v_category := 'Minor';

    ELSIF v_age <= 25 THEN
        v_category := 'Traditional student';

    ELSE
        v_category := 'Mature student';
    END IF;

    -- Display the student's information.
    DBMS_OUTPUT.PUT_LINE(
        'Student: ' || v_first_name || ' ' || v_last_name
    );

    DBMS_OUTPUT.PUT_LINE('Age: ' || v_age);

    DBMS_OUTPUT.PUT_LINE('Category: ' || v_category);

    -- Check whether the student joined in 2023.
    IF EXTRACT(YEAR FROM v_enrollment_date) = 2023 THEN
        DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Joined in ' || EXTRACT(YEAR FROM v_enrollment_date)
        );
    END IF;

END;
/

-- ===========================================
-- TASK D1: Grade Calculation with CASE
-- Student: Umwali Keza Kenia | ID: 29079
-- ===========================================

-- Declare variables to store the enrollment score
-- and the grade already stored in the database.
DECLARE
    v_score enrollments.score%TYPE;
    v_stored_grade enrollments.grade%TYPE;
    v_computed_grade VARCHAR2(20);

BEGIN
    -- Fetch the score and stored grade for enrollment_id 5.
    SELECT score, grade
    INTO v_score, v_stored_grade
    FROM enrollments
    WHERE enrollment_id = 5;

    -- Use a searched CASE expression to calculate
    -- the grade from the student's score.
    v_computed_grade :=
        CASE
            WHEN v_score IS NULL THEN 'Not yet graded'
            WHEN v_score >= 80 THEN 'A'
            WHEN v_score >= 70 THEN 'B'
            WHEN v_score >= 60 THEN 'C'
            WHEN v_score >= 50 THEN 'D'
            ELSE 'F'
        END;

    -- Display the score and both grades.
    DBMS_OUTPUT.PUT_LINE('Score: ' || NVL(TO_CHAR(v_score), 'NULL'));

    DBMS_OUTPUT.PUT_LINE(
        'Stored Grade: ' || NVL(v_stored_grade, 'NULL')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Computed Grade: ' || v_computed_grade
    );

    -- Compare the stored grade with the computed grade.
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

-- ===========================================
-- TASK D2: Department CASE
-- Student: Umwali Keza Kenia | ID: 29079
-- ===========================================

-- Declare variables for the Computer Science department.
DECLARE
    v_department_name departments.department_name%TYPE;
    v_location departments.location%TYPE;
    v_budget departments.budget%TYPE;
    v_building_code VARCHAR2(20);
    v_budget_status VARCHAR2(50);

BEGIN
    -- Fetch the Computer Science department details.
    SELECT department_name, location, budget
    INTO v_department_name, v_location, v_budget
    FROM departments
    WHERE department_name = 'Computer Science';

    -- Use a simple CASE to assign a building code
    -- based on the department location.
    v_building_code :=
        CASE v_location
            WHEN 'Building A - Floor 3' THEN 'BLD-A'
            WHEN 'Building B - Floor 2' THEN 'BLD-B'
            WHEN 'Building C - Floor 1' THEN 'BLD-C'
            WHEN 'Building D - Floor 4' THEN 'BLD-D'
            WHEN 'Building E - Floor 2' THEN 'BLD-E'
            WHEN 'Building F - Floor 1' THEN 'BLD-F'
            ELSE 'UNKNOWN'
        END;

    -- Use a CASE expression to classify the department budget.
    v_budget_status :=
        CASE
            WHEN v_budget > 600000 THEN 'Well Funded'
            WHEN v_budget >= 400000 THEN 'Adequately Funded'
            ELSE 'Underfunded'
        END;

    -- Display the department information.
    DBMS_OUTPUT.PUT_LINE(
        'Department: ' || v_department_name
    );

    DBMS_OUTPUT.PUT_LINE(
        'Location: ' || v_location
    );

    DBMS_OUTPUT.PUT_LINE(
        'Building Code: ' || v_building_code
    );

    DBMS_OUTPUT.PUT_LINE(
        'Budget: RWF ' || TO_CHAR(v_budget, '999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Budget Status: ' || v_budget_status
    );

END;
/


-- ===========================================
-- TASK D3: Employee Rank and Promotion
-- Student: Umwali Keza Kenia | ID: 29079
-- ===========================================

-- Declare variables using %TYPE so their data types
-- match the EMPLOYEES table columns.
DECLARE
    v_first_name employees.first_name%TYPE;
    v_last_name employees.last_name%TYPE;
    v_job_title employees.job_title%TYPE;
    v_salary employees.salary%TYPE;

    v_rank NUMBER;
    v_rank_title VARCHAR2(50);
    v_promotion VARCHAR2(100);

BEGIN
    -- Fetch the employee information for employee_id 14.
    SELECT first_name, last_name, job_title, salary
    INTO v_first_name, v_last_name, v_job_title, v_salary
    FROM employees
    WHERE employee_id = 14;

    -- Assign a rank from 1 to 6 based on the employee's job title.
    -- Lower rank numbers represent higher academic positions.
    v_rank :=
        CASE v_job_title
            WHEN 'Full Professor' THEN 1
            WHEN 'Associate Professor' THEN 2
            WHEN 'Assistant Professor' THEN 3
            WHEN 'Senior Lecturer' THEN 4
            WHEN 'Lecturer' THEN 5
            ELSE 6
        END;

    -- Convert the rank into a descriptive title.
    v_rank_title :=
        CASE v_rank
            WHEN 1 THEN 'Full Professor'
            WHEN 2 THEN 'Associate Professor'
            WHEN 3 THEN 'Assistant Professor'
            WHEN 4 THEN 'Senior Lecturer'
            WHEN 5 THEN 'Lecturer'
            ELSE 'Other'
        END;

    -- Check whether the employee meets the promotion conditions.
    IF v_rank <= 2 AND v_salary < 100000 THEN
        v_promotion := 'Eligible for promotion';
    ELSE
        v_promotion := 'Not eligible for promotion';
    END IF;

    -- Display the employee information.
    DBMS_OUTPUT.PUT_LINE(
        'Employee: ' || v_first_name || ' ' || v_last_name
    );

    DBMS_OUTPUT.PUT_LINE(
        'Job Title: ' || v_job_title
    );

    DBMS_OUTPUT.PUT_LINE(
        'Rank: ' || v_rank
    );

    DBMS_OUTPUT.PUT_LINE(
        'Rank Title: ' || v_rank_title
    );

    DBMS_OUTPUT.PUT_LINE(
        'Salary: RWF ' || TO_CHAR(v_salary, '999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Promotion Status: ' || v_promotion
    );

END;
/

-- ===========================================
-- TASK E1: Basic LOOP and Course Credits
-- Student: Umwali Keza Kenia | ID: 29079
-- ===========================================

-- Tuition is RWF 150,000 per credit.
-- The loop starts with course_id 101 and continues
-- until the total number of credits reaches at least 15.
DECLARE
    v_course_id courses.course_id%TYPE := 101;
    v_course_name courses.course_name%TYPE;
    v_credits courses.credits%TYPE;

    v_total_credits NUMBER := 0;
    v_total_cost NUMBER := 0;
    v_average_cost NUMBER;

BEGIN
    LOOP
        -- Fetch the next course starting from course_id 101.
        SELECT course_name, credits
        INTO v_course_name, v_credits
        FROM courses
        WHERE course_id = v_course_id;

        -- Add the course credits to the running total.
        v_total_credits := v_total_credits + v_credits;

        -- Calculate the tuition cost for this course.
        v_total_cost := v_total_cost + (v_credits * 150000);

        -- Display the course added in this iteration.
        DBMS_OUTPUT.PUT_LINE(
            'Course ID: ' || v_course_id ||
            ' | Course: ' || v_course_name ||
            ' | Credits: ' || v_credits ||
            ' | Total Credits: ' || v_total_credits
        );

        -- Stop once the total credits reach at least 15.
        EXIT WHEN v_total_credits >= 15;

        -- Move to the next course.
        v_course_id := v_course_id + 1;
    END LOOP;

    -- Calculate the average tuition cost per credit.
    v_average_cost := v_total_cost / v_total_credits;

    -- Display the final totals.
    DBMS_OUTPUT.PUT_LINE('--------------------------------');
    DBMS_OUTPUT.PUT_LINE(
        'Final Total Credits: ' || v_total_credits
    );

    DBMS_OUTPUT.PUT_LINE(
        'Final Total Tuition: RWF ' ||
        TO_CHAR(v_total_cost, '999,999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Average Cost per Credit: RWF ' ||
        TO_CHAR(v_average_cost, '999,999.99')
    );

END;
/

SET SERVEROUTPUT ON;
-- ===========================================
-- TASK E2: WHILE Loop - Department Salary Report
-- Student: Umwali Keza Kenia | ID: 29079
-- ===========================================

DECLARE
    -- Cursor to fetch all Computer Science employees
    CURSOR employee_cursor IS
        SELECT first_name, last_name, salary
        FROM employees
        WHERE department = 'Computer Science';

    -- Variables for cursor processing
    v_first_name employees.first_name%TYPE;
    v_last_name  employees.last_name%TYPE;
    v_salary     employees.salary%TYPE;

    -- Variables for the salary calculations
    v_total_employees NUMBER := 0;
    v_total_salary    NUMBER := 0;
    v_high_earners    NUMBER := 0;
    v_low_earners     NUMBER := 0;

    -- Variables for highest-paid employee
    v_highest_salary  employees.salary%TYPE := 0;
    v_highest_name    VARCHAR2(200);

BEGIN
    -- Open the cursor
    OPEN employee_cursor;

    -- Fetch the first employee
    FETCH employee_cursor INTO v_first_name, v_last_name, v_salary;

    -- Continue while there are employees to process
    WHILE employee_cursor%FOUND LOOP

        -- Count the employee
        v_total_employees := v_total_employees + 1;

        -- Add salary to the total salary bill
        v_total_salary := v_total_salary + v_salary;

        -- Count high earners
        IF v_salary > 75000 THEN
            v_high_earners := v_high_earners + 1;
        END IF;

        -- Count low earners
        IF v_salary < 65000 THEN
            v_low_earners := v_low_earners + 1;
        END IF;

        -- Track the highest-paid employee
        IF v_salary > v_highest_salary THEN
            v_highest_salary := v_salary;
            v_highest_name := v_first_name || ' ' || v_last_name;
        END IF;

        -- Fetch the next employee
        FETCH employee_cursor INTO v_first_name, v_last_name, v_salary;

    END LOOP;

    -- Close the cursor
    CLOSE employee_cursor;

    -- Print the final report
    DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
    DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_total_employees);
    DBMS_OUTPUT.PUT_LINE(
        'Total Salary Bill: RWF ' || TO_CHAR(v_total_salary, '999,999,999')
    );
    DBMS_OUTPUT.PUT_LINE(
        'Average Salary: RWF ' ||
        TO_CHAR(v_total_salary / v_total_employees, '999,999.99')
    );
    DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high_earners);
    DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low_earners);
    DBMS_OUTPUT.PUT_LINE(
        'Highest Paid: ' || v_highest_name ||
        ' - RWF ' || TO_CHAR(v_highest_salary, '999,999')
    );
    DBMS_OUTPUT.PUT_LINE('==========================================');

END;
/

-- ===========================================
-- TASK E3: FOR Loop - Academic Performance Table
-- Student: Umwali Keza Kenia | ID: 29079
-- ===========================================

DECLARE
    -- Variables for student information
    v_first_name students.first_name%TYPE;
    v_last_name  students.last_name%TYPE;
    v_gpa        students.gpa%TYPE;

    -- Variables for enrollment and labels
    v_enrollment_count NUMBER;
    v_performance      VARCHAR2(30);
    v_course_load      VARCHAR2(20);

    -- Counters
    v_students_printed NUMBER := 0;
    v_summa            NUMBER := 0;
    v_magna             NUMBER := 0;
    v_cum_laude         NUMBER := 0;
    v_satisfactory      NUMBER := 0;
    v_probation         NUMBER := 0;

BEGIN
    -- Loop through student IDs 1001 to 1010
    FOR v_student_id IN 1001..1010 LOOP

        -- Fetch student name and GPA
        SELECT first_name, last_name, gpa
        INTO v_first_name, v_last_name, v_gpa
        FROM students
        WHERE student_id = v_student_id;

        -- Count the student's enrollments
        SELECT COUNT(*)
        INTO v_enrollment_count
        FROM enrollments
        WHERE student_id = v_student_id;

        -- Assign performance label using CASE
        v_performance :=
            CASE
                WHEN v_gpa >= 3.9 THEN 'Summa Cum Laude'
                WHEN v_gpa >= 3.7 THEN 'Magna Cum Laude'
                WHEN v_gpa >= 3.5 THEN 'Cum Laude'
                WHEN v_gpa >= 3.0 THEN 'Satisfactory'
                ELSE 'Probation'
            END;

        -- Assign course load using CASE
        v_course_load :=
            CASE
                WHEN v_enrollment_count <= 1 THEN 'Under-enrolled'
                WHEN v_enrollment_count <= 3 THEN 'Normal Load'
                ELSE 'Full Load'
            END;

        -- Count each performance category
        CASE
            WHEN v_gpa >= 3.9 THEN
                v_summa := v_summa + 1;
            WHEN v_gpa >= 3.7 THEN
                v_magna := v_magna + 1;
            WHEN v_gpa >= 3.5 THEN
                v_cum_laude := v_cum_laude + 1;
            WHEN v_gpa >= 3.0 THEN
                v_satisfactory := v_satisfactory + 1;
            ELSE
                v_probation := v_probation + 1;
        END CASE;

        -- Count students printed
        v_students_printed := v_students_printed + 1;

        -- Print student information
        DBMS_OUTPUT.PUT_LINE(
            'ID:' || v_student_id ||
            ' | ' || RPAD(v_first_name || ' ' || v_last_name, 18) ||
            ' | GPA:' || TO_CHAR(v_gpa, '0.0') ||
            ' | ' || RPAD(v_performance, 18) ||
            ' | ' || v_course_load
        );

    END LOOP;

    -- Print summary
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('===== Performance Summary =====');
    DBMS_OUTPUT.PUT_LINE('Students Printed: ' || v_students_printed);
    DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa);
    DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_magna);
    DBMS_OUTPUT.PUT_LINE('Cum Laude: ' || v_cum_laude);
    DBMS_OUTPUT.PUT_LINE('Satisfactory: ' || v_satisfactory);
    DBMS_OUTPUT.PUT_LINE('Probation: ' || v_probation);
    DBMS_OUTPUT.PUT_LINE('===============================');

END;
/

-- ===========================================
-- TASK F1: Combined Challenge - Employee Profile Report
-- Student: Umwali Keza Kenia | ID: 29079
-- ===========================================

DECLARE
    -- Step 1: Store the complete employee row
    v_employee employees%ROWTYPE;

    -- Years of service
    v_years_service NUMBER;

    -- Service status
    v_service_status VARCHAR2(30);

    -- Step 2: Salary analysis
    v_pay_grade NUMBER;
    v_raise_status VARCHAR2(30);
    v_proposed_salary NUMBER;

    -- Step 3: Department summary
    v_colleagues NUMBER := 0;
    v_highest_salary employees.salary%TYPE := 0;
    v_colleagues_more NUMBER := 0;

BEGIN

    -- ===========================================
    -- STEP 1: PROFILE
    -- Fetch the complete row for Tom Engineer
    -- ===========================================

    SELECT *
    INTO v_employee
    FROM employees
    WHERE employee_id = 5;

    -- Calculate complete years of service
    v_years_service :=
        MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12;

    -- Classify service using IF/ELSIF/ELSE
    IF v_years_service < 2 THEN
        v_service_status := 'Probationary';
    ELSIF v_years_service <= 5 THEN
        v_service_status := 'Confirmed';
    ELSE
        v_service_status := 'Senior Staff';
    END IF;


    -- ===========================================
    -- STEP 2: SALARY ANALYSIS
    -- Pay Grade ranges:
    -- Grade 1: salary >= 120,000
    -- Grade 2: salary >= 100,000
    -- Grade 3: salary >= 80,000
    -- Grade 4: salary >= 60,000
    -- Grade 5: salary below 60,000
    -- ===========================================

    v_pay_grade :=
        CASE
            WHEN v_employee.salary >= 120000 THEN 1
            WHEN v_employee.salary >= 100000 THEN 2
            WHEN v_employee.salary >= 80000 THEN 3
            WHEN v_employee.salary >= 60000 THEN 4
            ELSE 5
        END;

    -- Check whether a raise is recommended
    IF v_years_service > 3
       AND v_employee.salary < 85000 THEN

        v_raise_status := 'Raise recommended';
        v_proposed_salary := v_employee.salary * 1.10;

    ELSE

        v_raise_status := 'No raise due';
        v_proposed_salary := v_employee.salary;

    END IF;


    -- ===========================================
    -- STEP 3: DEPARTMENT SUMMARY
    -- Count colleagues, find highest salary,
    -- and count colleagues earning more than Tom.
    -- ===========================================

    FOR emp IN (
        SELECT employee_id, salary
        FROM employees
        WHERE department = v_employee.department
    )
    LOOP

        -- Exclude Tom from colleague count
        IF emp.employee_id <> v_employee.employee_id THEN
            v_colleagues := v_colleagues + 1;

            -- Count colleagues earning more than Tom
            IF emp.salary > v_employee.salary THEN
                v_colleagues_more := v_colleagues_more + 1;
            END IF;
        END IF;

        -- Find the highest salary in the department
        IF emp.salary > v_highest_salary THEN
            v_highest_salary := emp.salary;
        END IF;

    END LOOP;


    -- ===========================================
    -- STEP 4: FINAL REPORT
    -- ===========================================

    DBMS_OUTPUT.PUT_LINE('=========================================');
    DBMS_OUTPUT.PUT_LINE('EMPLOYEE PROFILE REPORT');
    DBMS_OUTPUT.PUT_LINE('AUCA Staff Records System');
    DBMS_OUTPUT.PUT_LINE('=========================================');

    DBMS_OUTPUT.PUT_LINE(
        'Employee: ' || v_employee.first_name || ' ' ||
        v_employee.last_name ||
        ' (ID: ' || v_employee.employee_id || ')'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Department: ' || v_employee.department
    );

    DBMS_OUTPUT.PUT_LINE(
        'Job Title: ' || v_employee.job_title
    );

    DBMS_OUTPUT.PUT_LINE(
        'Hire Date: ' || TO_CHAR(v_employee.hire_date, 'DD-MON-YY') ||
        ' | Years of Service: ' ||
        TO_CHAR(v_years_service, '0.0')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Service Status: ' || v_service_status
    );

    DBMS_OUTPUT.PUT_LINE('-----------------------------------------');

    DBMS_OUTPUT.PUT_LINE(
        'Salary: RWF ' ||
        TO_CHAR(v_employee.salary, '999,999') ||
        ' | Pay Grade: ' || v_pay_grade
    );

    DBMS_OUTPUT.PUT_LINE(
        'Raise Status: ' || v_raise_status
    );

    DBMS_OUTPUT.PUT_LINE(
        'Proposed Salary: RWF ' ||
        TO_CHAR(v_proposed_salary, '999,999')
    );

    DBMS_OUTPUT.PUT_LINE('-----------------------------------------');

    DBMS_OUTPUT.PUT_LINE(
        'Dept. Colleagues: ' || v_colleagues
    );

    DBMS_OUTPUT.PUT_LINE(
        'Dept. Highest Salary: RWF ' ||
        TO_CHAR(v_highest_salary, '999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Colleagues Earning More: ' || v_colleagues_more
    );

    DBMS_OUTPUT.PUT_LINE('=========================================');

END;
/

-- ===========================================
-- TASK G1: SQL Equivalent of E2 Report
-- Student: Umwali Keza Kenia | ID: 29079
-- ===========================================

SELECT
    COUNT(*) AS total_employees,
    SUM(salary) AS total_salary_bill,
    ROUND(AVG(salary), 2) AS average_salary,
    SUM(CASE WHEN salary > 75000 THEN 1 ELSE 0 END) AS high_earners,
    SUM(CASE WHEN salary < 65000 THEN 1 ELSE 0 END) AS low_earners,
    MAX(salary) AS highest_paid_salary,
    MAX(first_name || ' ' || last_name)
        KEEP (DENSE_RANK FIRST ORDER BY salary DESC) AS highest_paid_employee
FROM employees
WHERE department = 'Computer Science';