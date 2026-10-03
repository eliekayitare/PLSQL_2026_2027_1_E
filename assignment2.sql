-----Section A: SQL Recap
---- question 1: Using LEFT JOIN to join table Department and Employees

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
ORDER BY
    total_salary_bill DESC;
    
    
    
----- question 2 by using GROUP BY AND HAVING ----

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
ORDER BY
    amount_over_budget DESC;
    
    
----Section B: Variables, %TYPE, %ROWTYPE and DBMS_OUTPUT

/*block that declares and initializes the variables, then
prints all four values in a formatted way */

SET SERVEROUTPUT ON
DECLARE
    v_course_name VARCHAR2(100) := 'Database Management Systems';
    v_credits NUMBER(1) := 4;
    v_semester_start DATE := DATE '2024-09-01';
    v_heavy_course BOOLEAN;
BEGIN

    IF v_credits >= 3 THEN
        v_heavy_course := TRUE;
    ELSE
        v_heavy_course := FALSE;
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Semester Start: ' ||
                         TO_CHAR(v_semester_start, 'DD-MON-YY'));

    IF v_heavy_course THEN
        DBMS_OUTPUT.PUT_LINE('Heavy Course: TRUE');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Heavy Course: FALSE');
    END IF;
END;
/

/* B2 Using SELECT INTO and variables declared with %TYPE, fetch the course name,
instructor, credits and max_students of course_id 110 (Machine Learning) and print them. If the
course has 25 or fewer seats (max_students), also print 'Limited seats available!'.*/

SET SERVEROUTPUT ON 
DECLARE
    v_course_name courses.course_name%TYPE;
    v_instructor courses.instructor%TYPE;
    v_credits courses.credits%TYPE;
    v_max_students courses.max_students%TYPE;
BEGIN

    SELECT course_name,
           instructor,
           credits,
           max_students
    INTO v_course_name,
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


/* Declare a variable of type employees%ROWTYPE and fetch the full row for
employee_id 22 (Amy, Full Professor) into it. Print her full name, department, salary and hire year
(use EXTRACT(YEAR FROM hire_date)). Then calculate and print how many complete years
she has worked at the university */

SET SERVEROUPUT ON 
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
        'Salary: RWF ' || v_employee.salary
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


