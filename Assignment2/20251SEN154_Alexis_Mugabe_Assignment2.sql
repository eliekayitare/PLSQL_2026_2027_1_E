/*
===============================================================
NAME: Alexis Mugabe
STUDENT ID: 20251SEN154
Branch name: 20251SEN154_Alexis_Mugabe_Assignment2
AUCA DATABASE ASSIGNMENT2
PL/SQL / SQL TASKS - SECTIONS A TO G
===============================================================

Purpose:
This file contains the question number, a short explanation,
and the SQL/PLSQL solution for each task.

IMPORTANT:
1. Run this file after the STUDENTS, COURSES, ENROLLMENTS,
   EMPLOYEES and DEPARTMENTS tables and their data have been created.
2. In Oracle SQL Developer, use "Run Script (F5)".
3. DBMS_OUTPUT must be enabled for the PL/SQL sections.
===============================================================
*/

SET SERVEROUTPUT ON SIZE UNLIMITED;
SET LINESIZE 200;
SET PAGESIZE 100;

/*
===============================================================
SECTION A - SQL RECAP
===============================================================
*/

/*
---------------------------------------------------------------
A1(a) - Department summary
Question:
For every department, show department name, location, number
of employees, total salary bill, average salary rounded to 2
decimal places, and number of courses offered.

Requirements:
- Match EMPLOYEES.department and COURSES.department to
  DEPARTMENTS.department_name.
- Departments with no employees/courses must still appear.
- Use LEFT JOIN for employees.
- Use a correlated subquery for course count.
- Order by total salary bill, highest first.

Explanation:
The LEFT JOIN keeps every department even when it has no
employees. The course count is calculated independently with a
correlated subquery so employee rows do not multiply course rows.
*/

PROMPT ===============================================================
PROMPT A1(a) - Department Summary
PROMPT ===============================================================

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
ORDER BY total_salary_bill DESC;


/*
---------------------------------------------------------------
A1(b) - Departments over budget
Question:
Using GROUP BY and HAVING, list only departments whose total
salary bill is greater than their budget.

Explanation:
GROUP BY calculates one salary total for each department.
HAVING filters the grouped result after SUM has been calculated.
*/

PROMPT ===============================================================
PROMPT A1(b) - Departments Over Budget
PROMPT ===============================================================

SELECT
    d.department_name,
    d.budget,
    NVL(SUM(e.salary), 0) AS total_salary_bill,
    NVL(SUM(e.salary), 0) - d.budget AS amount_over_budget
FROM departments d
LEFT JOIN employees e
    ON e.department = d.department_name
GROUP BY
    d.department_name,
    d.budget
HAVING NVL(SUM(e.salary), 0) > d.budget
ORDER BY amount_over_budget DESC;


/*
README EXPLANATION FOR A1(b):
Joining EMPLOYEES and COURSES directly in the same grouped query
can multiply rows because one department can have many employees
and many courses. This creates duplicate combinations and can
make employee counts and salary totals incorrect. The correlated
subquery in A1(a) calculates the course count independently.
*/


/*
===============================================================
SECTION B - VARIABLES, %TYPE, %ROWTYPE AND DBMS_OUTPUT
===============================================================
*/

/*
---------------------------------------------------------------
B1 - Variables and DBMS_OUTPUT
Question:
Declare and initialize:
- course name
- credits
- semester start date
- BOOLEAN for whether credits are 3 or more

Expected values:
Course: Database Management Systems
Credits: 4
Semester Start: 01-SEP-24
Heavy Course: TRUE

Explanation:
Oracle DBMS_OUTPUT.PUT_LINE cannot print BOOLEAN directly,
so the BOOLEAN is converted into TRUE/FALSE text first.
*/

PROMPT ===============================================================
PROMPT B1 - Variables, Initialization and DBMS_OUTPUT
PROMPT ===============================================================

DECLARE
    v_course_name   VARCHAR2(100) := 'Database Management Systems';
    v_credits       NUMBER(1) := 4;
    v_semester_date DATE := DATE '2024-09-01';
    v_heavy_course  BOOLEAN;

    v_heavy_text    VARCHAR2(5);
BEGIN
    IF v_credits >= 3 THEN
        v_heavy_course := TRUE;
        v_heavy_text := 'TRUE';
    ELSE
        v_heavy_course := FALSE;
        v_heavy_text := 'FALSE';
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE(
        'Semester Start: ' || TO_CHAR(v_semester_date, 'DD-MON-YY')
    );
    DBMS_OUTPUT.PUT_LINE('Heavy Course: ' || v_heavy_text);
END;
/


/*
---------------------------------------------------------------
B2 - SELECT INTO and %TYPE
Question:
Fetch course_id 110 and print course name, instructor, credits
and max_students. If max_students <= 25, print the limited-seats
message.

Explanation:
%TYPE makes each PL/SQL variable use the same datatype as the
corresponding database column.
*/

PROMPT ===============================================================
PROMPT B2 - SELECT INTO and %TYPE
PROMPT ===============================================================

DECLARE
    v_course_name  courses.course_name%TYPE;
    v_instructor   courses.instructor%TYPE;
    v_credits      courses.credits%TYPE;
    v_max_students courses.max_students%TYPE;
BEGIN
    SELECT
        course_name,
        instructor,
        credits,
        max_students
    INTO
        v_course_name,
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


/*
---------------------------------------------------------------
B3 - %ROWTYPE
Question:
Fetch employee_id 22 into an employees%ROWTYPE variable.
Print full name, department, salary, hire year and complete
years worked.

Explanation:
%ROWTYPE creates a record containing all columns of the
EMPLOYEES table.
*/

PROMPT ===============================================================
PROMPT B3 - %ROWTYPE Employee Record
PROMPT ===============================================================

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
        'Name: ' || v_employee.first_name || ' ' || v_employee.last_name
    );
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_employee.department);
    DBMS_OUTPUT.PUT_LINE(
        'Salary: RWF ' || TO_CHAR(v_employee.salary, '999,999')
    );
    DBMS_OUTPUT.PUT_LINE(
        'Hire Year: ' || EXTRACT(YEAR FROM v_employee.hire_date)
    );
    DBMS_OUTPUT.PUT_LINE('Complete Years Worked: ' || v_years);
END;
/


/*
===============================================================
SECTION C - IF / ELSIF / ELSE
===============================================================
*/

/*
---------------------------------------------------------------
C1 - Employee Commission Checker
Question:
Fetch employee_id 1 and use IF/ELSIF/ELSE to classify the
employee according to commission and salary.

Also calculate:
salary + (salary * NVL(commission_pct, 0))
*/

PROMPT ===============================================================
PROMPT C1 - Employee Commission Checker
PROMPT ===============================================================

DECLARE
    v_salary         employees.salary%TYPE;
    v_commission_pct employees.commission_pct%TYPE;
    v_total_earnings NUMBER;
BEGIN
    SELECT salary, commission_pct
    INTO v_salary, v_commission_pct
    FROM employees
    WHERE employee_id = 1;

    IF v_commission_pct IS NOT NULL AND v_salary > 80000 THEN
        DBMS_OUTPUT.PUT_LINE('High-value manager with commission');
    ELSIF v_commission_pct IS NOT NULL AND v_salary <= 80000 THEN
        DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');
    ELSIF v_commission_pct IS NULL AND v_salary > 90000 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Senior employee, consider adding a commission incentive'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Standard employee profile');
    END IF;

    v_total_earnings :=
        v_salary + (v_salary * NVL(v_commission_pct, 0));

    DBMS_OUTPUT.PUT_LINE(
        'Total Potential Earnings: RWF ' ||
        TO_CHAR(v_total_earnings, '999,999.99')
    );
END;
/


/*
---------------------------------------------------------------
C2 - Course Availability Check
Question:
Fetch course_id 103, count enrolled students, and use IF/ELSIF
to determine availability based on max_students.

Explanation:
The percentage limits are calculated using the course capacity.
*/

PROMPT ===============================================================
PROMPT C2 - Course Availability Check
PROMPT ===============================================================

DECLARE
    v_course_name courses.course_name%TYPE;
    v_max_students courses.max_students%TYPE;
    v_enrolled NUMBER;
    v_status VARCHAR2(50);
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


/*
---------------------------------------------------------------
C3 - Student Age Check
Question:
Fetch student_id 1020 (Tom Clark), calculate age in whole years,
then use IF/ELSIF/ELSE to classify the student.

Also:
- If enrollment year is 2023, print First-year cohort (2023).
- Otherwise print Joined in [year].

Explanation:
TRUNC(MONTHS_BETWEEN(SYSDATE, date_of_birth) / 12) gives complete
years of age.
*/

PROMPT ===============================================================
PROMPT C3 - Student Age Check
PROMPT ===============================================================

DECLARE
    v_first_name      students.first_name%TYPE;
    v_last_name       students.last_name%TYPE;
    v_date_of_birth   students.date_of_birth%TYPE;
    v_enrollment_date students.enrollment_date%TYPE;
    v_age             NUMBER;
BEGIN
    SELECT
        first_name,
        last_name,
        date_of_birth,
        enrollment_date
    INTO
        v_first_name,
        v_last_name,
        v_date_of_birth,
        v_enrollment_date
    FROM students
    WHERE student_id = 1020;

    v_age := TRUNC(
        MONTHS_BETWEEN(SYSDATE, v_date_of_birth) / 12
    );

    DBMS_OUTPUT.PUT_LINE(
        'Student: ' || v_first_name || ' ' || v_last_name
    );
    DBMS_OUTPUT.PUT_LINE('Age: ' || v_age);

    IF v_age < 18 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Minor student, parental consent required'
        );
    ELSIF v_age <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Traditional student age');
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Mature student, eligible for the evening program'
        );
    END IF;

    IF EXTRACT(YEAR FROM v_enrollment_date) = 2023 THEN
        DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Joined in ' || EXTRACT(YEAR FROM v_enrollment_date)
        );
    END IF;
END;
/


/*
===============================================================
SECTION D - CASE STATEMENTS AND EXPRESSIONS
===============================================================
*/

/*
---------------------------------------------------------------
D1 - Score to Grade Conversion
Question:
Fetch enrollment_id 5, convert the score to a letter grade using
a searched CASE, and compare the computed grade with the stored
grade.

Explanation:
A searched CASE tests conditions such as score >= 90.
*/

PROMPT ===============================================================
PROMPT D1 - Score to Grade Conversion
PROMPT ===============================================================

DECLARE
    v_score        enrollments.score%TYPE;
    v_stored_grade enrollments.grade%TYPE;
    v_computed     VARCHAR2(20);
BEGIN
    SELECT score, grade
    INTO v_score, v_stored_grade
    FROM enrollments
    WHERE enrollment_id = 5;

    v_computed :=
        CASE
            WHEN v_score IS NULL THEN 'Not yet graded'
            WHEN v_score >= 90 THEN 'A'
            WHEN v_score >= 80 THEN 'B'
            WHEN v_score >= 70 THEN 'C'
            WHEN v_score >= 60 THEN 'D'
            ELSE 'F'
        END;

    DBMS_OUTPUT.PUT_LINE('Score: ' || NVL(TO_CHAR(v_score), 'NULL'));
    DBMS_OUTPUT.PUT_LINE('Stored Grade: ' || NVL(v_stored_grade, 'NULL'));
    DBMS_OUTPUT.PUT_LINE('Computed Grade: ' || v_computed);

    IF NVL(v_stored_grade, 'X') = v_computed THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Grade match: NO (stored ' ||
            NVL(v_stored_grade, 'NULL') ||
            ', computed ' ||
            v_computed || ')'
        );
    END IF;
END;
/


/*
---------------------------------------------------------------
D2 - Department Building Codes
Question:
Fetch Computer Science and use a simple CASE to assign its
building code. Then use a CASE expression for budget status.

Budget:
- Above 600,000 = Well Funded
- 400,000 to 600,000 = Adequately Funded
- Below 400,000 = Underfunded
*/

PROMPT ===============================================================
PROMPT D2 - Department Building Codes
PROMPT ===============================================================

DECLARE
    v_department_name departments.department_name%TYPE;
    v_location        departments.location%TYPE;
    v_budget          departments.budget%TYPE;
    v_building_code   VARCHAR2(50);
    v_budget_status   VARCHAR2(30);
BEGIN
    SELECT department_name, location, budget
    INTO v_department_name, v_location, v_budget
    FROM departments
    WHERE department_name = 'Computer Science';

    v_building_code :=
        CASE v_department_name
            WHEN 'Computer Science' THEN 'BLD-CS | ICT Wing'
            WHEN 'Mathematics' THEN 'BLD-MT | Science Wing'
            WHEN 'Business' THEN 'BLD-BS | Commerce Wing'
            WHEN 'Engineering' THEN 'BLD-EN | Technical Wing'
            WHEN 'Psychology' THEN 'BLD-PS | Humanities Wing'
            ELSE 'BLD-GN | General Wing'
        END;

    v_budget_status :=
        CASE
            WHEN v_budget > 600000 THEN 'Well Funded'
            WHEN v_budget >= 400000 THEN 'Adequately Funded'
            ELSE 'Underfunded'
        END;

    DBMS_OUTPUT.PUT_LINE('Department: ' || v_department_name);
    DBMS_OUTPUT.PUT_LINE('Location: ' || v_location);
    DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_building_code);
    DBMS_OUTPUT.PUT_LINE(
        'Budget: RWF ' || TO_CHAR(v_budget, '999,999')
    );
    DBMS_OUTPUT.PUT_LINE('Budget Status: ' || v_budget_status);
END;
/


/*
---------------------------------------------------------------
D3 - Job Title Rank
Question:
Fetch employee_id 14 (Nina). Use a searched CASE to assign
rank number and rank title.

Then:
- Rank 2 or better AND salary below 100,000 -> Promotion eligible
- Otherwise -> Not eligible for promotion yet
*/

PROMPT ===============================================================
PROMPT D3 - Job Title Rank
PROMPT ===============================================================

DECLARE
    v_first_name employees.first_name%TYPE;
    v_last_name  employees.last_name%TYPE;
    v_job_title  employees.job_title%TYPE;
    v_salary     employees.salary%TYPE;
    v_rank_no    NUMBER;
    v_rank_title VARCHAR2(30);
BEGIN
    SELECT first_name, last_name, job_title, salary
    INTO v_first_name, v_last_name, v_job_title, v_salary
    FROM employees
    WHERE employee_id = 14;

    CASE
        WHEN v_job_title = 'Full Professor' THEN
            v_rank_no := 1;
            v_rank_title := 'Senior Academic';

        WHEN v_job_title = 'Associate Professor' THEN
            v_rank_no := 2;
            v_rank_title := 'Mid Academic';

        WHEN v_job_title = 'Assistant Professor' THEN
            v_rank_no := 3;
            v_rank_title := 'Junior Academic';

        WHEN INSTR(v_job_title, 'Developer') > 0
          OR INSTR(v_job_title, 'Engineer') > 0 THEN
            v_rank_no := 4;
            v_rank_title := 'Technical Staff';

        WHEN INSTR(v_job_title, 'Admin') > 0
          OR INSTR(v_job_title, 'Coordinator') > 0 THEN
            v_rank_no := 5;
            v_rank_title := 'Administrative Staff';

        ELSE
            v_rank_no := 6;
            v_rank_title := 'General Staff';
    END CASE;

    DBMS_OUTPUT.PUT_LINE(
        'Employee: ' || v_first_name || ' ' || v_last_name
    );
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_job_title);
    DBMS_OUTPUT.PUT_LINE('Rank Number: ' || v_rank_no);
    DBMS_OUTPUT.PUT_LINE('Rank Title: ' || v_rank_title);
    DBMS_OUTPUT.PUT_LINE(
        'Salary: RWF ' || TO_CHAR(v_salary, '999,999')
    );

    IF v_rank_no <= 2 AND v_salary < 100000 THEN
        DBMS_OUTPUT.PUT_LINE('Promotion eligible');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
    END IF;
END;
/


/*
===============================================================
SECTION E - LOOPS
===============================================================
*/

/*
---------------------------------------------------------------
E1 - Basic LOOP: Tuition Fee Calculator
Question:
Tuition = RWF 150,000 per credit.
Start with course_id 101 and process courses in course_id order.
Stop when total credits reach 15 or more.

Explanation:
A basic LOOP is used with EXIT WHEN.
*/

PROMPT ===============================================================
PROMPT E1 - Basic LOOP: Tuition Fee Calculator
PROMPT ===============================================================

DECLARE
    v_course_id     courses.course_id%TYPE := 101;
    v_course_name   courses.course_name%TYPE;
    v_credits       courses.credits%TYPE;
    v_total_credits NUMBER := 0;
    v_total_tuition NUMBER := 0;
    v_tuition       NUMBER;
BEGIN
    LOOP
        SELECT course_name, credits
        INTO v_course_name, v_credits
        FROM courses
        WHERE course_id = v_course_id;

        v_tuition := v_credits * 150000;
        v_total_credits := v_total_credits + v_credits;
        v_total_tuition := v_total_tuition + v_tuition;

        DBMS_OUTPUT.PUT_LINE(
            'Added: ' || v_course_name ||
            ' (' || v_credits || ')' ||
            ' | Total: ' || v_total_credits ||
            ' credits | RWF ' ||
            TO_CHAR(v_total_tuition, '999,999')
        );

        EXIT WHEN v_total_credits >= 15;

        v_course_id := v_course_id + 1;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE(
        'Final Total Credits: ' || v_total_credits
    );
    DBMS_OUTPUT.PUT_LINE(
        'Final Tuition: RWF ' ||
        TO_CHAR(v_total_tuition, '999,999')
    );
    DBMS_OUTPUT.PUT_LINE(
        'Average Cost Per Credit: RWF ' ||
        TO_CHAR(v_total_tuition / v_total_credits, '999,999.00')
    );
END;
/


/*
---------------------------------------------------------------
E2 - WHILE Loop: Department Salary Report
Question:
Process every employee in Computer Science.
Calculate:
- total employees
- total salary bill
- average salary
- high earners (> 75,000)
- low earners (< 65,000)
- highest-paid employee

The report must agree with A1(a).

Explanation:
An explicit cursor is opened and rows are fetched. The WHILE loop
continues while the cursor contains another employee.
*/

PROMPT ===============================================================
PROMPT E2 - WHILE Loop: Department Salary Report
PROMPT ===============================================================

DECLARE
    CURSOR c_employees IS
        SELECT employee_id, first_name, last_name, salary
        FROM employees
        WHERE department = 'Computer Science'
        ORDER BY employee_id;

    v_employee_id employees.employee_id%TYPE;
    v_first_name  employees.first_name%TYPE;
    v_last_name   employees.last_name%TYPE;
    v_salary      employees.salary%TYPE;

    v_total_employees NUMBER := 0;
    v_total_salary    NUMBER := 0;
    v_high_earners    NUMBER := 0;
    v_low_earners     NUMBER := 0;
    v_highest_salary  NUMBER := 0;
    v_highest_name    VARCHAR2(101) := 'N/A';
BEGIN
    OPEN c_employees;

    FETCH c_employees
    INTO v_employee_id, v_first_name, v_last_name, v_salary;

    WHILE c_employees%FOUND LOOP

        v_total_employees := v_total_employees + 1;
        v_total_salary := v_total_salary + NVL(v_salary, 0);

        IF v_salary > 75000 THEN
            v_high_earners := v_high_earners + 1;
        END IF;

        IF v_salary < 65000 THEN
            v_low_earners := v_low_earners + 1;
        END IF;

        IF v_salary > v_highest_salary THEN
            v_highest_salary := v_salary;
            v_highest_name := v_first_name || ' ' || v_last_name;
        END IF;

        FETCH c_employees
        INTO v_employee_id, v_first_name, v_last_name, v_salary;
    END LOOP;

    CLOSE c_employees;

    DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
    DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_total_employees);
    DBMS_OUTPUT.PUT_LINE(
        'Total Salary Bill: RWF ' ||
        TO_CHAR(v_total_salary, '999,999')
    );
    DBMS_OUTPUT.PUT_LINE(
        'Average Salary: RWF ' ||
        TO_CHAR(v_total_salary / v_total_employees, '999,999.00')
    );
    DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high_earners);
    DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low_earners);
    DBMS_OUTPUT.PUT_LINE(
        'Highest Paid: ' || v_highest_name ||
        ' - RWF ' || TO_CHAR(v_highest_salary, '999,999')
    );
    DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/


/*
---------------------------------------------------------------
E3 - FOR Loop: Academic Performance Table
Question:
Use a numeric FOR loop from student IDs 1001 to 1010.
Fetch name and GPA, count enrollments, and assign:
GPA:
- >= 3.9  Summa Cum Laude
- 3.7-3.89 Magna Cum Laude
- 3.5-3.69 Cum Laude
- 3.0-3.49 Satisfactory
- < 3.0 Probation

Course load:
- 0-1  Under-enrolled
- 2-3  Normal Load
- 4+   Full Load

Explanation:
The numeric FOR loop automatically increments the student ID.
CASE expressions classify GPA and enrollment count.
*/

PROMPT ===============================================================
PROMPT E3 - FOR Loop: Academic Performance Table
PROMPT ===============================================================

DECLARE
    v_first_name   students.first_name%TYPE;
    v_last_name    students.last_name%TYPE;
    v_gpa          students.gpa%TYPE;
    v_enrollments  NUMBER;

    v_performance  VARCHAR2(30);
    v_course_load  VARCHAR2(20);

    v_printed      NUMBER := 0;
    v_summa        NUMBER := 0;
    v_magna        NUMBER := 0;
    v_cum          NUMBER := 0;
    v_satisfactory NUMBER := 0;
    v_probation    NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE(
        'ID    | Student Name        | GPA  | Performance          | Course Load'
    );
    DBMS_OUTPUT.PUT_LINE(
        '-----------------------------------------------------------------------'
    );

    FOR i IN 1001..1010 LOOP

        SELECT first_name, last_name, gpa
        INTO v_first_name, v_last_name, v_gpa
        FROM students
        WHERE student_id = i;

        SELECT COUNT(*)
        INTO v_enrollments
        FROM enrollments
        WHERE student_id = i;

        v_performance :=
            CASE
                WHEN v_gpa >= 3.9 THEN 'Summa Cum Laude'
                WHEN v_gpa >= 3.7 THEN 'Magna Cum Laude'
                WHEN v_gpa >= 3.5 THEN 'Cum Laude'
                WHEN v_gpa >= 3.0 THEN 'Satisfactory'
                ELSE 'Probation'
            END;

        v_course_load :=
            CASE
                WHEN v_enrollments <= 1 THEN 'Under-enrolled'
                WHEN v_enrollments <= 3 THEN 'Normal Load'
                ELSE 'Full Load'
            END;

        CASE v_performance
            WHEN 'Summa Cum Laude' THEN v_summa := v_summa + 1;
            WHEN 'Magna Cum Laude' THEN v_magna := v_magna + 1;
            WHEN 'Cum Laude' THEN v_cum := v_cum + 1;
            WHEN 'Satisfactory' THEN v_satisfactory := v_satisfactory + 1;
            WHEN 'Probation' THEN v_probation := v_probation + 1;
        END CASE;

        v_printed := v_printed + 1;

        DBMS_OUTPUT.PUT_LINE(
            RPAD(TO_CHAR(i), 6) || '| ' ||
            RPAD(v_first_name || ' ' || v_last_name, 20) || '| ' ||
            TO_CHAR(v_gpa, '0.0') || ' | ' ||
            RPAD(v_performance, 20) || '| ' ||
            v_course_load
        );
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('-----------------------------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Students Printed: ' || v_printed);
    DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa);
    DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_magna);
    DBMS_OUTPUT.PUT_LINE('Cum Laude: ' || v_cum);
    DBMS_OUTPUT.PUT_LINE('Satisfactory: ' || v_satisfactory);
    DBMS_OUTPUT.PUT_LINE('Probation: ' || v_probation);
END;
/


/*
===============================================================
SECTION F - COMBINED CHALLENGE
===============================================================
*/

/*
---------------------------------------------------------------
F1 - Employee Profile Report
Question:
Create one anonymous block for employee_id 5 (Tom Engineer).

Step 1:
- %ROWTYPE
- years of service
- IF/ELSIF/ELSE service classification

Step 2:
- CASE pay grade
- Raise recommendation

Pay grade design used in this solution:
1 = salary < 60,000
2 = 60,000 - 69,999
3 = 70,000 - 79,999
4 = 80,000 - 89,999
5 = 90,000 or more

Step 3:
- FOR loop through Tom's department
- count colleagues
- highest department salary
- colleagues earning more than Tom

Step 4:
- formatted report
*/

PROMPT ===============================================================
PROMPT F1 - Combined Employee Profile Report
PROMPT ===============================================================

DECLARE
    v_emp employees%ROWTYPE;

    v_years_service NUMBER;
    v_service_status VARCHAR2(30);

    v_pay_grade NUMBER;
    v_raise_status VARCHAR2(50);
    v_proposed_salary NUMBER;

    v_colleagues NUMBER := 0;
    v_highest_salary NUMBER := 0;
    v_more_than_tom NUMBER := 0;
BEGIN
    /* Step 1 - Profile */
    SELECT *
    INTO v_emp
    FROM employees
    WHERE employee_id = 5;

    v_years_service :=
        MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12;

    IF v_years_service < 2 THEN
        v_service_status := 'Probationary';
    ELSIF v_years_service <= 5 THEN
        v_service_status := 'Confirmed';
    ELSE
        v_service_status := 'Senior Staff';
    END IF;

    /* Step 2 - Salary Analysis */
    /* Pay Grade:
       1: below 60,000
       2: 60,000-69,999
       3: 70,000-79,999
       4: 80,000-89,999
       5: 90,000 or more
    */
    v_pay_grade :=
        CASE
            WHEN v_emp.salary < 60000 THEN 1
            WHEN v_emp.salary < 70000 THEN 2
            WHEN v_emp.salary < 80000 THEN 3
            WHEN v_emp.salary < 90000 THEN 4
            ELSE 5
        END;

    IF v_years_service > 3 AND v_emp.salary < 85000 THEN
        v_raise_status := 'Raise recommended';
        v_proposed_salary := v_emp.salary * 1.10;
    ELSE
        v_raise_status := 'No raise due';
        v_proposed_salary := v_emp.salary;
    END IF;

    /* Step 3 - Department Summary */
    FOR dept_emp IN (
        SELECT employee_id, salary
        FROM employees
        WHERE department = v_emp.department
    ) LOOP

        IF dept_emp.employee_id <> v_emp.employee_id THEN
            v_colleagues := v_colleagues + 1;

            IF dept_emp.salary > v_emp.salary THEN
                v_more_than_tom := v_more_than_tom + 1;
            END IF;
        END IF;

        IF dept_emp.salary > v_highest_salary THEN
            v_highest_salary := dept_emp.salary;
        END IF;
    END LOOP;

    /* Step 4 - Report */
    DBMS_OUTPUT.PUT_LINE(
        '========================================'
    );
    DBMS_OUTPUT.PUT_LINE(
        'EMPLOYEE PROFILE REPORT'
    );
    DBMS_OUTPUT.PUT_LINE(
        'AUCA Staff Records System'
    );
    DBMS_OUTPUT.PUT_LINE(
        '========================================'
    );
    DBMS_OUTPUT.PUT_LINE(
        'Employee: ' ||
        v_emp.first_name || ' ' || v_emp.last_name ||
        ' (ID: ' || v_emp.employee_id || ')'
    );
    DBMS_OUTPUT.PUT_LINE(
        'Department: ' || v_emp.department
    );
    DBMS_OUTPUT.PUT_LINE(
        'Job Title: ' || v_emp.job_title
    );
    DBMS_OUTPUT.PUT_LINE(
        'Hire Date: ' || TO_CHAR(v_emp.hire_date, 'DD-MON-YY') ||
        ' | Years of Service: ' ||
        TO_CHAR(v_years_service, '0.0')
    );
    DBMS_OUTPUT.PUT_LINE(
        'Service Status: ' || v_service_status
    );

    DBMS_OUTPUT.PUT_LINE(
        '----------------------------------------'
    );
    DBMS_OUTPUT.PUT_LINE(
        'Salary: RWF ' ||
        TO_CHAR(v_emp.salary, '999,999') ||
        ' | Pay Grade: ' || v_pay_grade
    );
    DBMS_OUTPUT.PUT_LINE(
        'Raise Status: ' || v_raise_status
    );
    DBMS_OUTPUT.PUT_LINE(
        'Proposed Salary: RWF ' ||
        TO_CHAR(v_proposed_salary, '999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        '----------------------------------------'
    );
    DBMS_OUTPUT.PUT_LINE(
        'Dept. Colleagues: ' || v_colleagues
    );
    DBMS_OUTPUT.PUT_LINE(
        'Dept. Highest Salary: RWF ' ||
        TO_CHAR(v_highest_salary, '999,999')
    );
    DBMS_OUTPUT.PUT_LINE(
        'Colleagues Earning More: ' || v_more_than_tom
    );
    DBMS_OUTPUT.PUT_LINE(
        '========================================'
    );
END;
/


/*
===============================================================
SECTION G - SQL
===============================================================
*/

/*
---------------------------------------------------------------
G1 - Computer Science Salary Report in Plain SQL
Question:
Write one plain SQL query that returns the same figures as E2:
- total employees
- total salary bill
- average salary
- high earners
- low earners
- highest-paid employee name and salary

Explanation:
Conditional aggregation counts employees meeting each salary
condition. The subquery finds the name of the employee whose
salary is the department maximum.
*/

PROMPT ===============================================================
PROMPT G1 - Computer Science Salary Report Using Plain SQL
PROMPT ===============================================================

SELECT
    COUNT(*) AS total_employees,
    SUM(salary) AS total_salary_bill,
    ROUND(AVG(salary), 2) AS average_salary,
    SUM(CASE WHEN salary > 75000 THEN 1 ELSE 0 END) AS high_earners,
    SUM(CASE WHEN salary < 65000 THEN 1 ELSE 0 END) AS low_earners,
    (
        SELECT first_name || ' ' || last_name
        FROM employees e2
        WHERE e2.department = 'Computer Science'
          AND e2.salary = (
              SELECT MAX(e3.salary)
              FROM employees e3
              WHERE e3.department = 'Computer Science'
          )
        AND ROWNUM = 1
    ) AS highest_paid_employee,
    MAX(salary) AS highest_paid_salary
FROM employees
WHERE department = 'Computer Science';


/*
===============================================================
END OF ASSIGNMENT
===============================================================
*/
