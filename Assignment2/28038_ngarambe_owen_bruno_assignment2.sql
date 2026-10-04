-- =============================================================
-- ASSIGNMENT 2: PL/SQL Fundamentals
-- Student: Ngarambe Owen Bruno | ID: 28038
-- Database: Oracle XE 21c | Service: XEPDB1 | User: LECTURER
-- =============================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;
SET LINESIZE 220;
SET PAGESIZE 100;

-- ===========================================
-- TASK A1(a): Department summary using SQL
-- Student: Ngarambe Owen Bruno | ID: 28038
-- ===========================================
-- Start from DEPARTMENTS so that departments with no employees still appear.
-- The correlated subquery counts courses without multiplying employee rows.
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
 GROUP BY d.department_id, d.department_name, d.location
 ORDER BY total_salary_bill DESC, d.department_name;


-- ===========================================
-- TASK A1(b): Departments over budget
-- Student: Ngarambe Owen Bruno | ID: 28038
-- ===========================================
-- HAVING filters the grouped salary totals after aggregation.
SELECT d.department_name,
       d.budget,
       NVL(SUM(e.salary), 0) AS total_salary_bill,
       NVL(SUM(e.salary), 0) - d.budget AS amount_over_budget
  FROM departments d
  LEFT JOIN employees e
    ON e.department = d.department_name
 GROUP BY d.department_id, d.department_name, d.budget
HAVING NVL(SUM(e.salary), 0) > d.budget
 ORDER BY amount_over_budget DESC, d.department_name;


-- ===========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: Ngarambe Owen Bruno | ID: 28038
-- ===========================================
-- The Boolean value is converted to text because PUT_LINE cannot print it directly.
DECLARE
    v_course_name   VARCHAR2(100) := 'Database Management Systems';
    v_credits       NUMBER(1) := 4;
    v_semester_date DATE := DATE '2024-09-01';
    v_heavy_course  BOOLEAN := (v_credits >= 3);
BEGIN
    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Semester Start: ' ||
                         TO_CHAR(v_semester_date, 'DD-MON-RR'));
    DBMS_OUTPUT.PUT_LINE('Heavy Course: ' ||
                         CASE WHEN v_heavy_course THEN 'TRUE' ELSE 'FALSE' END);
END;
/


-- ===========================================
-- TASK B2: SELECT INTO and %TYPE
-- Student: Ngarambe Owen Bruno | ID: 28038
-- ===========================================
-- %TYPE keeps each variable consistent with its source column.
DECLARE
    v_course_name courses.course_name%TYPE;
    v_instructor  courses.instructor%TYPE;
    v_credits     courses.credits%TYPE;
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


-- ===========================================
-- TASK B3: Employee record using %ROWTYPE
-- Student: Ngarambe Owen Bruno | ID: 28038
-- ===========================================
-- %ROWTYPE stores every column from the selected employee row.
DECLARE
    v_employee employees%ROWTYPE;
    v_years_worked PLS_INTEGER;
BEGIN
    SELECT *
      INTO v_employee
      FROM employees
     WHERE employee_id = 22;

    v_years_worked := TRUNC(MONTHS_BETWEEN(SYSDATE,
                                           v_employee.hire_date) / 12);

    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_employee.first_name || ' ' ||
                         v_employee.last_name);
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_employee.department);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' ||
                         TO_CHAR(v_employee.salary, 'FM999,999,990.00'));
    DBMS_OUTPUT.PUT_LINE('Hire Year: ' ||
                         EXTRACT(YEAR FROM v_employee.hire_date));
    DBMS_OUTPUT.PUT_LINE('Complete Years Worked: ' || v_years_worked);
END;
/


-- ===========================================
-- TASK C1: Employee Commission Checker
-- Student: Ngarambe Owen Bruno | ID: 28038
-- ===========================================
-- IF/ELSIF/ELSE selects exactly one employee classification.
DECLARE
    v_first_name     employees.first_name%TYPE;
    v_last_name      employees.last_name%TYPE;
    v_salary         employees.salary%TYPE;
    v_commission_pct employees.commission_pct%TYPE;
    v_total_earnings NUMBER;
BEGIN
    SELECT first_name, last_name, salary, commission_pct
      INTO v_first_name, v_last_name, v_salary, v_commission_pct
      FROM employees
     WHERE employee_id = 1;

    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_first_name || ' ' || v_last_name);

    IF v_commission_pct IS NOT NULL AND v_salary > 80000 THEN
        DBMS_OUTPUT.PUT_LINE('High-value manager with commission');
    ELSIF v_commission_pct IS NOT NULL AND v_salary <= 80000 THEN
        DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');
    ELSIF v_commission_pct IS NULL AND v_salary > 90000 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Senior employee, consider adding a commission incentive');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Standard employee profile');
    END IF;

    v_total_earnings := v_salary + (v_salary * NVL(v_commission_pct, 0));
    DBMS_OUTPUT.PUT_LINE('Total Potential Earnings: RWF ' ||
                         TO_CHAR(v_total_earnings, 'FM999,999,990.00'));
END;
/


-- ===========================================
-- TASK C2: Course Availability Check
-- Student: Ngarambe Owen Bruno | ID: 28038
-- ===========================================
-- The thresholds are checked from the lowest occupancy to a full course.
DECLARE
    v_course_name  courses.course_name%TYPE;
    v_max_students courses.max_students%TYPE;
    v_enrolled     PLS_INTEGER;
    v_status       VARCHAR2(50);
BEGIN
    SELECT c.course_name,
           c.max_students,
           (SELECT COUNT(*)
              FROM enrollments e
             WHERE e.course_id = c.course_id)
      INTO v_course_name, v_max_students, v_enrolled
      FROM courses c
     WHERE c.course_id = 103;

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


-- ===========================================
-- TASK C3: Student Age Check
-- Student: Ngarambe Owen Bruno | ID: 28038
-- ===========================================
-- One condition classifies age; a separate IF reports the joining year.
DECLARE
    v_first_name      students.first_name%TYPE;
    v_last_name       students.last_name%TYPE;
    v_date_of_birth   students.date_of_birth%TYPE;
    v_enrollment_date students.enrollment_date%TYPE;
    v_age             PLS_INTEGER;
BEGIN
    SELECT first_name, last_name, date_of_birth, enrollment_date
      INTO v_first_name, v_last_name, v_date_of_birth, v_enrollment_date
      FROM students
     WHERE student_id = 1020;

    v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_date_of_birth) / 12);
    DBMS_OUTPUT.PUT_LINE('Student: ' || v_first_name || ' ' || v_last_name);
    DBMS_OUTPUT.PUT_LINE('Age: ' || v_age);

    IF v_age < 18 THEN
        DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');
    ELSIF v_age <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Traditional student age');
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Mature student, eligible for the evening program');
    END IF;

    IF EXTRACT(YEAR FROM v_enrollment_date) = 2023 THEN
        DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Joined in ' ||
                             EXTRACT(YEAR FROM v_enrollment_date));
    END IF;
END;
/


-- ===========================================
-- TASK D1: Score to Grade Conversion
-- Student: Ngarambe Owen Bruno | ID: 28038
-- ===========================================
-- A searched CASE statement checks score ranges from highest to lowest.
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
        WHEN v_score >= 90 THEN v_computed_grade := 'A';
        WHEN v_score >= 80 THEN v_computed_grade := 'B';
        WHEN v_score >= 70 THEN v_computed_grade := 'C';
        WHEN v_score >= 60 THEN v_computed_grade := 'D';
        ELSE v_computed_grade := 'F';
    END CASE;

    DBMS_OUTPUT.PUT_LINE('Score: ' || NVL(TO_CHAR(v_score), 'NULL'));
    DBMS_OUTPUT.PUT_LINE('Stored Grade: ' || NVL(v_stored_grade, 'NULL'));
    DBMS_OUTPUT.PUT_LINE('Computed Grade: ' || v_computed_grade);

    IF NVL(v_stored_grade, '#') = NVL(v_computed_grade, '#') THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' ||
                             NVL(v_stored_grade, 'NULL') || ', computed ' ||
                             v_computed_grade || ')');
    END IF;
END;
/


-- ===========================================
-- TASK D2: Department Building Codes
-- Student: Ngarambe Owen Bruno | ID: 28038
-- ===========================================
-- A simple CASE uses the department name; a CASE expression rates its budget.
DECLARE
    v_department_name departments.department_name%TYPE;
    v_budget          departments.budget%TYPE;
    v_building_code   VARCHAR2(40);
BEGIN
    SELECT department_name, budget
      INTO v_department_name, v_budget
      FROM departments
     WHERE department_name = 'Computer Science';

    CASE v_department_name
        WHEN 'Computer Science' THEN v_building_code := 'BLD-CS | ICT Wing';
        WHEN 'Mathematics' THEN v_building_code := 'BLD-MT | Science Wing';
        WHEN 'Business' THEN v_building_code := 'BLD-BS | Commerce Wing';
        WHEN 'Engineering' THEN v_building_code := 'BLD-EN | Technical Wing';
        WHEN 'Psychology' THEN v_building_code := 'BLD-PS | Humanities Wing';
        ELSE v_building_code := 'BLD-GN | General Wing';
    END CASE;

    DBMS_OUTPUT.PUT_LINE('Department: ' || v_department_name);
    DBMS_OUTPUT.PUT_LINE('Building: ' || v_building_code);
    DBMS_OUTPUT.PUT_LINE('Budget: RWF ' ||
                         TO_CHAR(v_budget, 'FM999,999,990.00'));
    DBMS_OUTPUT.PUT_LINE('Budget Status: ' ||
        CASE
            WHEN v_budget > 600000 THEN 'Well Funded'
            WHEN v_budget >= 400000 THEN 'Adequately Funded'
            ELSE 'Underfunded'
        END);
END;
/


-- ===========================================
-- TASK D3: Job Title Rank
-- Student: Ngarambe Owen Bruno | ID: 28038
-- ===========================================
-- Exact academic titles are tested before the broader text matches.
DECLARE
    v_first_name employees.first_name%TYPE;
    v_last_name  employees.last_name%TYPE;
    v_job_title  employees.job_title%TYPE;
    v_salary     employees.salary%TYPE;
    v_rank       PLS_INTEGER;
    v_rank_title VARCHAR2(30);
BEGIN
    SELECT first_name, last_name, job_title, salary
      INTO v_first_name, v_last_name, v_job_title, v_salary
      FROM employees
     WHERE employee_id = 14;

    CASE
        WHEN v_job_title = 'Full Professor' THEN
            v_rank := 1;
            v_rank_title := 'Senior Academic';
        WHEN v_job_title = 'Associate Professor' THEN
            v_rank := 2;
            v_rank_title := 'Mid Academic';
        WHEN v_job_title = 'Assistant Professor' THEN
            v_rank := 3;
            v_rank_title := 'Junior Academic';
        WHEN INSTR(v_job_title, 'Developer') > 0
          OR INSTR(v_job_title, 'Engineer') > 0 THEN
            v_rank := 4;
            v_rank_title := 'Technical Staff';
        WHEN INSTR(v_job_title, 'Admin') > 0
          OR INSTR(v_job_title, 'Coordinator') > 0 THEN
            v_rank := 5;
            v_rank_title := 'Administrative Staff';
        ELSE
            v_rank := 6;
            v_rank_title := 'General Staff';
    END CASE;

    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_first_name || ' ' || v_last_name);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_job_title);
    DBMS_OUTPUT.PUT_LINE('Rank: ' || v_rank);
    DBMS_OUTPUT.PUT_LINE('Rank Title: ' || v_rank_title);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' ||
                         TO_CHAR(v_salary, 'FM999,999,990.00'));

    IF v_rank <= 2 AND v_salary < 100000 THEN
        DBMS_OUTPUT.PUT_LINE('Promotion eligible');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
    END IF;
END;
/


-- ===========================================
-- TASK E1: Basic LOOP Tuition Fee Calculator
-- Student: Ngarambe Owen Bruno | ID: 28038
-- ===========================================
-- An ordered cursor supplies courses; the basic LOOP exits after 15 credits.
DECLARE
    CURSOR c_courses IS
        SELECT course_name, credits
          FROM courses
         WHERE course_id >= 101
         ORDER BY course_id;

    v_course_name  courses.course_name%TYPE;
    v_credits      courses.credits%TYPE;
    v_total_credits NUMBER := 0;
    v_total_tuition NUMBER := 0;
    v_cost_per_credit CONSTANT NUMBER := 150000;
BEGIN
    OPEN c_courses;
    LOOP
        FETCH c_courses INTO v_course_name, v_credits;
        EXIT WHEN c_courses%NOTFOUND OR v_total_credits >= 15;

        v_total_credits := v_total_credits + v_credits;
        v_total_tuition := v_total_tuition +
                           (v_credits * v_cost_per_credit);

        DBMS_OUTPUT.PUT_LINE('Added: ' || v_course_name || ' (' ||
            v_credits || ') | Total: ' || v_total_credits ||
            ' credits | RWF ' || TO_CHAR(v_total_tuition, 'FM999,999,990'));
    END LOOP;
    CLOSE c_courses;

    DBMS_OUTPUT.PUT_LINE('Final Total Credits: ' || v_total_credits);
    DBMS_OUTPUT.PUT_LINE('Final Tuition: RWF ' ||
                         TO_CHAR(v_total_tuition, 'FM999,999,990'));
    DBMS_OUTPUT.PUT_LINE('Average Cost Per Credit: RWF ' ||
        TO_CHAR(v_total_tuition / v_total_credits, 'FM999,999,990.00'));
END;
/


-- ===========================================
-- TASK E2: WHILE Loop Department Salary Report
-- Student: Ngarambe Owen Bruno | ID: 28038
-- ===========================================
-- BULK COLLECT loads the department rows, then WHILE processes them one by one.
DECLARE
    TYPE t_employee_record IS RECORD (
        full_name employees.first_name%TYPE,
        salary    employees.salary%TYPE
    );
    TYPE t_employee_list IS TABLE OF t_employee_record;

    v_employees       t_employee_list;
    v_index           PLS_INTEGER := 1;
    v_total_salary    NUMBER := 0;
    v_high_earners    PLS_INTEGER := 0;
    v_low_earners     PLS_INTEGER := 0;
    v_highest_salary  employees.salary%TYPE := -1;
    v_highest_name    VARCHAR2(101) := 'None';
BEGIN
    SELECT first_name || ' ' || last_name, salary
      BULK COLLECT INTO v_employees
      FROM employees
     WHERE department = 'Computer Science'
     ORDER BY employee_id;

    WHILE v_index <= v_employees.COUNT LOOP
        v_total_salary := v_total_salary + v_employees(v_index).salary;

        IF v_employees(v_index).salary > 75000 THEN
            v_high_earners := v_high_earners + 1;
        END IF;

        IF v_employees(v_index).salary < 65000 THEN
            v_low_earners := v_low_earners + 1;
        END IF;

        IF v_employees(v_index).salary > v_highest_salary THEN
            v_highest_salary := v_employees(v_index).salary;
            v_highest_name := v_employees(v_index).full_name;
        END IF;

        v_index := v_index + 1;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
    DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_employees.COUNT);
    DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' ||
                         TO_CHAR(v_total_salary, 'FM999,999,990.00'));
    DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' ||
        TO_CHAR(CASE WHEN v_employees.COUNT = 0 THEN 0
                     ELSE v_total_salary / v_employees.COUNT END,
                'FM999,999,990.00'));
    DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high_earners);
    DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low_earners);
    DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_highest_name || ' - RWF ' ||
        TO_CHAR(GREATEST(v_highest_salary, 0), 'FM999,999,990.00'));
    DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/


-- ===========================================
-- TASK E3: FOR Loop Academic Performance Table
-- Student: Ngarambe Owen Bruno | ID: 28038
-- ===========================================
-- The numeric FOR loop covers IDs 1001 through 1010 as required.
DECLARE
    v_first_name       students.first_name%TYPE;
    v_last_name        students.last_name%TYPE;
    v_gpa              students.gpa%TYPE;
    v_enrollment_count PLS_INTEGER;
    v_performance      VARCHAR2(30);
    v_course_load      VARCHAR2(20);
    v_total_printed    PLS_INTEGER := 0;
    v_summa_count      PLS_INTEGER := 0;
    v_magna_count      PLS_INTEGER := 0;
    v_cum_count        PLS_INTEGER := 0;
    v_satisfactory_count PLS_INTEGER := 0;
    v_probation_count  PLS_INTEGER := 0;
BEGIN
    FOR v_student_id IN 1001..1010 LOOP
        SELECT s.first_name,
               s.last_name,
               s.gpa,
               (SELECT COUNT(*)
                  FROM enrollments e
                 WHERE e.student_id = s.student_id)
          INTO v_first_name, v_last_name, v_gpa, v_enrollment_count
          FROM students s
         WHERE s.student_id = v_student_id;

        v_performance := CASE
            WHEN v_gpa >= 3.9 THEN 'Summa Cum Laude'
            WHEN v_gpa >= 3.7 THEN 'Magna Cum Laude'
            WHEN v_gpa >= 3.5 THEN 'Cum Laude'
            WHEN v_gpa >= 3.0 THEN 'Satisfactory'
            ELSE 'Probation'
        END;

        v_course_load := CASE
            WHEN v_enrollment_count <= 1 THEN 'Under-enrolled'
            WHEN v_enrollment_count <= 3 THEN 'Normal Load'
            ELSE 'Full Load'
        END;

        CASE v_performance
            WHEN 'Summa Cum Laude' THEN v_summa_count := v_summa_count + 1;
            WHEN 'Magna Cum Laude' THEN v_magna_count := v_magna_count + 1;
            WHEN 'Cum Laude' THEN v_cum_count := v_cum_count + 1;
            WHEN 'Satisfactory' THEN
                v_satisfactory_count := v_satisfactory_count + 1;
            ELSE v_probation_count := v_probation_count + 1;
        END CASE;

        v_total_printed := v_total_printed + 1;
        DBMS_OUTPUT.PUT_LINE(
            'ID:' || v_student_id || ' | ' ||
            RPAD(v_first_name || ' ' || v_last_name, 20) || ' | GPA:' ||
            TO_CHAR(v_gpa, 'FM0.0') || ' | ' ||
            RPAD(v_performance, 20) || ' | ' || v_course_load);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Students Printed: ' || v_total_printed);
    DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa_count);
    DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_magna_count);
    DBMS_OUTPUT.PUT_LINE('Cum Laude: ' || v_cum_count);
    DBMS_OUTPUT.PUT_LINE('Satisfactory: ' || v_satisfactory_count);
    DBMS_OUTPUT.PUT_LINE('Probation: ' || v_probation_count);
END;
/


-- ===========================================
-- TASK F1: Combined Employee Profile Report
-- Student: Ngarambe Owen Bruno | ID: 28038
-- ===========================================
-- Pay grades used here:
-- Grade 1: 100,000 and above; Grade 2: 85,000-99,999.99;
-- Grade 3: 70,000-84,999.99; Grade 4: 55,000-69,999.99;
-- Grade 5: below 55,000.
DECLARE
    v_employee              employees%ROWTYPE;
    v_years_service         NUMBER;
    v_service_status        VARCHAR2(20);
    v_pay_grade             PLS_INTEGER;
    v_raise_status          VARCHAR2(30);
    v_proposed_salary       employees.salary%TYPE;
    v_colleague_count       PLS_INTEGER := 0;
    v_highest_salary        employees.salary%TYPE := 0;
    v_more_than_tom_count   PLS_INTEGER := 0;
BEGIN
    SELECT *
      INTO v_employee
      FROM employees
     WHERE employee_id = 5;

    v_years_service := MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12;

    IF v_years_service < 2 THEN
        v_service_status := 'Probationary';
    ELSIF v_years_service <= 5 THEN
        v_service_status := 'Confirmed';
    ELSE
        v_service_status := 'Senior Staff';
    END IF;

    v_pay_grade := CASE
        WHEN v_employee.salary >= 100000 THEN 1
        WHEN v_employee.salary >= 85000 THEN 2
        WHEN v_employee.salary >= 70000 THEN 3
        WHEN v_employee.salary >= 55000 THEN 4
        ELSE 5
    END;

    IF v_years_service > 3 AND v_employee.salary < 85000 THEN
        v_raise_status := 'Raise recommended';
        v_proposed_salary := v_employee.salary * 1.10;
    ELSE
        v_raise_status := 'No raise due';
        v_proposed_salary := v_employee.salary;
    END IF;

    FOR r_colleague IN (
        SELECT employee_id, salary
          FROM employees
         WHERE department = v_employee.department
    ) LOOP
        IF r_colleague.salary > v_highest_salary THEN
            v_highest_salary := r_colleague.salary;
        END IF;

        IF r_colleague.employee_id <> v_employee.employee_id THEN
            v_colleague_count := v_colleague_count + 1;
            IF r_colleague.salary > v_employee.salary THEN
                v_more_than_tom_count := v_more_than_tom_count + 1;
            END IF;
        END IF;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('   EMPLOYEE PROFILE REPORT');
    DBMS_OUTPUT.PUT_LINE('   AUCA Staff Records System');
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_employee.first_name || ' ' ||
        v_employee.last_name || ' (ID: ' || v_employee.employee_id || ')');
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_employee.department);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_employee.job_title);
    DBMS_OUTPUT.PUT_LINE('Hire Date: ' ||
        TO_CHAR(v_employee.hire_date, 'DD-MON-RR') ||
        ' | Years of Service: ' || TO_CHAR(v_years_service, 'FM990.0'));
    DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_service_status);
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' ||
        TO_CHAR(v_employee.salary, 'FM999,999,990') ||
        ' | Pay Grade: ' || v_pay_grade);
    DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_status);
    DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' ||
        TO_CHAR(v_proposed_salary, 'FM999,999,990'));
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleague_count);
    DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' ||
        TO_CHAR(v_highest_salary, 'FM999,999,990'));
    DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' ||
                         v_more_than_tom_count);
    DBMS_OUTPUT.PUT_LINE('========================================');
END;
/


-- ===========================================
-- TASK G1: SQL version of the E2 report
-- Student: Ngarambe Owen Bruno | ID: 28038
-- ===========================================
-- Conditional aggregation produces the same summary as the WHILE loop.
SELECT COUNT(*) AS total_employees,
       SUM(salary) AS total_salary_bill,
       ROUND(AVG(salary), 2) AS average_salary,
       SUM(CASE WHEN salary > 75000 THEN 1 ELSE 0 END) AS high_earners,
       SUM(CASE WHEN salary < 65000 THEN 1 ELSE 0 END) AS low_earners,
       MAX(first_name || ' ' || last_name)
           KEEP (DENSE_RANK FIRST ORDER BY salary DESC, employee_id) AS highest_paid,
       MAX(salary) AS highest_salary
  FROM employees
 WHERE department = 'Computer Science';

