SET SERVEROUTPUT ON;

-- ============================================================
-- ASSIGNMENT 2: PL/SQL FUNDAMENTALS
-- Student: Hornella Murerwa | ID: 28229
-- Branch: 28229_hornella_murerwa_assignment2
-- Database: XEPDB1 | User: lecturer
-- ============================================================

-- ============================================================
-- TASK A1(a): Department SQL Summary
-- Student: Hornella Murerwa | ID: 28229
-- ============================================================
-- LEFT JOIN keeps every department, including departments with no employees.
-- The course count is calculated with a correlated subquery so that joining
-- EMPLOYEES and COURSES together does not multiply rows and inflate totals.
SELECT d.department_name,
       d.location,
       COUNT(e.employee_id) AS employee_count,
       NVL(SUM(e.salary), 0) AS total_salary_bill,
       NVL(ROUND(AVG(e.salary), 2), 0) AS average_salary,
       (SELECT COUNT(*)
          FROM courses c
         WHERE c.department = d.department_name) AS course_count
FROM departments d
LEFT JOIN employees e
       ON e.department = d.department_name
GROUP BY d.department_name, d.location
ORDER BY total_salary_bill DESC;


-- ============================================================
-- TASK A1(b): Departments Over Budget
-- Student: Hornella Murerwa | ID: 28229
-- ============================================================
-- GROUP BY creates one row per department. HAVING filters the grouped
-- results so that only departments whose salary bill exceeds budget remain.
SELECT d.department_name,
       d.budget,
       NVL(SUM(e.salary), 0) AS total_salary_bill,
       NVL(SUM(e.salary), 0) - d.budget AS amount_over_budget
FROM departments d
LEFT JOIN employees e
       ON e.department = d.department_name
GROUP BY d.department_name, d.budget
HAVING NVL(SUM(e.salary), 0) > d.budget
ORDER BY amount_over_budget DESC;


-- ============================================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: Hornella Murerwa | ID: 28229
-- ============================================================
-- This block demonstrates scalar PL/SQL variables and a BOOLEAN variable.
-- BOOLEAN values cannot be printed directly, so the result is converted
-- to TRUE/FALSE text before calling DBMS_OUTPUT.PUT_LINE.
DECLARE
    v_course_name    VARCHAR2(100) := 'Database Management Systems';
    v_credits        NUMBER(1) := 4;
    v_semester_start DATE := DATE '2024-09-01';
    v_heavy_course   BOOLEAN := TRUE;
    v_boolean_text   VARCHAR2(5);
BEGIN
    v_heavy_course := (v_credits >= 3);

    IF v_heavy_course THEN
        v_boolean_text := 'TRUE';
    ELSE
        v_boolean_text := 'FALSE';
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Semester Start: ' ||
        UPPER(TO_CHAR(v_semester_start, 'DD-MON-RR', 'NLS_DATE_LANGUAGE=ENGLISH')));
    DBMS_OUTPUT.PUT_LINE('Heavy Course: ' || v_boolean_text);
END;
/


-- ============================================================
-- TASK B2: SELECT INTO with %TYPE
-- Student: Hornella Murerwa | ID: 28229
-- ============================================================
-- %TYPE ties each PL/SQL variable to the datatype of its table column.
-- SELECT INTO fetches course_id 110 into the variables in one row.
DECLARE
    v_course_name  courses.course_name%TYPE;
    v_instructor   courses.instructor%TYPE;
    v_credits      courses.credits%TYPE;
    v_max_students courses.max_students%TYPE;
BEGIN
    SELECT course_name, instructor, credits, max_students
      INTO v_course_name, v_instructor, v_credits, v_max_students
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


-- ============================================================
-- TASK B3: %ROWTYPE Employee Record
-- Student: Hornella Murerwa | ID: 28229
-- ============================================================
-- %ROWTYPE creates a record with the same structure as EMPLOYEES.
-- MONTHS_BETWEEN is divided by 12 and truncated to count complete years.
DECLARE
    v_employee      employees%ROWTYPE;
    v_years_worked  PLS_INTEGER;
BEGIN
    SELECT *
      INTO v_employee
      FROM employees
     WHERE employee_id = 22;

    v_years_worked := TRUNC(MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12);

    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_employee.first_name || ' ' || v_employee.last_name);
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_employee.department);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_employee.salary, 'FM999,999,990'));
    DBMS_OUTPUT.PUT_LINE('Hire Year: ' || EXTRACT(YEAR FROM v_employee.hire_date));
    DBMS_OUTPUT.PUT_LINE('Complete Years Worked: ' || v_years_worked);
END;
/


-- ============================================================
-- TASK C1: Employee Commission Checker
-- Student: Hornella Murerwa | ID: 28229
-- ============================================================
-- IF/ELSIF/ELSE is used in the exact order requested by the task.
-- NVL treats a missing commission percentage as zero for earnings.
DECLARE
    v_employee       employees%ROWTYPE;
    v_total_earnings NUMBER;
BEGIN
    SELECT *
      INTO v_employee
      FROM employees
     WHERE employee_id = 1;

    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_employee.first_name || ' ' || v_employee.last_name);

    IF v_employee.commission_pct IS NOT NULL AND v_employee.salary > 80000 THEN
        DBMS_OUTPUT.PUT_LINE('High-value manager with commission');
    ELSIF v_employee.commission_pct IS NOT NULL AND v_employee.salary <= 80000 THEN
        DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');
    ELSIF v_employee.commission_pct IS NULL AND v_employee.salary > 90000 THEN
        DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Standard employee profile');
    END IF;

    v_total_earnings := v_employee.salary +
                        (v_employee.salary * NVL(v_employee.commission_pct, 0));

    DBMS_OUTPUT.PUT_LINE('Total Potential Earnings: RWF ' ||
                         TO_CHAR(v_total_earnings, 'FM999,999,990.00'));
END;
/


-- ============================================================
-- TASK C2: Course Availability Check
-- Student: Hornella Murerwa | ID: 28229
-- ============================================================
-- The course capacity is fetched from COURSES and the current enrollment
-- is derived with COUNT from ENROLLMENTS. IF/ELSIF classifies availability.
DECLARE
    v_course_name  courses.course_name%TYPE;
    v_max_students courses.max_students%TYPE;
    v_enrolled     PLS_INTEGER;
    v_status       VARCHAR2(50);
BEGIN
    SELECT course_name, max_students
      INTO v_course_name, v_max_students
      FROM courses
     WHERE course_id = 103;

    SELECT COUNT(*)
      INTO v_enrolled
      FROM enrollments
     WHERE course_id = 103;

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
    DBMS_OUTPUT.PUT_LINE('Availability: ' || v_status);
END;
/


-- ============================================================
-- TASK C3: Student Age Check
-- Student: Hornella Murerwa | ID: 28229
-- ============================================================
-- The student's age is calculated in whole years with MONTHS_BETWEEN.
-- A separate IF handles the enrollment-year note as required.
DECLARE
    v_student students%ROWTYPE;
    v_age     PLS_INTEGER;
BEGIN
    SELECT *
      INTO v_student
      FROM students
     WHERE student_id = 1020;

    v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_student.date_of_birth) / 12);

    DBMS_OUTPUT.PUT_LINE('Student: ' || v_student.first_name || ' ' || v_student.last_name);
    DBMS_OUTPUT.PUT_LINE('Age: ' || v_age);

    IF v_age < 18 THEN
        DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');
    ELSIF v_age <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Traditional student age');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Mature student, eligible for the evening program');
    END IF;

    IF EXTRACT(YEAR FROM v_student.enrollment_date) = 2023 THEN
        DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Joined in ' || EXTRACT(YEAR FROM v_student.enrollment_date));
    END IF;
END;
/