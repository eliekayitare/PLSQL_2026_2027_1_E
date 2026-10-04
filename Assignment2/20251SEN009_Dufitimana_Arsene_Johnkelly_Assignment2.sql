/* =========================================================================================
   ADVENTIST UNIVERSITY OF CENTRAL AFRICA (AUCA)
   Department of Information Technology
   Course: INSY 8311 – Database Development with PL/SQL
   Assignment 2: PL/SQL Fundamentals (Variables, Conditions and Loops)
   
   Student ID   : 20251SEN009
   Student Name : Dufitimana Arsene Johnkelly
   Branch Name  : 20251SEN009_Dufitimana_Arsene_Johnkelly_Assignment2
   Target DB    : Oracle Database (XEPDB1)
========================================================================================= */

SET SERVEROUTPUT ON;


-- =========================================================================================
-- SECTION A: SQL Recap (Plain SQL)
-- =========================================================================================

-- ===========================================
-- TASK A1(a): Multi-Department Statistics
-- Student: Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ===========================================
/*
 * Logic & Approach:
 * - Table: DEPARTMENTS d LEFT JOIN EMPLOYEES e ON d.department_name = e.department
 * - Number of employees: COUNT(e.employee_id) (returns 0 for departments with no employees).
 * - Total salary bill: NVL(SUM(e.salary), 0) handles null sums for zero-employee departments.
 * - Average salary: NVL(ROUND(AVG(e.salary), 2), 0) computes rounded average.
 * - Number of courses: Scalar correlated subquery (SELECT COUNT(*) FROM courses c WHERE c.department = d.department_name)
 *   avoids a Cartesian product between employees and courses within the same department.
 * - Sorting: ORDER BY total_salary_bill DESC (highest total salary first).
 */
SELECT 
    d.department_name,
    d.location,
    COUNT(e.employee_id) AS num_employees,
    NVL(SUM(e.salary), 0) AS total_salary_bill,
    NVL(ROUND(AVG(e.salary), 2), 0) AS avg_salary,
    (
        SELECT COUNT(*)
        FROM courses c
        WHERE c.department = d.department_name
    ) AS num_courses
FROM departments d
LEFT JOIN employees e ON d.department_name = e.department
GROUP BY d.department_id, d.department_name, d.location
ORDER BY total_salary_bill DESC;


-- ===========================================
-- TASK A1(b): Over-Budget Departments Filter
-- Student: Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ===========================================
/*
 * Logic & Approach:
 * - Tables: DEPARTMENTS d JOIN EMPLOYEES e ON d.department_name = e.department
 * - Grouping: GROUP BY d.department_id, d.department_name, d.budget
 * - Aggregation: SUM(e.salary) calculates the total salary expenditure.
 * - Post-filter: HAVING SUM(e.salary) > d.budget isolates departments whose payroll exceeds their budget.
 * - Projection: department_name, budget, total_salary_bill, and (total_salary_bill - budget) AS amount_over_budget.
 */
SELECT 
    d.department_name,
    d.budget,
    SUM(e.salary) AS total_salary_bill,
    (SUM(e.salary) - d.budget) AS amount_over_budget
FROM departments d
JOIN employees e ON d.department_name = e.department
GROUP BY d.department_id, d.department_name, d.budget
HAVING SUM(e.salary) > d.budget;


-- =========================================================================================
-- SECTION B: Variables, %TYPE, %ROWTYPE and DBMS_OUTPUT
-- =========================================================================================

-- ===========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ===========================================
/*
 * Logic & Approach:
 * - Declares scalar variables of distinct types (VARCHAR2, NUMBER, DATE, BOOLEAN).
 * - Dynamically queries course_name and credits from the COURSES table to avoid hardcoded values.
 * - Initializes the DATE variable to DATE '2024-09-01'.
 * - Evaluates the BOOLEAN condition (credits >= 3) and converts it to text ('TRUE'/'FALSE')
 *   for formatted display via DBMS_OUTPUT.PUT_LINE.
 */
DECLARE
    v_course_name    VARCHAR2(100);
    v_credits        NUMBER(1);
    v_semester_start DATE := DATE '2024-09-01';
    v_is_heavy       BOOLEAN;
    v_heavy_text     VARCHAR2(10);
BEGIN
    SELECT course_name, credits
    INTO v_course_name, v_credits
    FROM courses
    WHERE course_name = 'Database Management Systems';

    v_is_heavy := (v_credits >= 3);

    IF v_is_heavy THEN
        v_heavy_text := 'TRUE';
    ELSE
        v_heavy_text := 'FALSE';
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_semester_start, 'DD-MON-YY'));
    DBMS_OUTPUT.PUT_LINE('Heavy Course: ' || v_heavy_text);
END;
/


-- ===========================================
-- TASK B2: SELECT INTO with %TYPE Anchoring
-- Student: Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ===========================================
/*
 * Logic & Approach:
 * - Anchors variable data types to table column definitions using %TYPE (e.g., courses.course_name%TYPE).
 * - Fetches course record with course_id = 110 (Machine Learning) using SELECT INTO.
 * - Evaluates seat capacity with an IF condition (max_students <= 25) to print a limited seats warning.
 */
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
    DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max_students);

    IF v_max_students <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Limited seats available!');
    END IF;
END;
/


-- ===========================================
-- TASK B3: Record %ROWTYPE and Years of Service
-- Student: Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ===========================================
/*
 * Logic & Approach:
 * - Declares a composite record variable using employees%ROWTYPE to capture the entire row for employee 22.
 * - Extracts hire year using EXTRACT(YEAR FROM v_emp.hire_date).
 * - Calculates complete years worked using TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12).
 * - Outputs formatted employee details and service tenure.
 */
DECLARE
    v_emp   employees%ROWTYPE;
    v_years NUMBER;
BEGIN
    SELECT *
    INTO v_emp
    FROM employees
    WHERE employee_id = 22;

    v_years := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12);

    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name);
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, 'FM999,999,990.00'));
    DBMS_OUTPUT.PUT_LINE('Hire Year: ' || EXTRACT(YEAR FROM v_emp.hire_date));
    DBMS_OUTPUT.PUT_LINE('Years of Service: ' || v_years || ' complete years');
END;
/


-- =========================================================================================
-- SECTION C: IF / ELSIF / ELSE Conditions
-- =========================================================================================

-- ===========================================
-- TASK C1: Employee Commission Checker
-- Student: Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ===========================================
/*
 * Logic & Approach:
 * - Fetches salary and commission_pct for employee_id = 1 into %TYPE variables.
 * - Evaluates multi-branch IF/ELSIF/ELSE conditions combining null checks and salary thresholds.
 * - Calculates total potential earnings: salary + (salary * NVL(commission_pct, 0)).
 * - Displays the employee profile classification and compensation summary.
 */
DECLARE
    v_first_name     employees.first_name%TYPE;
    v_last_name      employees.last_name%TYPE;
    v_salary         employees.salary%TYPE;
    v_commission_pct employees.commission_pct%TYPE;
    v_total_earnings NUMBER;
    v_status_msg     VARCHAR2(100);
BEGIN
    SELECT first_name, last_name, salary, commission_pct
    INTO v_first_name, v_last_name, v_salary, v_commission_pct
    FROM employees
    WHERE employee_id = 1;

    IF v_commission_pct IS NOT NULL AND v_salary > 80000 THEN
        v_status_msg := 'High-value manager with commission';
    ELSIF v_commission_pct IS NOT NULL AND v_salary <= 80000 THEN
        v_status_msg := 'Manager with commission, standard tier';
    ELSIF v_commission_pct IS NULL AND v_salary > 90000 THEN
        v_status_msg := 'Senior employee, consider adding a commission incentive';
    ELSE
        v_status_msg := 'Standard employee profile';
    END IF;

    v_total_earnings := v_salary + (v_salary * NVL(v_commission_pct, 0));

    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_first_name || ' ' || v_last_name);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_salary, 'FM999,999,990.00'));
    DBMS_OUTPUT.PUT_LINE('Commission %: ' || NVL(TO_CHAR(v_commission_pct * 100), 'None'));
    DBMS_OUTPUT.PUT_LINE('Classification: ' || v_status_msg);
    DBMS_OUTPUT.PUT_LINE('Total Potential Earnings: RWF ' || TO_CHAR(v_total_earnings, 'FM999,999,990.00'));
END;
/


-- ===========================================
-- TASK C2: Course Availability Check
-- Student: Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ===========================================
/*
 * Logic & Approach:
 * - Fetches course_name and max_students for course_id = 103 (PL/SQL Programming).
 * - Counts active student enrollments for that course from ENROLLMENTS using COUNT(*).
 * - Determines availability status using IF/ELSIF ladder comparing current enrollment against capacity percentages:
 *     1. enrolled < 50% capacity  -> 'Open, plenty of seats available'
 *     2. 50% <= enrolled <= 80%   -> 'Filling up, limited seats'
 *     3. 80% < enrolled < 100%    -> 'Almost full, enroll soon'
 *     4. enrolled >= 100%         -> 'FULL, enrollment closed'
 */
DECLARE
    v_course_name  courses.course_name%TYPE;
    v_max_students courses.max_students%TYPE;
    v_enrolled     NUMBER;
    v_status       VARCHAR2(100);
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
    ELSIF v_enrolled >= v_max_students * 0.5 AND v_enrolled <= v_max_students * 0.8 THEN
        v_status := 'Filling up, limited seats';
    ELSIF v_enrolled > v_max_students * 0.8 AND v_enrolled < v_max_students THEN
        v_status := 'Almost full, enroll soon';
    ELSE
        v_status := 'FULL, enrollment closed';
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Maximum Capacity: ' || v_max_students);
    DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);
    DBMS_OUTPUT.PUT_LINE('Availability Status: ' || v_status);
END;
/


-- ===========================================
-- TASK C3: Student Age and Cohort Check
-- Student: Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ===========================================
/*
 * Logic & Approach:
 * - Fetches name, date_of_birth, and enrollment_date for student_id = 1020 (Tom Clark).
 * - Computes age in whole years using TRUNC(MONTHS_BETWEEN(SYSDATE, date_of_birth) / 12).
 * - Uses primary IF/ELSIF/ELSE to categorize age:
 *     1. age < 18        -> 'Minor student, parental consent required'
 *     2. 18 <= age <= 25 -> 'Traditional student age'
 *     3. age > 25        -> 'Mature student, eligible for the evening program'
 * - Uses a separate secondary IF block to classify the student's enrollment year cohort.
 */
DECLARE
    v_first_name      students.first_name%TYPE;
    v_last_name       students.last_name%TYPE;
    v_dob             students.date_of_birth%TYPE;
    v_enrollment_date students.enrollment_date%TYPE;
    v_age             NUMBER;
    v_enrollment_year NUMBER;
BEGIN
    SELECT first_name, last_name, date_of_birth, enrollment_date
    INTO v_first_name, v_last_name, v_dob, v_enrollment_date
    FROM students
    WHERE student_id = 1020;

    v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_dob) / 12);
    v_enrollment_year := EXTRACT(YEAR FROM v_enrollment_date);

    DBMS_OUTPUT.PUT_LINE('Student: ' || v_first_name || ' ' || v_last_name);
    DBMS_OUTPUT.PUT_LINE('Calculated Age: ' || v_age || ' years');

    IF v_age < 18 THEN
        DBMS_OUTPUT.PUT_LINE('Age Category: Minor student, parental consent required');
    ELSIF v_age >= 18 AND v_age <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Age Category: Traditional student age');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Age Category: Mature student, eligible for the evening program');
    END IF;

    IF v_enrollment_year = 2023 THEN
        DBMS_OUTPUT.PUT_LINE('Cohort Note: First-year cohort (2023)');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Cohort Note: Joined in ' || v_enrollment_year);
    END IF;
END;
/
