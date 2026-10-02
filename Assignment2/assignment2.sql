---SECTION A: SQL Recap

  --NAME: IRANZI FIDELE
  --ID:29604
  
-- A1(a). For every department in DEPARTMENTS, show the department name, location, 
-- number of employees, total salary bill, average salary (rounded to 2 decimal places) 
-- and the number of courses the department offers. Order by total salary bill DESC.
SELECT
    d.department_name,
    d.location,
    COUNT(e.employee_id) AS number_of_employees,
    NVL(SUM(e.salary), 0) AS total_salary_bill,
    ROUND(NVL(AVG(e.salary), 0), 2) AS average_salary,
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
ORDER BY
    total_salary_bill DESC;
    
-- A1(b). List only the departments whose total salary bill is greater than their budget, 
-- showing department name, budget, total salary bill and the amount over budget.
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




----SECTION B:Variables, %TYPE, %ROWTYPE and DBMS_OUTPUT

  --NAME: IRANZI FIDELE
  --ID:29604

-- B1. Declare and initialize variables (course name, credits, semester start date, 
-- and a boolean for heavy course status), convert boolean to text, and print all values.
SET SERVEROUTPUT ON;

DECLARE
    v_course_name VARCHAR2(100) := 'Database Management Systems';
    v_credits NUMBER(1) := 4;
    v_semester_start DATE := DATE '2024-09-01';
    v_heavy_course BOOLEAN;

BEGIN
    -- Determine whether the course is a heavy course
    IF v_credits >= 3 THEN
        v_heavy_course := TRUE;
    ELSE
        v_heavy_course := FALSE;
    END IF;

    -- Print the values
    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE(
        'Semester Start: ' || TO_CHAR(v_semester_start, 'DD-MON-YY')
    );

    -- BOOLEAN must be converted to text
    IF v_heavy_course THEN
        DBMS_OUTPUT.PUT_LINE('Heavy Course: TRUE');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Heavy Course: FALSE');
    END IF;
END;
/

-- B2. Fetch course name, instructor, credits, and max_students for course_id 110 
-- using %TYPE and SELECT INTO, and print seat availability notes if 25 or fewer .
SET SERVEROUTPUT ON;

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
    DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max_students);

    IF v_max_students <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Limited seats available!');
    END IF;
END;
/

-- B3. Fetch the full row for employee_id 22 into a %ROWTYPE variable and print 
-- full name, department, salary, hire year, and complete years worked.

SET SERVEROUTPUT ON;

DECLARE
    v_employee employees%ROWTYPE;
    v_years_worked NUMBER;

BEGIN
    SELECT *
    INTO v_employee
    FROM employees
    WHERE employee_id = 22;

    DBMS_OUTPUT.PUT_LINE(
        'Full Name: ' ||
        v_employee.first_name || ' ' ||
        v_employee.last_name
    );

    DBMS_OUTPUT.PUT_LINE(
        'Department: ' || v_employee.department
    );

    DBMS_OUTPUT.PUT_LINE(
        'Salary: ' || v_employee.salary
    );

    DBMS_OUTPUT.PUT_LINE(
        'Hire Year: ' ||
        EXTRACT(YEAR FROM v_employee.hire_date)
    );

    -- Calculate complete years worked
    v_years_worked :=
        TRUNC(MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12);

    DBMS_OUTPUT.PUT_LINE(
        'Complete Years Worked: ' || v_years_worked
    );
END;
/

--SECTION C:IF / ELSIF / ELSE Conditions

  --NAME: IRANZI FIDELE
  --ID:29604

-- C1. Employee Commission Checker: Fetch employee_id 1 and print profile tier 
-- messages using IF/ELSIF/ELSE along with total potential earnings.

SET SERVEROUTPUT ON;

DECLARE
    v_employee_id employees.employee_id%TYPE;
    v_first_name employees.first_name%TYPE;
    v_last_name employees.last_name%TYPE;
    v_salary employees.salary%TYPE;
    v_commission employees.commission_pct%TYPE;
    v_total_earnings NUMBER;

BEGIN
    SELECT employee_id,
           first_name,
           last_name,
           salary,
           commission_pct
    INTO v_employee_id,
         v_first_name,
         v_last_name,
         v_salary,
         v_commission
    FROM employees
    WHERE employee_id = 1;

    v_total_earnings :=
        v_salary + (v_salary * NVL(v_commission, 0));

    DBMS_OUTPUT.PUT_LINE(
        'Employee: ' || v_first_name || ' ' || v_last_name
    );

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
        'Total potential earnings: ' || v_total_earnings
    );
END;
/

-- C2. Course Availability Check: Fetch course_id 103, count enrollments, 
-- and check availability status using IF/ELSIF conditions.

SET SERVEROUTPUT ON;

DECLARE
    v_course_id courses.course_id%TYPE;
    v_course_name courses.course_name%TYPE;
    v_max_students courses.max_students%TYPE;
    v_enrolled NUMBER;

BEGIN
    -- Fetch course information
    SELECT course_id,
           course_name,
           max_students
    INTO v_course_id,
         v_course_name,
         v_max_students
    FROM courses
    WHERE course_id = 103;

    -- Count enrolled students
    SELECT COUNT(*)
    INTO v_enrolled
    FROM enrollments
    WHERE course_id = 103;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Maximum Capacity: ' || v_max_students);
    DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);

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
END;
/


-- C3. Student Age Check: Fetch student_id 1020, calculate age, classify maturity tier, 
-- and check enrollment year cohort.

SET SERVEROUTPUT ON;

DECLARE
    v_student_id students.student_id%TYPE;
    v_first_name students.first_name%TYPE;
    v_last_name students.last_name%TYPE;
    v_date_of_birth students.date_of_birth%TYPE;
    v_enrollment_date students.enrollment_date%TYPE;
    v_age NUMBER;
    v_year NUMBER;

BEGIN
    SELECT student_id,
           first_name,
           last_name,
           date_of_birth,
           enrollment_date
    INTO v_student_id,
         v_first_name,
         v_last_name,
         v_date_of_birth,
         v_enrollment_date
    FROM students
    WHERE student_id = 1020;

    -- Calculate age in complete years
    v_age :=
        TRUNC(
            MONTHS_BETWEEN(SYSDATE, v_date_of_birth) / 12
        );

    DBMS_OUTPUT.PUT_LINE(
        'Student: ' || v_first_name || ' ' || v_last_name
    );

    DBMS_OUTPUT.PUT_LINE(
        'Age: ' || v_age
    );

    -- Age classification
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

    -- Check enrollment year separately
    v_year := EXTRACT(YEAR FROM v_enrollment_date);

    IF v_year = 2023 THEN

        DBMS_OUTPUT.PUT_LINE(
            'First-year cohort (2023)'
        );

    ELSE

        DBMS_OUTPUT.PUT_LINE(
            'Joined in ' || v_year
        );

    END IF;
END;
/



--SECTION D:CASE Statements and Expressions

    --NAME: IRANZI FIDELE
  --ID:29604

-- D1. Score to Grade Conversion: Fetch score and grade for enrollment_id 5, 
-- compute letter grade using a searched CASE, and compare with stored grade.

SET SERVEROUTPUT ON;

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
-- D2. Department Building Codes: Fetch Computer Science department info, 
-- assign building code using simple CASE, and print budget funding status.
SET SERVEROUTPUT ON;

DECLARE
    v_department_name departments.department_name%TYPE;
    v_budget departments.budget%TYPE;
    v_building_code VARCHAR2(50);
    v_budget_status VARCHAR2(30);

BEGIN
    SELECT department_name, budget
    INTO v_department_name, v_budget
    FROM departments
    WHERE department_name = 'Computer Science'
      AND ROWNUM = 1;

    -- Simple CASE
    v_building_code :=
        CASE v_department_name
            WHEN 'Computer Science' THEN 'BLD-CS | ICT Wing'
            WHEN 'Mathematics' THEN 'BLD-MT | Science Wing'
            WHEN 'Business' THEN 'BLD-BS | Commerce Wing'
            WHEN 'Engineering' THEN 'BLD-EN | Technical Wing'
            WHEN 'Psychology' THEN 'BLD-PS | Humanities Wing'
            ELSE 'BLD-GN | General Wing'
        END;

    -- CASE expression for budget status
    v_budget_status :=
        CASE
            WHEN v_budget > 600000 THEN 'Well Funded'
            WHEN v_budget >= 400000 THEN 'Adequately Funded'
            ELSE 'Underfunded'
        END;

    DBMS_OUTPUT.PUT_LINE('Department: ' || v_department_name);
    DBMS_OUTPUT.PUT_LINE('Building: ' || v_building_code);
    DBMS_OUTPUT.PUT_LINE('Budget: RWF ' || v_budget);
    DBMS_OUTPUT.PUT_LINE('Budget Status: ' || v_budget_status);
END;
/

-- D3. Job Title Rank: Fetch employee_id 14, assign rank using searched CASE 
-- based on job title patterns, and check promotion eligibility.

SET SERVEROUTPUT ON;

DECLARE
    v_first_name employees.first_name%TYPE;
    v_last_name employees.last_name%TYPE;
    v_job_title employees.job_title%TYPE;
    v_salary employees.salary%TYPE;

    v_rank NUMBER;
    v_rank_title VARCHAR2(30);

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
            v_rank := 1;
            v_rank_title := 'Senior Academic';

        WHEN v_job_title = 'Associate Professor' THEN
            v_rank := 2;
            v_rank_title := 'Mid Academic';

        WHEN v_job_title = 'Assistant Professor' THEN
            v_rank := 3;
            v_rank_title := 'Junior Academic';

        WHEN v_job_title LIKE '%Developer%'
          OR v_job_title LIKE '%Engineer%' THEN
            v_rank := 4;
            v_rank_title := 'Technical Staff';

        WHEN v_job_title LIKE '%Admin%'
          OR v_job_title LIKE '%Coordinator%' THEN
            v_rank := 5;
            v_rank_title := 'Administrative Staff';

        ELSE
            v_rank := 6;
            v_rank_title := 'General Staff';
    END CASE;

    DBMS_OUTPUT.PUT_LINE(
        'Employee: ' || v_first_name || ' ' || v_last_name
    );
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_job_title);
    DBMS_OUTPUT.PUT_LINE('Rank Number: ' || v_rank);
    DBMS_OUTPUT.PUT_LINE('Rank Title: ' || v_rank_title);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || v_salary);

    IF v_rank <= 2 AND v_salary < 100000 THEN
        DBMS_OUTPUT.PUT_LINE('Promotion eligible');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
    END IF;
END;
/

--SECTION E: LOOP

   --NAME: IRANZI FIDELE
  --ID:29604
  
-- E1. Basic LOOP: Tuition Fee Calculator: Add courses incrementally starting 
-- from course_id 101 until reaching at least 15 credits, tracking totals and averages.

SET SERVEROUTPUT ON;

DECLARE
    v_course_id courses.course_id%TYPE := 101;
    v_course_name courses.course_name%TYPE;
    v_credits courses.credits%TYPE;

    v_total_credits NUMBER := 0;
    v_total_tuition NUMBER := 0;

BEGIN
    LOOP

        SELECT course_name, credits
        INTO v_course_name, v_credits
        FROM courses
        WHERE course_id = v_course_id;

        v_total_credits :=
            v_total_credits + v_credits;

        v_total_tuition :=
            v_total_tuition + (v_credits * 150000);

        DBMS_OUTPUT.PUT_LINE(
            'Added: ' || v_course_name ||
            ' (' || v_credits || ')' ||
            ' | Total: ' || v_total_credits ||
            ' credits | RWF ' || v_total_tuition
        );

        EXIT WHEN v_total_credits >= 15;

        v_course_id := v_course_id + 1;

    END LOOP;

    DBMS_OUTPUT.PUT_LINE('--------------------------------');
    DBMS_OUTPUT.PUT_LINE(
        'Final Total Credits: ' || v_total_credits
    );

    DBMS_OUTPUT.PUT_LINE(
        'Final Tuition: RWF ' || v_total_tuition
    );

    DBMS_OUTPUT.PUT_LINE(
        'Average Cost per Credit: RWF ' ||
        ROUND(v_total_tuition / v_total_credits, 2)
    );
END;
/

-- E2. WHILE Loop: Department Salary Report: Process all employees in Computer Science 
-- via a WHILE loop cursor, tracking high/low earners and highest-paid employee.

SET SERVEROUTPUT ON;

DECLARE
    CURSOR emp_cursor IS
        SELECT first_name,
               last_name,
               salary
        FROM employees
        WHERE department = 'Computer Science'
        ORDER BY employee_id;

    v_first_name employees.first_name%TYPE;
    v_last_name employees.last_name%TYPE;
    v_salary employees.salary%TYPE;

    v_total_salary NUMBER := 0;
    v_employee_count NUMBER := 0;
    v_high_earners NUMBER := 0;
    v_low_earners NUMBER := 0;

    v_highest_salary NUMBER := 0;
    v_highest_name VARCHAR2(100);

BEGIN
    OPEN emp_cursor;

    FETCH emp_cursor
    INTO v_first_name, v_last_name, v_salary;

    WHILE emp_cursor%FOUND LOOP

        v_employee_count :=
            v_employee_count + 1;

        v_total_salary :=
            v_total_salary + v_salary;

        IF v_salary > 75000 THEN
            v_high_earners := v_high_earners + 1;
        END IF;

        IF v_salary < 65000 THEN
            v_low_earners := v_low_earners + 1;
        END IF;

        IF v_salary > v_highest_salary THEN
            v_highest_salary := v_salary;
            v_highest_name :=
                v_first_name || ' ' || v_last_name;
        END IF;

        FETCH emp_cursor
        INTO v_first_name, v_last_name, v_salary;

    END LOOP;

    CLOSE emp_cursor;

    DBMS_OUTPUT.PUT_LINE(
        '===== Computer Science Salary Report ====='
    );

    DBMS_OUTPUT.PUT_LINE(
        'Total Employees: ' || v_employee_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'Total Salary Bill: RWF ' || v_total_salary
    );

    DBMS_OUTPUT.PUT_LINE(
        'Average Salary: RWF ' ||
        ROUND(v_total_salary / v_employee_count, 2)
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
        v_highest_salary
    );

    DBMS_OUTPUT.PUT_LINE(
        '=========================================='
    );
END;
/

-- E3. FOR Loop: Academic Performance Table: Iterate over student IDs 1001 to 1010, 
-- fetching performance and enrollments with exception handling for missing IDs.-- E3. FOR Loop: Academic Performance Table: Iterate over student IDs 1001 to 1010, 
-- fetching performance and enrollments with exception handling for missing IDs.

SET SERVEROUTPUT ON;

DECLARE
    v_first_name students.first_name%TYPE;
    v_last_name students.last_name%TYPE;
    v_gpa students.gpa%TYPE;
    v_enrollments NUMBER;

    v_performance VARCHAR2(30);
    v_course_load VARCHAR2(30);

    v_students_printed NUMBER := 0;

    v_summa NUMBER := 0;
    v_magna NUMBER := 0;
    v_cum_laude NUMBER := 0;
    v_satisfactory NUMBER := 0;
    v_probation NUMBER := 0;

BEGIN
    FOR v_id IN 1001..1010 LOOP
    
        -- Wrap the fetch in a sub-block to handle missing student IDs gracefully
        BEGIN
            SELECT first_name,
                   last_name,
                   gpa
            INTO v_first_name,
                 v_last_name,
                 v_gpa
            FROM students
            WHERE student_id = v_id;

            SELECT COUNT(*)
            INTO v_enrollments
            FROM enrollments
            WHERE student_id = v_id;

            -- Performance CASE
            v_performance :=
                CASE
                    WHEN v_gpa >= 3.9 THEN 'Summa Cum Laude'
                    WHEN v_gpa >= 3.7 THEN 'Magna Cum Laude'
                    WHEN v_gpa >= 3.5 THEN 'Cum Laude'
                    WHEN v_gpa >= 3.0 THEN 'Satisfactory'
                    ELSE 'Probation'
                END;

            -- Count performance labels
            CASE v_performance
                WHEN 'Summa Cum Laude' THEN
                    v_summa := v_summa + 1;

                WHEN 'Magna Cum Laude' THEN
                    v_magna := v_magna + 1;

                WHEN 'Cum Laude' THEN
                    v_cum_laude := v_cum_laude + 1;

                WHEN 'Satisfactory' THEN
                    v_satisfactory := v_satisfactory + 1;

                ELSE
                    v_probation := v_probation + 1;
            END CASE;

            -- Course load CASE
            v_course_load :=
                CASE
                    WHEN v_enrollments <= 1 THEN 'Under-enrolled'
                    WHEN v_enrollments <= 3 THEN 'Normal Load'
                    ELSE 'Full Load'
                END;

            DBMS_OUTPUT.PUT_LINE(
                'ID:' || v_id ||
                ' | ' ||
                RPAD(v_first_name || ' ' || v_last_name, 16) ||
                ' | GPA:' || v_gpa ||
                ' | ' || RPAD(v_performance, 18) ||
                ' | ' || v_course_load
            );

            v_students_printed := v_students_printed + 1;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                -- Silently skip if student_id does not exist
                NULL;
        END;

    END LOOP;

    DBMS_OUTPUT.PUT_LINE('------------------------------------------');

    DBMS_OUTPUT.PUT_LINE(
        'Students printed: ' || v_students_printed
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

---SECTION F:Combined Challenge

  --NAME: IRANZI FIDELE
  --ID:29604

-- F1. Combined Challenge: Generate a complete employee profile report for employee_id 5 
-- combining profile classification, salary analysis grades, and department metrics.


SET SERVEROUTPUT ON;

DECLARE
    -- ========================================
    -- STEP 1: Profile
    -- ========================================

    v_emp employees%ROWTYPE;

    v_years_service NUMBER;
    v_service_status VARCHAR2(30);

    -- ========================================
    -- STEP 2: Salary Analysis
    -- ========================================

    v_pay_grade NUMBER;
    v_raise_status VARCHAR2(50);
    v_proposed_salary NUMBER;

    -- ========================================
    -- STEP 3: Department Summary
    -- ========================================

    v_colleagues NUMBER := 0;
    v_highest_salary NUMBER := 0;
    v_more_than_tom NUMBER := 0;

BEGIN

    -- ========================================
    -- STEP 1: PROFILE
    -- ========================================

    -- Fetch the complete employee row
    SELECT *
    INTO v_emp
    FROM employees
    WHERE employee_id = 5;

    -- Calculate years of service
    v_years_service :=
        MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12;

    -- Classify service
    IF v_years_service < 2 THEN

        v_service_status := 'Probationary';

    ELSIF v_years_service <= 5 THEN

        v_service_status := 'Confirmed';

    ELSE

        v_service_status := 'Senior Staff';

    END IF;


    -- ========================================
    -- STEP 2: SALARY ANALYSIS
    -- ========================================

    /*
       Pay Grade Ranges:
       Grade 1: Below 60,000
       Grade 2: 60,000 - 74,999
       Grade 3: 75,000 - 89,999
       Grade 4: 90,000 - 109,999
       Grade 5: 110,000 and above
    */

    v_pay_grade :=
        CASE
            WHEN v_emp.salary < 60000 THEN 1
            WHEN v_emp.salary < 75000 THEN 2
            WHEN v_emp.salary < 90000 THEN 3
            WHEN v_emp.salary < 110000 THEN 4
            ELSE 5
        END;


    -- Check whether a raise is recommended
    IF v_years_service > 3
       AND v_emp.salary < 85000 THEN

        v_raise_status := 'Raise recommended';
        v_proposed_salary := v_emp.salary * 1.10;

    ELSE

        v_raise_status := 'No raise due';
        v_proposed_salary := v_emp.salary;

    END IF;


    -- ========================================
    -- STEP 3: DEPARTMENT SUMMARY
    -- ========================================

    FOR emp_rec IN (
        SELECT employee_id,
               first_name,
               last_name,
               salary
        FROM employees
        WHERE department = v_emp.department
    )
    LOOP

        -- Count colleagues, excluding Tom
        IF emp_rec.employee_id <> v_emp.employee_id THEN

            v_colleagues := v_colleagues + 1;

        END IF;


        -- Find highest salary in the department
        IF emp_rec.salary > v_highest_salary THEN

            v_highest_salary := emp_rec.salary;

        END IF;


        -- Count colleagues earning more than Tom
        IF emp_rec.employee_id <> v_emp.employee_id
           AND emp_rec.salary > v_emp.salary THEN

            v_more_than_tom := v_more_than_tom + 1;

        END IF;

    END LOOP;


    -- ========================================
    -- STEP 4: REPORT
    -- ========================================

    DBMS_OUTPUT.PUT_LINE(
        '========================================'
    );

    DBMS_OUTPUT.PUT_LINE(
        'EMPLOYEE PROFILE REPORT'
    );

    DBMS_OUTPUT.PUT_LINE(
        'AUCA Staff Records System'
    );

    DBMS_OUTPUT.PUT_LINE(
        '========================================'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Employee: ' ||
        v_emp.first_name || ' ' ||
        v_emp.last_name ||
        ' (ID: ' || v_emp.employee_id || ')'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Department: ' || v_emp.department
    );

    DBMS_OUTPUT.PUT_LINE(
        'Job Title: ' || v_emp.job_title
    );

    DBMS_OUTPUT.PUT_LINE(
        'Hire Date: ' ||
        TO_CHAR(v_emp.hire_date, 'DD-MON-YY') ||
        ' | Years of Service: ' ||
        TO_CHAR(v_years_service, 'FM9990.0')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Service Status: ' || v_service_status
    );

    DBMS_OUTPUT.PUT_LINE(
        '----------------------------------------'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Salary: RWF ' ||
        TO_CHAR(v_emp.salary, '999,999') ||
        ' | Pay Grade: ' ||
        v_pay_grade
    );

    DBMS_OUTPUT.PUT_LINE(
        'Raise Status: ' || v_raise_status
    );

    DBMS_OUTPUT.PUT_LINE(
        'Proposed Salary: RWF ' ||
        TO_CHAR(v_proposed_salary, '999,999')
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
        TO_CHAR(v_highest_salary, '999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Colleagues Earning More: ' ||
        v_more_than_tom
    );

    DBMS_OUTPUT.PUT_LINE(
        '========================================'
    );

END;
/


--SECTION G: SQL
    --NAME: IRANZI FIDELE
  --ID:29604

-- G1. Plain SQL Report: Return summary stats for Computer Science department 
-- matching E2 outputs using aggregate functions and KEEP clause.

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
    MIN(first_name || ' ' || last_name) KEEP (DENSE_RANK LAST ORDER BY salary) AS highest_paid_employee,
    MAX(salary) AS highest_paid_salary
FROM employees
WHERE department = 'Computer Science';