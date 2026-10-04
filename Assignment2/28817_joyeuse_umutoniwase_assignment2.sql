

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
