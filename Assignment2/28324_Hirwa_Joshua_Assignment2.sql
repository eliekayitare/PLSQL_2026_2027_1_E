-- TASK A1(a): Show each department with employee count, salary totals, and course count
-- Student: HIRWA JOSHUA | ID: 28324



SELECT departments.department_name, departments.location , count (employees.employee_id) as Number_of_Employees, NVL(sum(employees.salary), 0) as Total_Salary_Bill ,NVL(ROUND(AVG(employees.salary), 2), 0) as Average_Salary,(SELECT COUNT(*) FROM COURSES c WHERE c.DEPARTMENT = departments.DEPARTMENT_NAME) as Total_Courses from departments
left join employees on departments.DEPARTMENT_NAME=employees.DEPARTMENT
Group by departments.department_name, departments.location
Order by total_salary_bill desc;

-- TASK A1(b): Departments where salary bill is bigger than budget
-- Student: HIRWA JOSHUA | ID: 28324

SELECT
    d.department_name,
    d.budget,
    SUM(e.salary)                AS total_salary_bill,
    SUM(e.salary) - d.budget     AS amount_over_budget
FROM departments d
JOIN employees e
  ON e.department = d.department_name
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget
ORDER BY amount_over_budget DESC;


-- TASK B1: Declare four variables and print them
-- Student: HIRWA JOSHUA | ID: 28324

SET SERVEROUTPUT ON;

DECLARE
    v_course   VARCHAR2(100) := 'Database Management Systems';
    v_credits  NUMBER(1)     := 4;
    v_start    DATE          := DATE '2024-09-01';
    v_heavy    BOOLEAN;
BEGIN
    -- Is the course heavy?
    IF v_credits >= 3 THEN
        v_heavy := TRUE;
    ELSE
        v_heavy := FALSE;
    END IF;

    -- Print the first three
    DBMS_OUTPUT.PUT_LINE('Course: '         || v_course);
    DBMS_OUTPUT.PUT_LINE('Credits: '        || v_credits);
    DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_start, 'DD-MON-YY'));

    -- Booleans cannot be printed directly, so we use IF
    IF v_heavy THEN
        DBMS_OUTPUT.PUT_LINE('Heavy Course: TRUE');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Heavy Course: FALSE');
    END IF;
END;
/