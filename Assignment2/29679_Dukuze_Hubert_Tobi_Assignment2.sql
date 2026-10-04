--A1. This question keeps the SQL from Assignment 1 active. Write the two queries below 
--as plain SQL (no PL/SQL). 
--• (a) For every department in DEPARTMENTS, show the department name, location, 
--number of employees, total salary bill, average salary (rounded to 2 decimal places) and the 
--number of courses the department offers. Match EMPLOYEES.department and 
--COURSES.department to DEPARTMENTS.department_name. Departments with no 
--employees or no courses must still appear, showing 0. Use a LEFT JOIN for the employees 
--and a correlated subquery for the course count, and order the result by total salary bill, highest 
--first.
-- ===========================================
-- TASK a1: Sql recap
-- Student: YOUR NAME | ID: YOUR ID
-- ===========================================

SELECT
    d.department_name,
    d.location,
    COUNT(e.employee_id) AS number_of_employees,
    NVL(SUM(e.salary), 0) AS total_salary_bill,
    ROUND(AVG(e.salary), 2) AS average_salary,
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


--(b) Using GROUP BY and HAVING, list only the departments whose total salary bill 
--is greater than their budget, showing department name, budget, total salary bill and the amount 
--over budget.

-- ===========================================
-- TASK A2: Sql recap
-- Student: YOUR NAME | ID: YOUR ID
-- ===========================================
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
-- Student: Dukuze Hubert Tobi | ID: 29673
-- ===========================================
SET SERVEROUTPUT ON;
DECLARE
    v_course_name VARCHAR2(100);
    v_credits NUMBER(1) := 4;
    v_semester_start DATE := DATE '2024-09-01';
    v_heavy_course BOOLEAN;
BEGIN
    -- Get the name of a course from the COURSES table.
    SELECT course_name
    INTO v_course_name
    FROM courses
    WHERE course_id = 101;

    -- Check whether the course has 3 or more credits.
    IF v_credits >= 3 THEN
        v_heavy_course := TRUE;
    ELSE
        v_heavy_course := FALSE;
    END IF;

    -- Print the results.
    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE(
        'Semester Start: ' ||
        TO_CHAR(v_semester_start, 'DD-MON-RR')
    );

    -- Convert BOOLEAN to text before printing.
    IF v_heavy_course THEN
        DBMS_OUTPUT.PUT_LINE('Heavy Course: TRUE');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Heavy Course: FALSE');
    END IF;
END;

-- ===========================================
-- TASK B2: SELECT INTO and %TYPE
-- Student: Dukuze Hubert Tobi | ID: 29673
-- ===========================================

DECLARE
    v_course_name   courses.course_name%TYPE;
    v_instructor    courses.instructor%TYPE;
    v_credits       courses.credits%TYPE;
    v_max_students  courses.max_students%TYPE;
BEGIN
    -- Fetch course 110 (Machine Learning) from the COURSES table.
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
/

-- ===========================================
-- TASK B3: %ROWTYPE and Employee Information
-- Student: Dukuze Hubert Tobi | ID: 29673
-- ===========================================

DECLARE
    v_employee employees%ROWTYPE;
    v_years_worked NUMBER;
BEGIN
    -- Fetch the complete employee record for employee 22.
    SELECT *
    INTO v_employee
    FROM employees
    WHERE employee_id = 22;

    -- Calculate the number of complete years worked.
    v_years_worked := TRUNC(
        MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12
    );

    -- Display the employee information.
    DBMS_OUTPUT.PUT_LINE(
        'Full Name: ' ||
        v_employee.first_name || ' ' || v_employee.last_name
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
-- Student: Dukuze Hubert Tobi | ID: 29673
-- ===========================================

DECLARE
    v_salary        employees.salary%TYPE;
    v_commission    employees.commission_pct%TYPE;
    v_total_earnings NUMBER;
BEGIN
    -- Fetch the salary and commission for employee 1.
    SELECT salary, commission_pct
    INTO v_salary, v_commission
    FROM employees
    WHERE employee_id = 1;

    -- Calculate total potential earnings.
    v_total_earnings := v_salary + (v_salary * NVL(v_commission, 0));

    -- Classify the employee using IF / ELSIF / ELSE.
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

    -- Display total potential earnings.
    DBMS_OUTPUT.PUT_LINE(
        'Total Potential Earnings: RWF ' ||
        TO_CHAR(v_total_earnings, '999,999')
    );
END;
/

-- ===========================================
-- TASK C2: Course Availability Check
-- Student: Dukuze Hubert Tobi | ID: 29673
-- ===========================================

DECLARE
    v_course_name    courses.course_name%TYPE;
    v_max_students   courses.max_students%TYPE;
    v_enrolled       NUMBER;
BEGIN
    -- Fetch the course name and maximum capacity.
    SELECT course_name, max_students
    INTO v_course_name, v_max_students
    FROM courses
    WHERE course_id = 103;

    -- Count students currently enrolled in course 103.
    SELECT COUNT(*)
    INTO v_enrolled
    FROM enrollments
    WHERE course_id = 103;

    -- Determine the availability status.
    IF v_enrolled < v_max_students * 0.5 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Open, plenty of seats available'
        );

    ELSIF v_enrolled <= v_max_students * 0.8 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Filling up, limited seats'
        );

    ELSIF v_enrolled < v_max_students THEN
        DBMS_OUTPUT.PUT_LINE(
            'Almost full, enroll soon'
        );

    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'FULL, enrollment closed'
        );
    END IF;

    -- Display the course information.
    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Maximum Capacity: ' || v_max_students);
    DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);
END;
/

-- ===========================================
-- TASK C3: Student Age Check
-- Student: Dukuze Hubert Tobi | ID: 29673
-- ===========================================

DECLARE
    v_student_name   VARCHAR2(200);
    v_date_of_birth  students.date_of_birth%TYPE;
    v_enrollment_date students.enrollment_date%TYPE;
    v_age            NUMBER;
BEGIN
    -- Fetch Tom Clark's information.
    SELECT first_name || ' ' || last_name,
           date_of_birth,
           enrollment_date
    INTO v_student_name,
         v_date_of_birth,
         v_enrollment_date
    FROM students
    WHERE student_id = 1020;

    -- Calculate the student's age in complete years.
    v_age := TRUNC(
        MONTHS_BETWEEN(SYSDATE, v_date_of_birth) / 12
    );

    DBMS_OUTPUT.PUT_LINE('Student: ' || v_student_name);
    DBMS_OUTPUT.PUT_LINE('Age: ' || v_age);

    -- Classify the student according to age.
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

    -- Check the student's enrollment year separately.
    IF EXTRACT(YEAR FROM v_enrollment_date) = 2023 THEN
        DBMS_OUTPUT.PUT_LINE(
            'First-year cohort (2023)'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Joined in ' || EXTRACT(YEAR FROM v_enrollment_date)
        );
    END IF;
END;
/

-- ===========================================
-- TASK D1: Score to Grade Conversion
-- Student: Dukuze Hubert Tobi | ID: 29673
-- ===========================================

DECLARE
    v_score        enrollments.score%TYPE;
    v_stored_grade enrollments.grade%TYPE;
    v_computed_grade VARCHAR2(20);
BEGIN
    -- Fetch the score and stored grade for enrollment 5.
    SELECT score, grade
    INTO v_score, v_stored_grade
    FROM enrollments
    WHERE enrollment_id = 5;

    -- Convert the score into a letter grade using a searched CASE.
    v_computed_grade :=
        CASE
            WHEN v_score IS NULL THEN 'Not yet graded'
            WHEN v_score >= 90 THEN 'A'
            WHEN v_score >= 80 THEN 'B'
            WHEN v_score >= 70 THEN 'C'
            WHEN v_score >= 60 THEN 'D'
            ELSE 'F'
        END;

    -- Display the original and calculated values.
    DBMS_OUTPUT.PUT_LINE('Score: ' || NVL(TO_CHAR(v_score), 'NULL'));
    DBMS_OUTPUT.PUT_LINE('Stored Grade: ' || v_stored_grade);
    DBMS_OUTPUT.PUT_LINE('Computed Grade: ' || v_computed_grade);

    -- Compare the stored grade with the computed grade.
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
-- TASK D2: Department Building and Funding
-- Student: Dukuze Hubert Tobi | ID: 29673
-- ===========================================

DECLARE
    v_department_name  departments.department_name%TYPE;
    v_budget           departments.budget%TYPE;
    v_building         VARCHAR2(50);
    v_funding_status   VARCHAR2(30);
BEGIN
    -- Fetch the Computer Science department.
    SELECT department_name, budget
    INTO v_department_name, v_budget
    FROM departments
    WHERE department_name = 'Computer Science';

    -- Use a simple CASE to determine the building and wing.
    v_building :=
        CASE v_department_name
            WHEN 'Computer Science' THEN 'BLD-CS | ICT Wing'
            WHEN 'Mathematics' THEN 'BLD-MT | Science Wing'
            WHEN 'Business' THEN 'BLD-BS | Commerce Wing'
            WHEN 'Engineering' THEN 'BLD-EN | Technical Wing'
            WHEN 'Psychology' THEN 'BLD-PS | Humanities Wing'
            ELSE 'BLD-GN | General Wing'
        END;

    -- Use a CASE expression to classify the department budget.
    v_funding_status :=
        CASE
            WHEN v_budget > 600000 THEN 'Well Funded'
            WHEN v_budget >= 400000 THEN 'Adequately Funded'
            ELSE 'Underfunded'
        END;

    -- Display the results.
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_department_name);
    DBMS_OUTPUT.PUT_LINE('Budget: RWF ' ||
                         TO_CHAR(v_budget, '999,999'));
    DBMS_OUTPUT.PUT_LINE('Building: ' || v_building);
    DBMS_OUTPUT.PUT_LINE('Funding Status: ' || v_funding_status);
END;
/

-- ===========================================
-- TASK D3: Employee Rank and Promotion Eligibility
-- Student: Dukuze Hubert Tobi | ID: 29673
-- ===========================================

DECLARE
    v_first_name       employees.first_name%TYPE;
    v_last_name        employees.last_name%TYPE;
    v_job_title        employees.job_title%TYPE;
    v_salary           employees.salary%TYPE;
    v_rank_number      NUMBER;
    v_rank_title       VARCHAR2(50);
BEGIN
    -- Fetch employee 14 (Nina).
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

    -- Determine the employee's rank using a searched CASE.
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

    -- Display employee information.
    DBMS_OUTPUT.PUT_LINE(
        'Employee: ' || v_first_name || ' ' || v_last_name
    );

    DBMS_OUTPUT.PUT_LINE(
        'Job Title: ' || v_job_title
    );

    DBMS_OUTPUT.PUT_LINE(
        'Rank: ' || v_rank_number || ' - ' || v_rank_title
    );

    DBMS_OUTPUT.PUT_LINE(
        'Salary: RWF ' || TO_CHAR(v_salary, '999,999')
    );

    -- Check promotion eligibility.
    IF v_rank_number <= 2 AND v_salary < 100000 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Promotion Eligible: YES'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Promotion Eligible: NO'
        );
    END IF;
END;
/

-- ===========================================
-- TASK E1: Basic LOOP - Course Tuition
-- Student: Dukuze Hubert Tobi | ID: 29673
-- ===========================================

DECLARE
    v_course_id       courses.course_id%TYPE := 101;
    v_course_name     courses.course_name%TYPE;
    v_credits         courses.credits%TYPE;
    v_tuition         NUMBER;
    v_total_credits   NUMBER := 0;
    v_total_tuition   NUMBER := 0;
    v_average_cost    NUMBER;
BEGIN
    LOOP
        -- Fetch the current course name and credits.
        SELECT course_name, credits
        INTO v_course_name, v_credits
        FROM courses
        WHERE course_id = v_course_id;

        -- Calculate tuition for the current course.
        v_tuition := v_credits * 150000;

        -- Add to the running totals.
        v_total_credits := v_total_credits + v_credits;
        v_total_tuition := v_total_tuition + v_tuition;

        -- Display the current iteration.
        DBMS_OUTPUT.PUT_LINE(
            'Course ID: ' || v_course_id ||
            ' | Course: ' || v_course_name ||
            ' | Credits: ' || v_credits ||
            ' | Tuition: RWF ' ||
            TO_CHAR(v_tuition, '999,999,999')
        );

        -- Stop when total credits reach 15 or more.
        EXIT WHEN v_total_credits >= 15;

        -- Move to the next course.
        v_course_id := v_course_id + 1;
    END LOOP;

    -- Calculate average cost per credit.
    v_average_cost := v_total_tuition / v_total_credits;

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
        TO_CHAR(v_average_cost, '999,999.99')
    );
END;
/

-- ===========================================
-- TASK E2: WHILE LOOP - Computer Science Salary Report
-- Student: Dukuze Hubert Tobi | ID: 29673
-- ===========================================

DECLARE
    -- Create a record type for employee information.
    TYPE employee_record IS RECORD (
        employee_name employees.first_name%TYPE,
        salary        employees.salary%TYPE
    );

    -- Create a collection to store Computer Science employees.
    TYPE employee_table IS TABLE OF employee_record
        INDEX BY PLS_INTEGER;

    v_employees employee_table;

    v_index              NUMBER := 1;
    v_total_employees    NUMBER := 0;
    v_total_salary       NUMBER := 0;
    v_average_salary     NUMBER;
    v_high_earners       NUMBER := 0;
    v_low_earners        NUMBER := 0;

    v_highest_salary     NUMBER := 0;
    v_highest_name       VARCHAR2(200);
BEGIN
    -- Load all Computer Science employees into the collection.
    SELECT first_name || ' ' || last_name,
           salary
    BULK COLLECT INTO v_employees
    FROM employees
    WHERE department = 'Computer Science'
    ORDER BY employee_id;

    -- Process the employees using a WHILE loop.
    WHILE v_index <= v_employees.COUNT LOOP

        -- Count employees.
        v_total_employees := v_total_employees + 1;

        -- Add salary to the total salary bill.
        v_total_salary :=
            v_total_salary + v_employees(v_index).salary;

        -- Count high earners.
        IF v_employees(v_index).salary > 75000 THEN
            v_high_earners := v_high_earners + 1;
        END IF;

        -- Count low earners.
        IF v_employees(v_index).salary < 65000 THEN
            v_low_earners := v_low_earners + 1;
        END IF;

        -- Find the highest-paid employee.
        IF v_employees(v_index).salary > v_highest_salary THEN
            v_highest_salary := v_employees(v_index).salary;
            v_highest_name := v_employees(v_index).employee_name;
        END IF;

        -- Move to the next employee.
        v_index := v_index + 1;

    END LOOP;

    -- Calculate average salary.
    v_average_salary := v_total_salary / v_total_employees;

    -- Display the required report.
    DBMS_OUTPUT.PUT_LINE(
        '===== Computer Science Salary Report ====='
    );

    DBMS_OUTPUT.PUT_LINE(
        'Total Employees: ' || v_total_employees
    );

    DBMS_OUTPUT.PUT_LINE(
        'Total Salary Bill: RWF ' ||
        TO_CHAR(v_total_salary, '999,999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Average Salary: RWF ' ||
        TO_CHAR(v_average_salary, '999,999.99')
    );

    DBMS_OUTPUT.PUT_LINE(
        'High Earners (>75k): ' || v_high_earners
    );

    DBMS_OUTPUT.PUT_LINE(
        'Low Earners (<65k): ' || v_low_earners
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
END;
/

-- ===========================================
-- TASK E3: FOR LOOP - Student Performance Report
-- Student: Dukuze Hubert Tobi | ID: 29673
-- ===========================================

DECLARE
    v_student_name       VARCHAR2(200);
    v_gpa                students.gpa%TYPE;
    v_course_load        NUMBER;

    v_performance        VARCHAR2(30);
    v_load_status        VARCHAR2(30);

    v_students_printed   NUMBER := 0;

    v_summa_count        NUMBER := 0;
    v_magna_count        NUMBER := 0;
    v_cum_laude_count    NUMBER := 0;
    v_satisfactory_count NUMBER := 0;
    v_probation_count    NUMBER := 0;
BEGIN
    -- Loop through student IDs 1001 to 1010.
    FOR v_student_id IN 1001..1010 LOOP

        -- Fetch student name and GPA.
        SELECT first_name || ' ' || last_name,
               gpa
        INTO v_student_name,
             v_gpa
        FROM students
        WHERE student_id = v_student_id;

        -- Count the student's enrolments.
        SELECT COUNT(*)
        INTO v_course_load
        FROM enrollments
        WHERE student_id = v_student_id;

        -- Determine academic performance.
        CASE
            WHEN v_gpa >= 3.9 THEN
                v_performance := 'Summa Cum Laude';
                v_summa_count := v_summa_count + 1;

            WHEN v_gpa >= 3.7 THEN
                v_performance := 'Magna Cum Laude';
                v_magna_count := v_magna_count + 1;

            WHEN v_gpa >= 3.5 THEN
                v_performance := 'Cum Laude';
                v_cum_laude_count := v_cum_laude_count + 1;

            WHEN v_gpa >= 3.0 THEN
                v_performance := 'Satisfactory';
                v_satisfactory_count := v_satisfactory_count + 1;

            ELSE
                v_performance := 'Probation';
                v_probation_count := v_probation_count + 1;
        END CASE;

        -- Determine course load.
        CASE
            WHEN v_course_load <= 1 THEN
                v_load_status := 'Under-enrolled';

            WHEN v_course_load <= 3 THEN
                v_load_status := 'Normal Load';

            ELSE
                v_load_status := 'Full Load';
        END CASE;

        -- Display the student information.
        DBMS_OUTPUT.PUT_LINE(
            'ID: ' || v_student_id ||
            ' | Student: ' || v_student_name ||
            ' | GPA: ' || TO_CHAR(v_gpa, '0.00') ||
            ' | Enrollments: ' || v_course_load ||
            ' | Performance: ' || v_performance ||
            ' | Course Load: ' || v_load_status
        );

        v_students_printed := v_students_printed + 1;

    END LOOP;

    -- Display summary.
    DBMS_OUTPUT.PUT_LINE('-------------------------------------------');
    DBMS_OUTPUT.PUT_LINE(
        'Number of Students Printed: ' || v_students_printed
    );

    DBMS_OUTPUT.PUT_LINE(
        'Summa Cum Laude: ' || v_summa_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'Magna Cum Laude: ' || v_magna_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'Cum Laude: ' || v_cum_laude_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'Satisfactory: ' || v_satisfactory_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'Probation: ' || v_probation_count
    );
END;
/

-- ===========================================
-- TASK F1: Combined Employee Profile Challenge
-- Student: Dukuze Hubert Tobi | ID: 29673
-- ===========================================

DECLARE
    -- Store all information about Tom using %ROWTYPE.
    v_employee employees%ROWTYPE;

    -- Variables for calculations.
    v_years_service       NUMBER;
    v_service_status      VARCHAR2(30);

    v_pay_grade            NUMBER;
    v_raise_status         VARCHAR2(50);
    v_proposed_salary      NUMBER;

    -- Department summary variables.
    v_colleagues           NUMBER := 0;
    v_highest_salary       NUMBER := 0;
    v_earning_more         NUMBER := 0;

BEGIN
    -- ===========================================
    -- STEP 1: Employee Profile
    -- ===========================================

    -- Fetch employee 5 (Tom Engineer).
    SELECT *
    INTO v_employee
    FROM employees
    WHERE employee_id = 5;

    -- Calculate years of service.
    v_years_service :=
        MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12;

    -- Determine service status.
    IF v_years_service < 2 THEN
        v_service_status := 'Probationary';

    ELSIF v_years_service <= 5 THEN
        v_service_status := 'Confirmed';

    ELSE
        v_service_status := 'Senior Staff';
    END IF;


    -- ===========================================
    -- STEP 2: Salary and Pay Grade
    -- ===========================================

    -- Pay grade ranges designed for this assignment.
    -- Grade 1: Below 60,000
    -- Grade 2: 60,000 - 74,999
    -- Grade 3: 75,000 - 89,999
    -- Grade 4: 90,000 - 109,999
    -- Grade 5: 110,000 and above

    CASE
        WHEN v_employee.salary < 60000 THEN
            v_pay_grade := 1;

        WHEN v_employee.salary < 75000 THEN
            v_pay_grade := 2;

        WHEN v_employee.salary < 90000 THEN
            v_pay_grade := 3;

        WHEN v_employee.salary < 110000 THEN
            v_pay_grade := 4;

        ELSE
            v_pay_grade := 5;
    END CASE;


    -- Check whether a raise is recommended.
    IF v_years_service > 3
       AND v_employee.salary < 85000 THEN

        v_raise_status := 'Raise recommended';
        v_proposed_salary := v_employee.salary * 1.10;

    ELSE
        v_raise_status := 'No raise due';
        v_proposed_salary := v_employee.salary;
    END IF;


    -- ===========================================
    -- STEP 3: Department Summary
    -- ===========================================

    -- Loop through employees in Tom's department.
    FOR v_colleague IN (
        SELECT employee_id, salary
        FROM employees
        WHERE department = v_employee.department
    )
    LOOP

        -- Exclude Tom himself.
        IF v_colleague.employee_id <> v_employee.employee_id THEN

            v_colleagues := v_colleagues + 1;

            -- Find highest salary in the department.
            IF v_colleague.salary > v_highest_salary THEN
                v_highest_salary := v_colleague.salary;
            END IF;

            -- Count colleagues earning more than Tom.
            IF v_colleague.salary > v_employee.salary THEN
                v_earning_more := v_earning_more + 1;
            END IF;

        END IF;

    END LOOP;


    -- ===========================================
    -- STEP 4: Final Employee Profile Report
    -- ===========================================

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
        TO_CHAR(v_employee.hire_date, 'DD-MON-RR') ||
        ' | Years of Service: ' ||
        TO_CHAR(v_years_service, '0.0')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Service Status: ' || v_service_status
    );

    DBMS_OUTPUT.PUT_LINE(
        '----------------------------------------'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Salary: RWF ' ||
        TO_CHAR(v_employee.salary, 'FM999,999,999') ||
        ' | Pay Grade: ' || v_pay_grade
    );

    DBMS_OUTPUT.PUT_LINE(
        'Raise Status: ' || v_raise_status
    );

    DBMS_OUTPUT.PUT_LINE(
        'Proposed Salary: RWF ' ||
        TO_CHAR(v_proposed_salary, 'FM999,999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        '----------------------------------------'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Dept. Colleagues: ' || v_colleagues
    );

    DBMS_OUTPUT.PUT_LINE(
        'Dept. Highest Salary: RWF ' ||
        TO_CHAR(v_highest_salary, 'FM999,999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Colleagues Earning More: ' || v_earning_more
    );

    DBMS_OUTPUT.PUT_LINE(
        '========================================'
    );

END;
/

-- ===========================================
-- TASK G1: SQL Salary Report
-- Student: Dukuze Hubert Tobi | ID: 29673
-- ===========================================

SELECT
    COUNT(*) AS total_employees,
    SUM(salary) AS total_salary_bill,
    ROUND(AVG(salary), 2) AS average_salary,

    SUM(CASE
        WHEN salary > 75000 THEN 1
        ELSE 0
    END) AS high_earners,

    SUM(CASE
        WHEN salary < 65000 THEN 1
        ELSE 0
    END) AS low_earners,

    MAX(salary) AS highest_salary,

    MAX(first_name || ' ' || last_name)
        KEEP (DENSE_RANK LAST ORDER BY salary) AS highest_paid

FROM employees
WHERE department = 'Computer Science';

