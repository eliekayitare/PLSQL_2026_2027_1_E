

SET SERVEROUTPUT ON;
--SECTION A:

-- TASK A1(a): Department Summary

SELECT d.department_name,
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
GROUP BY d.department_name, d.location
ORDER BY total_salary_bill DESC;

--SECTION B:


-- TASK B1: Variables and DBMS_OUTPUT
-- Declare variables and display their values.
DECLARE
    v_course_name VARCHAR2(100) := 'Database Management Systems';
    v_credits    NUMBER(1) := DBMS_RANDOM.VALUE(1,5);
    v_start_date DATE := DATE '2024-09-01';
    v_heavy      BOOLEAN;
BEGIN
    v_heavy := v_credits >= 3;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_start_date, 'DD-MON-YY'));

    IF v_heavy THEN
        DBMS_OUTPUT.PUT_LINE('Heavy Course: TRUE');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Heavy Course: FALSE');
    END IF;
END;
/


-- TASK B2: SELECT INTO and %TYPE
-- Fetch course_id 110 and display its information.
DECLARE
    v_course_name   courses.course_name%TYPE;
    v_instructor    courses.instructor%TYPE;
    v_credits      courses.credits%TYPE;
    v_max_students courses.max_students%TYPE;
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

-- TASK B3:%ROWTYPE and Years of Service
-- Fetch employee_id 22 and calculate complete years worked.
DECLARE
    v_employee employees%ROWTYPE;
    v_years    NUMBER;
BEGIN
    SELECT *
    INTO v_employee
    FROM employees
    WHERE employee_id = 22;

    v_years := TRUNC(
        MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12
    );

    DBMS_OUTPUT.PUT_LINE(
        'Employee: ' || v_employee.first_name || ' ' || v_employee.last_name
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
        'Complete Years Worked: ' || v_years
    );
END;
/

-- SECTION C:

-- C1: Check employee commission and salary using IF/ELSIF/ELSE
-- Fetch employee_id 1 and display the appropriate employee profile message.
-- Also calculate and display the employee's total potential earnings.

DECLARE
    v_salary employees.salary%TYPE;
    v_commission employees.commission_pct%TYPE;
    v_total_earnings NUMBER;
BEGIN
    SELECT salary, commission_pct
    INTO v_salary, v_commission
    FROM employees
    WHERE employee_id = 1;

    IF v_commission IS NOT NULL AND v_salary > 80000 THEN
        DBMS_OUTPUT.PUT_LINE('High-value manager with commission');

    ELSIF v_commission IS NOT NULL AND v_salary <= 80000 THEN
        DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');

    ELSIF v_commission IS NULL AND v_salary > 90000 THEN
        DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive');

    ELSE
        DBMS_OUTPUT.PUT_LINE('Standard employee profile');
    END IF;

    v_total_earnings := v_salary +
                        (v_salary * NVL(v_commission, 0));

    DBMS_OUTPUT.PUT_LINE(
        'Total potential earnings: RWF ' ||
        TO_CHAR(v_total_earnings, '999,999.99')
    );
END;
/

-- C2: Check course enrollment and availability
-- Fetch course_id 103, count enrolled students, and display the course status.

DECLARE
    v_course_name courses.course_name%TYPE;
    v_max_students courses.max_students%TYPE;
    v_current_enrollment NUMBER;
BEGIN
    SELECT course_name, max_students
    INTO v_course_name, v_max_students
    FROM courses
    WHERE course_id = 103;

    SELECT COUNT(*)
    INTO v_current_enrollment
    FROM enrollments
    WHERE course_id = 103;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Maximum Students: ' || v_max_students);
    DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_current_enrollment);

    IF v_current_enrollment < (v_max_students * 0.50) THEN
        DBMS_OUTPUT.PUT_LINE('Status: Open');

    ELSIF v_current_enrollment <= (v_max_students * 0.80) THEN
        DBMS_OUTPUT.PUT_LINE('Status: Filling');

    ELSIF v_current_enrollment < v_max_students THEN
        DBMS_OUTPUT.PUT_LINE('Status: Almost Full');

    ELSE
        DBMS_OUTPUT.PUT_LINE('Status: FULL');
    END IF;
END;
/

-- C3: Determine student age category and enrollment cohort
-- Fetch student_id 1020, calculate age, and display the enrollment cohort.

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

    DBMS_OUTPUT.PUT_LINE(
        'Age: ' || v_age
    );

    IF v_age < 20 THEN
        DBMS_OUTPUT.PUT_LINE('Age Category: Under 20');

    ELSIF v_age BETWEEN 20 AND 24 THEN
        DBMS_OUTPUT.PUT_LINE('Age Category: 20-24');

    ELSIF v_age BETWEEN 25 AND 29 THEN
        DBMS_OUTPUT.PUT_LINE('Age Category: 25-29');

    ELSE
        DBMS_OUTPUT.PUT_LINE('Age Category: 30 and above');
    END IF;

    IF v_enrollment_year = 2023 THEN
        DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Joined in ' || v_enrollment_year
        );
    END IF;
END;
/
