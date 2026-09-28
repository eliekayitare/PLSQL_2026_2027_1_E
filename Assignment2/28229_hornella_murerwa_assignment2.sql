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


-- ============================================================
-- TASK D1: Score to Grade Conversion
-- Student: Hornella Murerwa | ID: 28229
-- ============================================================
-- A searched CASE statement converts the numeric score to a grade.
-- NVL is used only for the final comparison so a NULL stored grade can
-- be compared meaningfully with the text 'Not yet graded'.
DECLARE
    v_score          enrollments.score%TYPE;
    v_stored_grade   enrollments.grade%TYPE;
    v_computed_grade VARCHAR2(20);
BEGIN
    SELECT score, grade
      INTO v_score, v_stored_grade
      FROM enrollments
     WHERE enrollment_id = 5;

    CASE
        WHEN v_score IS NULL THEN v_computed_grade := 'Not yet graded';
        WHEN v_score >= 90   THEN v_computed_grade := 'A';
        WHEN v_score >= 80   THEN v_computed_grade := 'B';
        WHEN v_score >= 70   THEN v_computed_grade := 'C';
        WHEN v_score >= 60   THEN v_computed_grade := 'D';
        ELSE                      v_computed_grade := 'F';
    END CASE;

    DBMS_OUTPUT.PUT_LINE('Score: ' || NVL(TO_CHAR(v_score), 'NULL'));
    DBMS_OUTPUT.PUT_LINE('Stored Grade: ' || NVL(v_stored_grade, 'NULL'));
    DBMS_OUTPUT.PUT_LINE('Computed Grade: ' || v_computed_grade);

    IF NVL(v_stored_grade, 'Not yet graded') = v_computed_grade THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' ||
                             NVL(v_stored_grade, 'NULL') ||
                             ', computed ' || v_computed_grade || ')');
    END IF;
END;
/


-- ============================================================
-- TASK D2: Department Building Codes
-- Student: Hornella Murerwa | ID: 28229
-- ============================================================
-- A simple CASE is used for the department-name mapping.
-- A separate CASE expression assigns the budget status.
DECLARE
    v_department    departments%ROWTYPE;
    v_building_code VARCHAR2(40);
    v_budget_status VARCHAR2(30);
BEGIN
    SELECT *
      INTO v_department
      FROM departments
     WHERE department_name = 'Computer Science';

    v_building_code := CASE v_department.department_name
        WHEN 'Computer Science' THEN 'BLD-CS | ICT Wing'
        WHEN 'Mathematics'      THEN 'BLD-MT | Science Wing'
        WHEN 'Business'         THEN 'BLD-BS | Commerce Wing'
        WHEN 'Engineering'      THEN 'BLD-EN | Technical Wing'
        WHEN 'Psychology'       THEN 'BLD-PS | Humanities Wing'
        ELSE                         'BLD-GN | General Wing'
    END;

    v_budget_status := CASE
        WHEN v_department.budget > 600000 THEN 'Well Funded'
        WHEN v_department.budget >= 400000 THEN 'Adequately Funded'
        ELSE 'Underfunded'
    END;

    DBMS_OUTPUT.PUT_LINE('Department: ' || v_department.department_name);
    DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_building_code);
    DBMS_OUTPUT.PUT_LINE('Budget: RWF ' || TO_CHAR(v_department.budget, 'FM999,999,990'));
    DBMS_OUTPUT.PUT_LINE('Budget Status: ' || v_budget_status);
END;
/


-- ============================================================
-- TASK D3: Job Title Rank
-- Student: Hornella Murerwa | ID: 28229
-- ============================================================
-- A searched CASE handles exact academic titles and pattern matching for
-- technical and administrative roles. A separate IF checks promotion rules.
DECLARE
    v_employee   employees%ROWTYPE;
    v_rank_no    PLS_INTEGER;
    v_rank_title VARCHAR2(30);
BEGIN
    SELECT *
      INTO v_employee
      FROM employees
     WHERE employee_id = 14;

    CASE
        WHEN v_employee.job_title = 'Full Professor' THEN
            v_rank_no := 1;
            v_rank_title := 'Senior Academic';
        WHEN v_employee.job_title = 'Associate Professor' THEN
            v_rank_no := 2;
            v_rank_title := 'Mid Academic';
        WHEN v_employee.job_title = 'Assistant Professor' THEN
            v_rank_no := 3;
            v_rank_title := 'Junior Academic';
        WHEN UPPER(v_employee.job_title) LIKE '%DEVELOPER%'
          OR UPPER(v_employee.job_title) LIKE '%ENGINEER%' THEN
            v_rank_no := 4;
            v_rank_title := 'Technical Staff';
        WHEN UPPER(v_employee.job_title) LIKE '%ADMIN%'
          OR UPPER(v_employee.job_title) LIKE '%COORDINATOR%' THEN
            v_rank_no := 5;
            v_rank_title := 'Administrative Staff';
        ELSE
            v_rank_no := 6;
            v_rank_title := 'General Staff';
    END CASE;

    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_employee.first_name || ' ' || v_employee.last_name);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_employee.job_title);
    DBMS_OUTPUT.PUT_LINE('Rank Number: ' || v_rank_no);
    DBMS_OUTPUT.PUT_LINE('Rank Title: ' || v_rank_title);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_employee.salary, 'FM999,999,990'));

    IF v_rank_no <= 2 AND v_employee.salary < 100000 THEN
        DBMS_OUTPUT.PUT_LINE('Promotion eligible');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
    END IF;
END;
/