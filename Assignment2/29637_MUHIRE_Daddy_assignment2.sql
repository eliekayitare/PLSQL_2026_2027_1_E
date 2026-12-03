/*
TASK A1(a): Department Employee and Course Summary
Student: [MUHIRE Daddy]  ID: [29637]
Matches EMPLOYEES.department_name and COURSES.department to DEPARTMENTS.department_name
using a LEFT JOIN and a correlated subquery.
*/
SELECT
    d.department_name,
    d.location,
    COUNT(e.employee_id) AS employee_count,
    NVL(SUM(e.salary), 0) AS total_salary_bill,
    ROUND(NVL(AVG(e.salary), 0), 2) AS avg_salary,
    (
        SELECT COUNT(*)
        FROM courses c
        WHERE c.department = d.department_name
    ) AS course_count
FROM departments d
LEFT JOIN employees e
    ON e.department_name = d.department_name
GROUP BY
    d.department_name,
    d.location
ORDER BY
    total_salary_bill DESC,
    d.department_name ASC;
    /*
TASK A1(b): Departments Exceeding Budget
Student: [MUHIRE Daddy]  ID: [29637]
Uses EMPLOYEES.department_name to compare total department salary bills against budget.
*/
SELECT
    d.department_name,
    d.budget,
    NVL(SUM(e.salary), 0) AS total_salary_bill,
    NVL(SUM(e.salary), 0) - d.budget AS amount_over_budget
FROM departments d
LEFT JOIN employees e
    ON e.department_name = d.department_name
GROUP BY
    d.department_name,
    d.budget
HAVING
    NVL(SUM(e.salary), 0) > d.budget
ORDER BY
    amount_over_budget DESC;
    /*
TASK B1: Variables and DBMS_OUTPUT
Student: [MUHIRE Daddy]  ID: [29637]
Declares VARCHAR2, NUMBER(1), DATE, and BOOLEAN variables, converts the boolean
to text for DBMS_OUTPUT.PUT_LINE, and prints formatted output.
*/
SET SERVEROUTPUT ON;

DECLARE
    -- Course name, credits (1-5), semester start date, and heavy-course flag
    v_course_name    VARCHAR2(100) := 'Database Management Systems';
    v_credits        NUMBER(1)     := 4;
    v_semester_start DATE          := DATE '2024-09-01';
    v_is_heavy       BOOLEAN;
    v_heavy_text     VARCHAR2(10);
BEGIN
    v_is_heavy := (v_credits >= 3);

    -- Convert BOOLEAN to text since DBMS_OUTPUT.PUT_LINE does not accept BOOLEAN
    IF v_is_heavy THEN
        v_heavy_text := 'TRUE';
    ELSE
        v_heavy_text := 'FALSE';
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_semester_start, 'DD-MON-YY', 'NLS_DATE_LANGUAGE=AMERICAN'));
    DBMS_OUTPUT.PUT_LINE('Heavy Course: ' || v_heavy_text);
END;
/
/*
TASK B2: Course Details with %TYPE
Student: [MUHIRE Daddy]  ID: [29637]
Fetches course_id 110 attributes using %TYPE anchors and checks whether seat
capacity is 25 or fewer.
*/
SET SERVEROUTPUT ON;

DECLARE
    v_course_name  courses.course_name%TYPE;
    v_instructor   courses.instructor%TYPE;
    v_credits      courses.credits%TYPE;
    v_max_capacity courses.max_capacity%TYPE;
BEGIN
    SELECT course_name, instructor, credits, max_capacity
    INTO   v_course_name, v_instructor, v_credits, v_max_capacity
    FROM   courses
    WHERE  course_id = 110;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name ||
                         ' | Instructor: ' || v_instructor ||
                         ' | Credits: ' || v_credits ||
                         ' | Max Capacity: ' || v_max_capacity);

    IF v_max_capacity <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Limited seats available!');
    END IF;
END;
/
/*
TASK B3: Employee Tenure Using %ROWTYPE
Student: [MUHIRE Daddy]  ID: [29637]
Fetches employee_id 22 into a %ROWTYPE record and computes hire year and
completed years of service.
*/
SET SERVEROUTPUT ON;

DECLARE
    v_emp          employees%ROWTYPE;
    v_hire_year    NUMBER(4);
    v_years_worked NUMBER;
BEGIN
    SELECT *
    INTO   v_emp
    FROM   employees
    WHERE  employee_id = 22;

    v_hire_year    := EXTRACT(YEAR FROM v_emp.hire_date);
    v_years_worked := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12);

    DBMS_OUTPUT.PUT_LINE('Name: ' || v_emp.first_name || ' ' || v_emp.last_name ||
                         ' | Department: ' || v_emp.department_name ||
                         ' | Salary: ' || v_emp.salary ||
                         ' | Hire Year: ' || v_hire_year);
    DBMS_OUTPUT.PUT_LINE('Completed Years Worked: ' || v_years_worked);
END;
/
/*
TASK C1: Employee Commission Checker
Student: [MUHIRE Daddy]  ID: [29637]
Fetches employee_id 1, evaluates commission and salary conditions with
IF/ELSIF/ELSE, and prints total potential earnings.
*/
SET SERVEROUTPUT ON;

DECLARE
    v_first_name     employees.first_name%TYPE;
    v_last_name      employees.last_name%TYPE;
    v_salary         employees.salary%TYPE;
    v_commission_pct employees.commission_pct%TYPE;
    v_total_earnings NUMBER;
BEGIN
    SELECT first_name, last_name, salary, commission_pct
    INTO   v_first_name, v_last_name, v_salary, v_commission_pct
    FROM   employees
    WHERE  employee_id = 1;

    IF v_commission_pct IS NOT NULL AND v_salary > 80000 THEN
        DBMS_OUTPUT.PUT_LINE('High-value manager with commission');
    ELSIF v_commission_pct IS NOT NULL AND v_salary <= 80000 THEN
        DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');
    ELSIF v_commission_pct IS NULL AND v_salary > 90000 THEN
        DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Standard employee profile');
    END IF;

    v_total_earnings := v_salary + (v_salary * NVL(v_commission_pct, 0));

    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_first_name || ' ' || v_last_name ||
                         ' | Total Potential Earnings: ' || v_total_earnings);
END;
/
/*
TASK C2: Course Availability Check
Student: [MUHIRE Daddy]  ID: [29637]
Fetches course_id 103 capacity and enrollment count, then evaluates
availability status using IF/ELSIF/ELSE.
*/
SET SERVEROUTPUT ON;

DECLARE
    v_course_name  courses.course_name%TYPE;
    v_max_capacity courses.max_capacity%TYPE;
    v_enrolled     NUMBER;
    v_status       VARCHAR2(50);
BEGIN
    SELECT c.course_name, c.max_capacity, COUNT(e.enrollment_id)
    INTO   v_course_name, v_max_capacity, v_enrolled
    FROM   courses c
    LEFT JOIN enrollments e
           ON e.course_id = c.course_id
    WHERE  c.course_id = 103
    GROUP BY
           c.course_name,
           c.max_capacity;

    IF v_enrolled < v_max_capacity * 0.5 THEN
        v_status := 'Open, plenty of seats available';
    ELSIF v_enrolled <= v_max_capacity * 0.8 THEN
        v_status := 'Filling up, limited seats';
    ELSIF v_enrolled < v_max_capacity THEN
        v_status := 'Almost full, enroll soon';
    ELSE
        v_status := 'FULL, enrollment closed';
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name ||
                         ' | Max Capacity: ' || v_max_capacity ||
                         ' | Current Enrollment: ' || v_enrolled ||
                         ' | Status: ' || v_status);
END;
/
/*
TASK C3: Student Age Check
Student: [MUHIRE Daddy]  ID: [29637]
Fetches student_id 1020, calculates age in whole years, classifies age group
with IF/ELSIF/ELSE, and checks enrollment year in a separate IF block.
*/
SET SERVEROUTPUT ON;

DECLARE
    v_first_name      students.first_name%TYPE;
    v_last_name       students.last_name%TYPE;
    v_dob             students.date_of_birth%TYPE;
    v_enrollment_date students.enrollment_date%TYPE;
    v_age             NUMBER;
    v_enroll_year     NUMBER(4);
BEGIN
    SELECT first_name, last_name, date_of_birth, enrollment_date
    INTO   v_first_name, v_last_name, v_dob, v_enrollment_date
    FROM   students
    WHERE  student_id = 1020;

    v_age         := TRUNC(MONTHS_BETWEEN(SYSDATE, v_dob) / 12);
    v_enroll_year := EXTRACT(YEAR FROM v_enrollment_date);

    DBMS_OUTPUT.PUT_LINE('Student: ' || v_first_name || ' ' || v_last_name || ' (Age: ' || v_age || ')');

    IF v_age < 18 THEN
        DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');
    ELSIF v_age <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Traditional student age');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Mature student, eligible for the evening program');
    END IF;

    IF v_enroll_year = 2023 THEN
        DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Joined in ' || v_enroll_year);
    END IF;
END;
/
/*
TASK D1: Score to Grade Conversion
Student: [MUHIRE Daddy]  ID: [29637]
Fetches score and stored grade for enrollment_id 5, converts score using a
searched CASE statement, and compares computed vs. stored grade.
*/
SET SERVEROUTPUT ON;

DECLARE
    v_score          enrollments.score%TYPE;
    v_stored_grade   enrollments.grade%TYPE;
    v_computed_grade VARCHAR2(20);
BEGIN
    SELECT score, grade
    INTO   v_score, v_stored_grade
    FROM   enrollments
    WHERE  enrollment_id = 5;

    -- Searched CASE evaluates conditions in order
    CASE
        WHEN v_score IS NULL THEN
            v_computed_grade := 'Not yet graded';
        WHEN v_score >= 90 THEN
            v_computed_grade := 'A';
        WHEN v_score >= 80 THEN
            v_computed_grade := 'B';
        WHEN v_score >= 70 THEN
            v_computed_grade := 'C';
        WHEN v_score >= 60 THEN
            v_computed_grade := 'D';
        ELSE
            v_computed_grade := 'F';
    END CASE;

    IF NVL(v_stored_grade, 'NULL') = v_computed_grade THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || NVL(v_stored_grade, 'NULL') ||
                             ', computed ' || v_computed_grade || ')');
    END IF;
END;
/
/*
TASK D2: Department Building Codes
Student: [MUHIRE Daddy]  ID: [29637]
Fetches Computer Science department details, assigns a building code with a
simple CASE statement, and prints budget status using a CASE expression.
*/
SET SERVEROUTPUT ON;

DECLARE
    v_dept_name     departments.department_name%TYPE;
    v_budget        departments.budget%TYPE;
    v_building_code VARCHAR2(50);
BEGIN
    SELECT department_name, budget
    INTO   v_dept_name, v_budget
    FROM   departments
    WHERE  department_name = 'Computer Science';

    -- Simple CASE matches exact department_name
    CASE v_dept_name
        WHEN 'Computer Science' THEN v_building_code := 'BLD-CS | ICT Wing';
        WHEN 'Mathematics'      THEN v_building_code := 'BLD-MT | Science Wing';
        WHEN 'Business'         THEN v_building_code := 'BLD-BS | Commerce Wing';
        WHEN 'Engineering'      THEN v_building_code := 'BLD-EN | Technical Wing';
        WHEN 'Psychology'       THEN v_building_code := 'BLD-PS | Humanities Wing';
        ELSE                         v_building_code := 'BLD-GN | General Wing';
    END CASE;

    -- CASE expression returns budget standing inline
    DBMS_OUTPUT.PUT_LINE(
        'Department: ' || v_dept_name ||
        ' | Building: ' || v_building_code ||
        ' | Budget Status: ' ||
        CASE
            WHEN v_budget > 600000 THEN 'Well Funded'
            WHEN v_budget >= 400000 THEN 'Adequately Funded'
            ELSE 'Underfunded'
        END
    );
END;
/
/*
TASK D3: Job Title Rank
Student: [MUHIRE Daddy]  ID: [29637]
Fetches employee_id 14, assigns a rank number and title using a searched CASE
statement, and checks promotion eligibility with IF.
*/
SET SERVEROUTPUT ON;

DECLARE
    v_first_name employees.first_name%TYPE;
    v_last_name  employees.last_name%TYPE;
    v_job_title  employees.job_title%TYPE;
    v_salary     employees.salary%TYPE;
    v_rank_num   NUMBER;
    v_rank_title VARCHAR2(40);
BEGIN
    SELECT first_name, last_name, job_title, salary
    INTO   v_first_name, v_last_name, v_job_title, v_salary
    FROM   employees
    WHERE  employee_id = 14;

    CASE
        WHEN v_job_title = 'Full Professor' THEN
            v_rank_num := 1; v_rank_title := 'Senior Academic';
        WHEN v_job_title = 'Associate Professor' THEN
            v_rank_num := 2; v_rank_title := 'Mid Academic';
        WHEN v_job_title = 'Assistant Professor' THEN
            v_rank_num := 3; v_rank_title := 'Junior Academic';
        WHEN v_job_title LIKE '%Developer%' OR v_job_title LIKE '%Engineer%' THEN
            v_rank_num := 4; v_rank_title := 'Technical Staff';
        WHEN v_job_title LIKE '%Admin%' OR v_job_title LIKE '%Coordinator%' THEN
            v_rank_num := 5; v_rank_title := 'Administrative Staff';
        ELSE
            v_rank_num := 6; v_rank_title := 'General Staff';
    END CASE;

    DBMS_OUTPUT.PUT_LINE('Name: ' || v_first_name || ' ' || v_last_name ||
                         ' | Job Title: ' || v_job_title ||
                         ' | Rank: ' || v_rank_num ||
                         ' | Rank Title: ' || v_rank_title ||
                         ' | Salary: ' || v_salary);

    -- Rank 2 or better (1 or 2) with salary below 100,000 is promotion eligible
    IF v_rank_num <= 2 AND v_salary < 100000 THEN
        DBMS_OUTPUT.PUT_LINE('Promotion eligible');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
    END IF;
END;
/
/*
TASK E1: Basic LOOP Tuition Fee Calculator
Student: [MUHIRE Daddy]  ID: [29637]
Uses a basic LOOP to add courses in course_id order starting from 101 until
total credits reach at least 15, calculating tuition at RWF 150,000 per credit.
*/
SET SERVEROUTPUT ON;

DECLARE
    CURSOR c_courses IS
        SELECT course_id, course_name, credits
        FROM   courses
        WHERE  course_id >= 101
        ORDER BY course_id;

    v_course_id     courses.course_id%TYPE;
    v_course_name   courses.course_name%TYPE;
    v_credits       courses.credits%TYPE;
    v_rate_per_cr   CONSTANT NUMBER := 150000;
    v_total_cr      NUMBER := 0;
    v_total_tuition NUMBER := 0;
BEGIN
    OPEN c_courses;
    LOOP
        FETCH c_courses INTO v_course_id, v_course_name, v_credits;
        EXIT WHEN c_courses%NOTFOUND OR v_total_cr >= 15;

        v_total_cr      := v_total_cr + v_credits;
        v_total_tuition := v_total_cr * v_rate_per_cr;

        DBMS_OUTPUT.PUT_LINE(
            'Added: ' || v_course_name || ' (' || v_credits || ')' ||
            ' | Total: ' || v_total_cr || ' credits' ||
            ' | RWF ' || TRIM(TO_CHAR(v_total_tuition, '999,999,999'))
        );

        EXIT WHEN v_total_cr >= 15;
    END LOOP;
    CLOSE c_courses;

    DBMS_OUTPUT.PUT_LINE('Final Total Credits: ' || v_total_cr ||
                         ' | Final Tuition: RWF ' || TRIM(TO_CHAR(v_total_tuition, '999,999,999')));
    IF v_total_cr > 0 THEN
        DBMS_OUTPUT.PUT_LINE('Average Cost per Credit: RWF ' ||
                             TRIM(TO_CHAR(v_total_tuition / v_total_cr, '999,999,999.99')));
    END IF;
END;
/
/*
TASK E2: WHILE Loop Department Salary Report
Student: [MUHIRE Daddy]  ID: [29637]
Uses an explicit cursor and a WHILE loop to process Computer Science employees,
tracking headcount, salary bill, average, high/low earners, and top earner.
*/
SET SERVEROUTPUT ON;

DECLARE
    CURSOR c_cs_emps IS
        SELECT first_name || ' ' || last_name AS full_name, salary
        FROM   employees
        WHERE  department_name = 'Computer Science';

    v_full_name    VARCHAR2(120);
    v_salary       employees.salary%TYPE;
    v_emp_count    NUMBER := 0;
    v_total_salary NUMBER := 0;
    v_avg_salary   NUMBER := 0;
    v_high_earners NUMBER := 0;
    v_low_earners  NUMBER := 0;
    v_top_earner   VARCHAR2(120) := 'N/A';
    v_max_salary   NUMBER := 0;
BEGIN
    OPEN c_cs_emps;
    FETCH c_cs_emps INTO v_full_name, v_salary;

    WHILE c_cs_emps%FOUND LOOP
        v_emp_count    := v_emp_count + 1;
        v_total_salary := v_total_salary + v_salary;

        IF v_salary > 75000 THEN
            v_high_earners := v_high_earners + 1;
        END IF;

        IF v_salary < 65000 THEN
            v_low_earners := v_low_earners + 1;
        END IF;

        IF v_emp_count = 1 OR v_salary > v_max_salary THEN
            v_max_salary := v_salary;
            v_top_earner := v_full_name;
        END IF;

        FETCH c_cs_emps INTO v_full_name, v_salary;
    END LOOP;

    CLOSE c_cs_emps;

    IF v_emp_count > 0 THEN
        v_avg_salary := ROUND(v_total_salary / v_emp_count, 2);
    END IF;

    DBMS_OUTPUT.PUT_LINE('Computer Science Salary Report =====');
    DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_emp_count);
    DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TRIM(TO_CHAR(v_total_salary, '999,999,999')));
    DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' || TRIM(TO_CHAR(v_avg_salary, '999,999,999.99')));
    DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high_earners);
    DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low_earners);
    DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_top_earner);
    DBMS_OUTPUT.PUT_LINE('RWF ' || TRIM(TO_CHAR(v_max_salary, '999,999,999')));
END;
/
/*
TASK E3: FOR Loop Academic Performance Table
Student: [MUHIRE Daddy]  ID: [29637]
Loops over student_id 1001 to 1010 using a numeric FOR loop, classifies GPA and
course load using CASE expressions, and prints summary counts.
*/
SET SERVEROUTPUT ON;

DECLARE
    v_first_name  students.first_name%TYPE;
    v_last_name   students.last_name%TYPE;
    v_gpa         students.gpa%TYPE;
    v_enroll_cnt  NUMBER;
    v_perf_label  VARCHAR2(30);
    v_load_label  VARCHAR2(20);
    v_printed_cnt NUMBER := 0;

    v_summa_cnt   NUMBER := 0;
    v_magna_cnt   NUMBER := 0;
    v_cum_cnt     NUMBER := 0;
    v_sat_cnt     NUMBER := 0;
    v_prob_cnt    NUMBER := 0;
BEGIN
    FOR v_sid IN 1001 .. 1010 LOOP
        SELECT s.first_name, s.last_name, s.gpa, COUNT(e.enrollment_id)
        INTO   v_first_name, v_last_name, v_gpa, v_enroll_cnt
        FROM   students s
        LEFT JOIN enrollments e
               ON e.student_id = s.student_id
        WHERE  s.student_id = v_sid
        GROUP BY
               s.first_name,
               s.last_name,
               s.gpa;

        v_perf_label := CASE
            WHEN v_gpa >= 3.9 THEN 'Summa Cum Laude'
            WHEN v_gpa >= 3.7 THEN 'Magna Cum Laude'
            WHEN v_gpa >= 3.5 THEN 'Cum Laude'
            WHEN v_gpa >= 3.0 THEN 'Satisfactory'
            ELSE 'Probation'
        END;

        v_load_label := CASE
            WHEN v_enroll_cnt <= 1 THEN 'Under-enrolled'
            WHEN v_enroll_cnt <= 3 THEN 'Normal Load'
            ELSE 'Full Load'
        END;

        CASE v_perf_label
            WHEN 'Summa Cum Laude' THEN v_summa_cnt := v_summa_cnt + 1;
            WHEN 'Magna Cum Laude' THEN v_magna_cnt := v_magna_cnt + 1;
            WHEN 'Cum Laude'       THEN v_cum_cnt   := v_cum_cnt + 1;
            WHEN 'Satisfactory'    THEN v_sat_cnt   := v_sat_cnt + 1;
            ELSE                        v_prob_cnt  := v_prob_cnt + 1;
        END CASE;

        v_printed_cnt := v_printed_cnt + 1;

        DBMS_OUTPUT.PUT_LINE(
            'ID: ' || v_sid ||
            ' | ' || v_first_name || ' ' || v_last_name ||
            ' | GPA: ' || TO_CHAR(v_gpa, '0.0') ||
            ' | ' || v_perf_label ||
            ' | ' || v_load_label
        );
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('--- Summary ---');
    DBMS_OUTPUT.PUT_LINE('Students Printed: ' || v_printed_cnt);
    DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa_cnt ||
                         ' | Magna Cum Laude: ' || v_magna_cnt ||
                         ' | Cum Laude: ' || v_cum_cnt ||
                         ' | Satisfactory: ' || v_sat_cnt ||
                         ' | Probation: ' || v_prob_cnt);
END;
/
/*
TASK F1: Combined Employee Profile Report
Student: [MUHIRE Daddy]  ID: [29637]
Combines %ROWTYPE, IF/ELSIF/ELSE, CASE, and a FOR loop to generate a profile
report for employee_id 5.
Pay Grade Scale (custom ranges):
  Grade 5: salary >= 100,000
  Grade 4: salary 80,000 to 99,999
  Grade 3: salary 65,000 to 79,999
  Grade 2: salary 50,000 to 64,999
  Grade 1: salary < 50,000
*/
SET SERVEROUTPUT ON;

DECLARE
    v_emp            employees%ROWTYPE;
    v_years_service  NUMBER;
    v_service_status VARCHAR2(25);
    v_pay_grade      NUMBER(1);
    v_raise_status   VARCHAR2(25);
    v_proposed_sal   NUMBER;
    v_colleagues     NUMBER := 0;
    v_dept_max_sal   NUMBER := 0;
    v_higher_earners NUMBER := 0;
BEGIN
    -- Step 1: Fetch full employee row and classify years of service
    SELECT *
    INTO   v_emp
    FROM   employees
    WHERE  employee_id = 5;

    v_years_service := MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12;

    IF v_years_service < 2 THEN
        v_service_status := 'Probationary';
    ELSIF v_years_service <= 5 THEN
        v_service_status := 'Confirmed';
    ELSE
        v_service_status := 'Senior Staff';
    END IF;

    -- Step 2: Assign pay grade (1-5) and check raise eligibility
    v_pay_grade := CASE
        WHEN v_emp.salary >= 100000 THEN 5
        WHEN v_emp.salary >= 80000  THEN 4
        WHEN v_emp.salary >= 65000  THEN 3
        WHEN v_emp.salary >= 50000  THEN 2
        ELSE 1
    END;

    IF v_years_service > 3 AND v_emp.salary < 85000 THEN
        v_raise_status := 'Raise recommended';
        v_proposed_sal := v_emp.salary * 1.10;
    ELSE
        v_raise_status := 'No raise due';
        v_proposed_sal := v_emp.salary;
    END IF;

    -- Step 3: Department summary using a FOR loop over colleagues in same department
    FOR r_colleague IN (
        SELECT employee_id, salary
        FROM   employees
        WHERE  department_name = v_emp.department_name
    ) LOOP
        IF r_colleague.employee_id != v_emp.employee_id THEN
            v_colleagues := v_colleagues + 1;
            IF r_colleague.salary > v_emp.salary THEN
                v_higher_earners := v_higher_earners + 1;
            END IF;
        END IF;

        IF r_colleague.salary > v_dept_max_sal THEN
            v_dept_max_sal := r_colleague.salary;
        END IF;
    END LOOP;

    -- Step 4: Print formatted report
    DBMS_OUTPUT.PUT_LINE('EMPLOYEE PROFILE REPORT');
    DBMS_OUTPUT.PUT_LINE('AUCA Staff Records System');
    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name || ' (ID: ' || v_emp.employee_id || ')');
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department_name);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
    DBMS_OUTPUT.PUT_LINE('=====');
    DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(v_emp.hire_date, 'DD-MON-YY', 'NLS_DATE_LANGUAGE=AMERICAN') ||
                         ' | Years of Service: ' || TO_CHAR(ROUND(v_years_service, 1), '990.0'));
    DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_service_status);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TRIM(TO_CHAR(v_emp.salary, '999,999,999')) ||
                         ' | Pay Grade: ' || v_pay_grade);
    DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_status);
    DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || TRIM(TO_CHAR(ROUND(v_proposed_sal), '999,999,999')));
    DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleagues);
    DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TRIM(TO_CHAR(v_dept_max_sal, '999,999,999')));
    DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_higher_earners);
    DBMS_OUTPUT.PUT_LINE('=====');
END;
/
/*
TASK G1: Plain SQL Equivalent of E2 Salary Report
Student: [MUHIRE Daddy]  ID: [29637]
Computes total headcount, salary bill, average salary, high/low earner counts,
and highest-paid employee name and salary for Computer Science in one SQL query.
*/
WITH cs_stats AS (
    SELECT
        COUNT(*) AS total_employees,
        SUM(salary) AS total_salary_bill,
        ROUND(AVG(salary), 2) AS avg_salary,
        COUNT(CASE WHEN salary > 75000 THEN 1 END) AS high_earners_gt_75k,
        COUNT(CASE WHEN salary < 65000 THEN 1 END) AS low_earners_lt_65k,
        MAX(salary) AS max_salary
    FROM employees
    WHERE department_name = 'Computer Science'
),
top_earner AS (
    SELECT
        first_name || ' ' || last_name AS highest_paid_name,
        salary AS highest_paid_salary
    FROM (
        SELECT first_name, last_name, salary
        FROM employees
        WHERE department_name = 'Computer Science'
        ORDER BY salary DESC, employee_id ASC
    )
    WHERE ROWNUM = 1
)
SELECT
    s.total_employees,
    s.total_salary_bill,
    s.avg_salary,
    s.high_earners_gt_75k,
    s.low_earners_lt_65k,
    t.highest_paid_name,
    t.highest_paid_salary
FROM cs_stats s
CROSS JOIN top_earner t;