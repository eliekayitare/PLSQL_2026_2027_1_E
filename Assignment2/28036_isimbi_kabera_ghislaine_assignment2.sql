-- ============================================================
-- INSY 8311 - Database Development with PL/SQL
-- Student ID: 28036
-- Student Name: Isimbi Kabera Ghislaine
-- Assignment 2
-- ============================================================

--A1:DEPARTMENT SUMMARY
SELECT
    departments.department_name,departments.location,
    COUNT(employees.employee_id) AS number_of_employees,
    NVL(SUM(employees.salary), 0) AS total_salary_bill,
    NVL(ROUND(AVG(employees.salary), 2), 0) AS average_salary,
    (
        SELECT COUNT(*) FROM courses 
        WHERE courses.department = departments.department_name
    ) AS number_of_courses
FROM departments LEFT JOIN employees 
    ON employees.department = departments.department_name
GROUP BY
    departments.department_name,departments.location
ORDER BY
    total_salary_bill DESC;
--A2:DEPARTMENTS OVER BUDGET
SELECT
    departments.department_name,departments.budget,
    SUM(employees.salary) AS total_salary_bill,
    SUM(employees.salary) - departments.budget AS amount_over_budget
FROM departments JOIN employees 
    ON employees.department = departments.department_name
GROUP BY
    departments.department_name,departments.budget
HAVING
    SUM(employees.salary) > departments.budget;

--B1: VARIABLES AND DBMS OUTPUT
SET SERVEROUTPUT ON;
DECLARE
    v_course_name VARCHAR2(100) := 'Database Management Systems';
    v_credits NUMBER(1) := 4;
    v_semester_start DATE := DATE '2024-09-01';
    v_heavy_course BOOLEAN;
BEGIN IF v_credits >= 3 THEN
        v_heavy_course := TRUE;
    ELSE
        v_heavy_course := FALSE;
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE(
        'Semester Start: ' ||
        TO_CHAR(v_semester_start, 'DD-MON-YY'));

    IF v_heavy_course THEN
        DBMS_OUTPUT.PUT_LINE('Heavy Course: TRUE');
    ELSE DBMS_OUTPUT.PUT_LINE('Heavy Course: FALSE');
    END IF;
END;
/
--B2: SELECT INTO AND %TYPE
DECLARE
    v_course_name courses.course_name%TYPE;
    v_instructor courses.instructor%TYPE;
    v_credits courses.credits%TYPE;
    v_max_students courses.max_students%TYPE;
BEGIN
    SELECT
        course_name, instructor, credits, max_students
    INTO
        v_course_name, v_instructor, v_credits, v_max_students
    FROM courses WHERE course_id = 110;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Maximum Students: ' || v_max_students);

    IF v_max_students <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Limited seats available!');
    END IF;
END;
/
--B3: %ROWTYPE

DECLARE
    v_employee employees%ROWTYPE; v_years_worked NUMBER;
BEGIN

    SELECT * INTO v_employee FROM employees WHERE employee_id = 22;

    v_years_worked :=
        TRUNC(
            MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12);
    DBMS_OUTPUT.PUT_LINE( 'Full Name: ' ||
        v_employee.first_name || ' ' || v_employee.last_name);
    DBMS_OUTPUT.PUT_LINE( 'Department: ' || v_employee.department);
    DBMS_OUTPUT.PUT_LINE(
        'Salary: RWF ' || v_employee.salary);
    DBMS_OUTPUT.PUT_LINE(
        'Hire Year: ' || EXTRACT(YEAR FROM v_employee.hire_date));
    DBMS_OUTPUT.PUT_LINE(
        'Complete Years Worked: ' || v_years_worked); END;/

--C1: EMPLOYEE COMMISSION CHECKER
DECLARE
    v_salary employees.salary%TYPE;
    v_commission employees.commission_pct%TYPE;
    v_total_earnings NUMBER;
BEGIN
 SELECT salary, commission_pct INTO v_salary, v_commission
    FROM employees WHERE employee_id = 1;
    v_total_earnings :=
        v_salary + (v_salary * NVL(v_commission, 0));
    IF v_commission IS NOT NULL AND v_salary > 80000 THEN
        DBMS_OUTPUT.PUT_LINE(
            'High-value manager with commission');
    ELSIF v_commission IS NOT NULL AND v_salary <= 80000 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Manager with commission, standard tier' );
    ELSIF v_commission IS NULL AND v_salary > 90000 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Senior employee, consider adding a commission incentive');
    ELSE DBMS_OUTPUT.PUT_LINE('Standard employee profile');
    END IF;
    DBMS_OUTPUT.PUT_LINE('Total Potential Earnings: RWF ' ||
        TO_CHAR(v_total_earnings, '999,999.99') );
END;
/
--C2: COURSE AVAILABILITY CHECK
DECLARE
    v_course_name courses.course_name%TYPE;
    v_max_students courses.max_students%TYPE; v_enrolled NUMBER;
    v_status VARCHAR2(100);
BEGIN
    SELECT course_name, max_students
    INTO v_course_name, v_max_students FROM courses  WHERE course_id = 103;

    SELECT COUNT(*)INTO v_enrolled FROM enrollments WHERE course_id = 103;

    IF v_enrolled < v_max_students * 0.5 THEN
        v_status := 'Open, plenty of seats available';
    ELSIF v_enrolled <= v_max_students * 0.8 THEN
        v_status := 'Filling up, limited seats';
    ELSIF v_enrolled < v_max_students THEN
        v_status := 'Almost full, enroll soon';
    ELSE
        v_status := 'FULL, enrollment closed';
    END IF;
    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Maximum Capacity: ' || v_max_students);
    DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);
    DBMS_OUTPUT.PUT_LINE( 'Availability Status: ' || v_status); 
    END;
    /
--C3: STUDENT AGE CHECK
SET SERVEROUTPUT ON;
DECLARE
  v_stu students%ROWTYPE;
  v_age NUMBER;
BEGIN
  SELECT * INTO v_stu FROM students WHERE student_id = 1020;

  v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_stu.date_of_birth) / 12);
  DBMS_OUTPUT.PUT_LINE('Student: ' || v_stu.first_name || ' ' || v_stu.last_name);
  DBMS_OUTPUT.PUT_LINE('Age: '     || v_age);
  IF v_age < 18 THEN
    DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');
  ELSIF v_age <= 25 THEN
    DBMS_OUTPUT.PUT_LINE('Traditional student age');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Mature student, eligible for the evening program');
  END IF;
  IF EXTRACT(YEAR FROM v_stu.enrollment_date) = 2023 THEN
    DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Joined in ' || EXTRACT(YEAR FROM v_stu.enrollment_date));
  END IF;
END;
/