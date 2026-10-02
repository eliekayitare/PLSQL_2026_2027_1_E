-- ============================================================
-- INSY 8311 - Database Development with PL/SQL
-- ASSIGNMENT 2: PL/SQL FUNDAMENTALS
-- Student: Djamaladine Salim | ID: 25962
-- ============================================================

SET SERVEROUTPUT ON;

-- ===========================================================
-- TASK A1(a): 
-- ===========================================================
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
GROUP BY d.department_name, d.location
ORDER BY total_salary_bill DESC;

-- ===========================================================
-- TASK A1(b): 
-- ===========================================================
SELECT
    d.department_name,
    d.budget,
    SUM(e.salary) AS total_salary_bill,
    SUM(e.salary) - d.budget AS amount_over_budget
FROM departments d
JOIN employees e
    ON e.department = d.department_name
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget;

-- ===========================================================
-- TASK B1: 
-- ===========================================================
DECLARE
    v_course_name   VARCHAR2(100);
    v_credits       NUMBER(1) := 4;
    v_semester_start DATE := DATE '2024-09-01';
    v_heavy         BOOLEAN;
    v_heavy_text    VARCHAR2(5);
BEGIN
    SELECT course_name
    INTO v_course_name
    FROM (
        SELECT course_name
        FROM courses
        ORDER BY course_id
    )
    WHERE ROWNUM = 1;

    v_heavy := v_credits >= 3;

    IF v_heavy THEN
        v_heavy_text := 'TRUE';
    ELSE
        v_heavy_text := 'FALSE';
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE(
        'Semester Start: ' || TO_CHAR(v_semester_start, 'DD-MON-RR')
    );
    DBMS_OUTPUT.PUT_LINE('Heavy Course: ' || v_heavy_text);
END;
/

-- ===========================================================
-- TASK B2: SELECT INTO with %TYPE
-- ===========================================================
DECLARE
    v_course_name   courses.course_name%TYPE;
    v_instructor    courses.instructor%TYPE;
    v_credits       courses.credits%TYPE;
    v_max_students  courses.max_students%TYPE;
BEGIN
    SELECT course_name, instructor, credits, max_students
    INTO v_course_name, v_instructor, v_credits, v_max_students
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

-- ===========================================================
-- TASK B3: %ROWTYPE
-- ===========================================================
DECLARE
    v_employee employees%ROWTYPE;
    v_years    NUMBER;
BEGIN
    SELECT *
    INTO v_employee
    FROM employees
    WHERE employee_id = 22;

    v_years := TRUNC(MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12);

    DBMS_OUTPUT.PUT_LINE('Name: ' || v_employee.first_name || ' ' || v_employee.last_name);
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_employee.department);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_employee.salary, '999,999'));
    DBMS_OUTPUT.PUT_LINE('Hire Year: ' || EXTRACT(YEAR FROM v_employee.hire_date));
    DBMS_OUTPUT.PUT_LINE('Complete Years Worked: ' || v_years);
END;
/
