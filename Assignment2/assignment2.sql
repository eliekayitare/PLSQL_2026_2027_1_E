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

