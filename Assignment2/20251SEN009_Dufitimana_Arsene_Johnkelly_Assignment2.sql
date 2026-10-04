/* =========================================================================================
   ADVENTIST UNIVERSITY OF CENTRAL AFRICA (AUCA)
   Department of Information Technology
   Course: INSY 8311 – Database Development with PL/SQL
   Assignment 2: PL/SQL Fundamentals (Variables, Conditions and Loops)
   
   Student ID   : 20251SEN009
   Student Name : Dufitimana Arsene Johnkelly
   Branch Name  : 20251SEN009_Dufitimana_Arsene_Johnkelly_Assignment2
========================================================================================= */

SET SERVEROUTPUT ON;


-- =========================================================================================
-- SECTION A: SQL Recap (Plain SQL)
-- =========================================================================================

-- ===========================================
-- TASK A1(a): Multi-Department Statistics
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


-- =========================================================================================
-- SECTION D: CASE Statements and Expressions
-- =========================================================================================

-- ===========================================
-- TASK D1: Score to Grade Conversion
-- ===========================================
/*
 * Logic & Approach:
 * - Fetches score and stored grade for enrollment_id = 5 from ENROLLMENTS.
 * - Converts score to letter grade using a Searched CASE expression:
 *     >= 90: 'A', 80 to 89.99: 'B', 70 to 79.99: 'C', 60 to 69.99: 'D', < 60: 'F', NULL: 'Not yet graded'.
 * - Compares computed grade against stored grade and prints verification message.
 */
DECLARE
    v_enrollment_id  enrollments.enrollment_id%TYPE := 5;
    v_score          enrollments.score%TYPE;
    v_stored_grade   enrollments.grade%TYPE;
    v_computed_grade VARCHAR2(20);
    v_match_status   VARCHAR2(50);
BEGIN
    SELECT score, grade
    INTO v_score, v_stored_grade
    FROM enrollments
    WHERE enrollment_id = v_enrollment_id;

    v_computed_grade := CASE
        WHEN v_score >= 90 THEN 'A'
        WHEN v_score >= 80 THEN 'B'
        WHEN v_score >= 70 THEN 'C'
        WHEN v_score >= 60 THEN 'D'
        WHEN v_score < 60  THEN 'F'
        ELSE 'Not yet graded'
    END;

    IF v_computed_grade = v_stored_grade THEN
        v_match_status := 'Grade match: YES';
    ELSE
        v_match_status := 'Grade match: NO (stored ' || NVL(v_stored_grade, 'NULL') || ', computed ' || v_computed_grade || ')';
    END IF;

    DBMS_OUTPUT.PUT_LINE('Enrollment ID: ' || v_enrollment_id);
    DBMS_OUTPUT.PUT_LINE('Score: ' || NVL(TO_CHAR(v_score), 'None'));
    DBMS_OUTPUT.PUT_LINE('Stored Grade: ' || NVL(v_stored_grade, 'None'));
    DBMS_OUTPUT.PUT_LINE('Computed Grade: ' || v_computed_grade);
    DBMS_OUTPUT.PUT_LINE(v_match_status);
END;
/


-- ===========================================
-- TASK D2: Department Building Codes
-- ===========================================
/*
 * Logic & Approach:
 * - Fetches department_name and budget for 'Computer Science' from DEPARTMENTS.
 * - Evaluates building code using Simple CASE on department_name.
 * - Evaluates budget status using Searched CASE expression (>600k: 'Well Funded', 400k-600k: 'Adequately Funded', <400k: 'Underfunded').
 * - Prints department location, building code, budget, and funding status.
 */
DECLARE
    v_dept_name     departments.department_name%TYPE;
    v_budget        departments.budget%TYPE;
    v_building_code VARCHAR2(60);
    v_budget_status VARCHAR2(30);
BEGIN
    SELECT department_name, budget
    INTO v_dept_name, v_budget
    FROM departments
    WHERE department_name = 'Computer Science';

    v_building_code := CASE v_dept_name
        WHEN 'Computer Science'    THEN 'BLD-CS | ICT Wing'
        WHEN 'Mathematics'         THEN 'BLD-MT | Science Wing'
        WHEN 'Business'            THEN 'BLD-BS | Commerce Wing'
        WHEN 'Engineering'         THEN 'BLD-EN | Technical Wing'
        WHEN 'Psychology'          THEN 'BLD-PS | Humanities Wing'
        ELSE 'BLD-GN | General Wing'
    END;

    v_budget_status := CASE
        WHEN v_budget > 600000 THEN 'Well Funded'
        WHEN v_budget >= 400000 AND v_budget <= 600000 THEN 'Adequately Funded'
        ELSE 'Underfunded'
    END;

    DBMS_OUTPUT.PUT_LINE('Department: ' || v_dept_name);
    DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_building_code);
    DBMS_OUTPUT.PUT_LINE('Budget: RWF ' || TO_CHAR(v_budget, 'FM999,999,990.00'));
    DBMS_OUTPUT.PUT_LINE('Budget Status: ' || v_budget_status);
END;
/


-- ===========================================
-- TASK D3: Job Title Rank
-- ===========================================
/*
 * Logic & Approach:
 * - Fetches first_name, last_name, job_title, and salary for employee_id = 14 (Nina, Assistant Professor).
 * - Maps academic hierarchy using Searched CASE on job_title (Rank 1 to Rank 6).
 * - Determines promotion eligibility using IF condition (Rank <= 2 and salary < 100,000).
 * - Displays employee rank, title, salary, and promotion status.
 */
DECLARE
    v_first_name       employees.first_name%TYPE;
    v_last_name        employees.last_name%TYPE;
    v_job_title        employees.job_title%TYPE;
    v_salary           employees.salary%TYPE;
    v_rank_num         NUMBER;
    v_rank_title       VARCHAR2(50);
    v_promotion_status VARCHAR2(60);
BEGIN
    SELECT first_name, last_name, job_title, salary
    INTO v_first_name, v_last_name, v_job_title, v_salary
    FROM employees
    WHERE employee_id = 14;

    CASE
        WHEN v_job_title = 'Full Professor' THEN
            v_rank_num := 1;
            v_rank_title := 'Senior Academic';
        WHEN v_job_title = 'Associate Professor' THEN
            v_rank_num := 2;
            v_rank_title := 'Mid Academic';
        WHEN v_job_title = 'Assistant Professor' THEN
            v_rank_num := 3;
            v_rank_title := 'Junior Academic';
        WHEN v_job_title LIKE '%Developer%' OR v_job_title LIKE '%Engineer%' THEN
            v_rank_num := 4;
            v_rank_title := 'Technical Staff';
        WHEN v_job_title LIKE '%Admin%' OR v_job_title LIKE '%Coordinator%' THEN
            v_rank_num := 5;
            v_rank_title := 'Administrative Staff';
        ELSE
            v_rank_num := 6;
            v_rank_title := 'General Staff';
    END CASE;

    IF v_rank_num <= 2 AND v_salary < 100000 THEN
        v_promotion_status := 'Promotion eligible';
    ELSE
        v_promotion_status := 'Not eligible for promotion yet';
    END IF;

    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_first_name || ' ' || v_last_name);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_job_title);
    DBMS_OUTPUT.PUT_LINE('Rank Number: ' || v_rank_num);
    DBMS_OUTPUT.PUT_LINE('Rank Title: ' || v_rank_title);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_salary, 'FM999,999,990.00'));
    DBMS_OUTPUT.PUT_LINE('Promotion Status: ' || v_promotion_status);
END;
/


-- =========================================================================================
-- SECTION E: Loops (Basic, WHILE, and FOR)
-- =========================================================================================

-- ===========================================
-- TASK E1: Basic LOOP Tuition Fee Calculator
-- ===========================================
/*
 * Logic & Approach:
 * - Uses an explicit cursor to retrieve courses starting from course_id 101.
 * - Standard tuition rate: RWF 150,000 per credit.
 * - Basic LOOP fetches one course at a time, accumulating credits and calculating cumulative tuition.
 * - EXIT condition: Stops when total_credits >= 15 or when no more courses remain (c_courses%NOTFOUND).
 * - Formats line items and displays final total credits, total tuition, and average cost per credit.
 */
DECLARE
    CURSOR c_courses IS
        SELECT course_name, credits
        FROM courses
        WHERE course_id >= 101
        ORDER BY course_id;
    
    v_course_name   courses.course_name%TYPE;
    v_credits       courses.credits%TYPE;
    v_total_credits NUMBER := 0;
    v_total_tuition NUMBER := 0;
    c_cost_per_cred CONSTANT NUMBER := 150000;
BEGIN
    OPEN c_courses;
    LOOP
        FETCH c_courses INTO v_course_name, v_credits;
        EXIT WHEN c_courses%NOTFOUND OR v_total_credits >= 15;
        
        v_total_credits := v_total_credits + v_credits;
        v_total_tuition := v_total_credits * c_cost_per_cred;
        
        DBMS_OUTPUT.PUT_LINE('Added: ' || v_course_name || ' (' || v_credits || ') | Total: ' || 
                             v_total_credits || ' credits | RWF ' || TO_CHAR(v_total_tuition, 'FM999,999,990'));
    END LOOP;
    CLOSE c_courses;
    
    DBMS_OUTPUT.PUT_LINE('--------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Final Total Credits: ' || v_total_credits);
    DBMS_OUTPUT.PUT_LINE('Final Total Tuition: RWF ' || TO_CHAR(v_total_tuition, 'FM999,999,990'));
    IF v_total_credits > 0 THEN
        DBMS_OUTPUT.PUT_LINE('Average Cost Per Credit: RWF ' || TO_CHAR(v_total_tuition / v_total_credits, 'FM999,999,990.00'));
    END IF;
END;
/


-- ===========================================
-- TASK E2: WHILE Loop Department Salary Report
-- ===========================================
/*
 * Logic & Approach:
 * - Uses an explicit cursor to query all employees in 'Computer Science' ordered by salary DESC.
 * - Tracks employee count, total salary bill, high earners (>75k), low earners (<65k), and highest-paid employee.
 * - Iterates using a WHILE c_emp%FOUND loop.
 * - Totals strictly agree with the Computer Science summary in Task A1(a).
 */
DECLARE
    CURSOR c_emp IS
        SELECT first_name, last_name, salary
        FROM employees
        WHERE department = 'Computer Science'
        ORDER BY salary DESC;
    
    v_first_name   employees.first_name%TYPE;
    v_last_name    employees.last_name%TYPE;
    v_salary       employees.salary%TYPE;
    
    v_count        NUMBER := 0;
    v_total_salary NUMBER := 0;
    v_high_earners NUMBER := 0;
    v_low_earners  NUMBER := 0;
    v_max_salary   NUMBER := 0;
    v_max_emp_name VARCHAR2(100) := '';
BEGIN
    OPEN c_emp;
    FETCH c_emp INTO v_first_name, v_last_name, v_salary;
    
    WHILE c_emp%FOUND LOOP
        v_count := v_count + 1;
        v_total_salary := v_total_salary + v_salary;
        
        IF v_salary > 75000 THEN
            v_high_earners := v_high_earners + 1;
        END IF;
        
        IF v_salary < 65000 THEN
            v_low_earners := v_low_earners + 1;
        END IF;
        
        IF v_salary > v_max_salary THEN
            v_max_salary := v_salary;
            v_max_emp_name := v_first_name || ' ' || v_last_name;
        END IF;
        
        FETCH c_emp INTO v_first_name, v_last_name, v_salary;
    END LOOP;
    CLOSE c_emp;
    
    DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
    DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_count);
    DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TO_CHAR(v_total_salary, 'FM999,999,990'));
    IF v_count > 0 THEN
        DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' || TO_CHAR(ROUND(v_total_salary / v_count, 2), 'FM999,999,990.00'));
    END IF;
    DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high_earners);
    DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low_earners);
    DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_max_emp_name || ' - RWF ' || TO_CHAR(v_max_salary, 'FM999,999,990'));
    DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/


-- ===========================================
-- TASK E3: FOR Loop Academic Performance Table
-- ===========================================
/*
 * Logic & Approach:
 * - Uses numeric FOR loop iterating across student IDs 1001 to 1010.
 * - Fetches name, GPA, and enrollment count for each student.
 * - Uses Searched CASE for Latin honors (Summa Cum Laude, Magna Cum Laude, Cum Laude, Satisfactory, Probation).
 * - Uses second CASE for course load based on enrollment count (Under-enrolled, Normal Load, Full Load).
 * - Formats tabular rows and prints aggregate counts per honor category.
 */
DECLARE
    v_first_name      students.first_name%TYPE;
    v_last_name       students.last_name%TYPE;
    v_gpa             students.gpa%TYPE;
    v_enroll_count    NUMBER;
    v_honors          VARCHAR2(30);
    v_load            VARCHAR2(20);
    
    v_total_students  NUMBER := 0;
    v_summa_count     NUMBER := 0;
    v_magna_count     NUMBER := 0;
    v_cum_count       NUMBER := 0;
    v_sat_count       NUMBER := 0;
    v_prob_count      NUMBER := 0;
BEGIN
    FOR v_id IN 1001..1010 LOOP
        SELECT first_name, last_name, gpa
        INTO v_first_name, v_last_name, v_gpa
        FROM students
        WHERE student_id = v_id;
        
        SELECT COUNT(*)
        INTO v_enroll_count
        FROM enrollments
        WHERE student_id = v_id;
        
        v_total_students := v_total_students + 1;
        
        v_honors := CASE
            WHEN v_gpa >= 3.9 THEN 'Summa Cum Laude'
            WHEN v_gpa >= 3.7 THEN 'Magna Cum Laude'
            WHEN v_gpa >= 3.5 THEN 'Cum Laude'
            WHEN v_gpa >= 3.0 THEN 'Satisfactory'
            ELSE 'Probation'
        END;
        
        CASE v_honors
            WHEN 'Summa Cum Laude' THEN v_summa_count := v_summa_count + 1;
            WHEN 'Magna Cum Laude' THEN v_magna_count := v_magna_count + 1;
            WHEN 'Cum Laude'       THEN v_cum_count   := v_cum_count   + 1;
            WHEN 'Satisfactory'    THEN v_sat_count   := v_sat_count   + 1;
            WHEN 'Probation'       THEN v_prob_count  := v_prob_count  + 1;
        END CASE;
        
        v_load := CASE
            WHEN v_enroll_count <= 1 THEN 'Under-enrolled'
            WHEN v_enroll_count <= 3 THEN 'Normal Load'
            ELSE 'Full Load'
        END;
        
        DBMS_OUTPUT.PUT_LINE('ID:' || v_id || ' | ' ||
                             RPAD(v_first_name || ' ' || v_last_name, 16) || ' | GPA:' ||
                             TO_CHAR(v_gpa, '0.0') || ' | ' ||
                             RPAD(v_honors, 18) || ' | ' || v_load);
    END LOOP;
    
    DBMS_OUTPUT.PUT_LINE('--------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Total Students Processed: ' || v_total_students);
    DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa_count);
    DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_magna_count);
    DBMS_OUTPUT.PUT_LINE('Cum Laude: ' || v_cum_count);
    DBMS_OUTPUT.PUT_LINE('Satisfactory: ' || v_sat_count);
    DBMS_OUTPUT.PUT_LINE('Probation: ' || v_prob_count);
END;
/


-- =========================================================================================
-- SECTION F: Capstone Integration
-- =========================================================================================

-- ===========================================
-- TASK F1: Comprehensive Employee Profile Report
-- ===========================================
/*
 * Logic & Approach:
 * - Step 1: Fetches employee_id = 5 (Tom Engineer) using %ROWTYPE, calculates tenure, and classifies service.
 * - Step 2: Uses CASE to assign pay grade (1 to 5) and evaluates raise eligibility (service > 3 yrs and salary < 85,000).
 * - Step 3: Uses FOR loop over department colleagues to count peers, find highest department salary, and count peers earning more.
 * - Step 4: Displays formatted institutional employee profile report.
 */
DECLARE
    v_emp              employees%ROWTYPE;
    v_years_service    NUMBER;
    v_service_status   VARCHAR2(30);
    v_pay_grade        NUMBER;
    v_raise_status     VARCHAR2(40);
    v_proposed_sal     NUMBER;
    
    v_colleagues_count NUMBER := 0;
    v_dept_max_sal     NUMBER := 0;
    v_earning_more     NUMBER := 0;
BEGIN
    -- Step 1: Profile
    SELECT *
    INTO v_emp
    FROM employees
    WHERE employee_id = 5;
    
    v_years_service := ROUND(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12, 1);
    
    IF v_years_service < 2 THEN
        v_service_status := 'Probationary';
    ELSIF v_years_service <= 5 THEN
        v_service_status := 'Confirmed';
    ELSE
        v_service_status := 'Senior Staff';
    END IF;
    
    -- Step 2: Salary Analysis
    -- Pay Grade Mapping:
    -- Pay Grade 5: Salary >= 100,000
    -- Pay Grade 4: Salary >= 80,000 and < 100,000
    -- Pay Grade 3: Salary >= 65,000 and < 80,000
    -- Pay Grade 2: Salary >= 50,000 and < 65,000
    -- Pay Grade 1: Salary < 50,000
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
    
    -- Step 3: Department Summary using FOR loop over colleagues
    FOR rec IN (
        SELECT employee_id, salary
        FROM employees
        WHERE department = v_emp.department
    ) LOOP
        IF rec.employee_id != v_emp.employee_id THEN
            v_colleagues_count := v_colleagues_count + 1;
            
            IF rec.salary > v_emp.salary THEN
                v_earning_more := v_earning_more + 1;
            END IF;
        END IF;
        
        IF rec.salary > v_dept_max_sal THEN
            v_dept_max_sal := rec.salary;
        END IF;
    END LOOP;
    
    -- Step 4: Report
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE(' EMPLOYEE PROFILE REPORT');
    DBMS_OUTPUT.PUT_LINE(' AUCA Staff Records System');
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name || ' (ID: ' || v_emp.employee_id || ')');
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
    DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(v_emp.hire_date, 'DD-MON-YY') || ' | Years of Service: ' || TO_CHAR(v_years_service, 'FM990.0'));
    DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_service_status);
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, 'FM999,999,990') || ' | Pay Grade: ' || v_pay_grade);
    DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_status);
    DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || TO_CHAR(v_proposed_sal, 'FM999,999,990'));
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleagues_count);
    DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TO_CHAR(v_dept_max_sal, 'FM999,999,990'));
    DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_earning_more);
    DBMS_OUTPUT.PUT_LINE('========================================');
END;
/


-- =========================================================================================
-- SECTION G: Pure SQL vs PL/SQL Benchmark
-- =========================================================================================

-- ===========================================
-- TASK G1: Pure SQL Benchmark
-- ===========================================
/*
 * Logic & Approach:
 * - Generates identical analytical metrics as Task E2 using a single pure SQL aggregation query.
 * - Employs conditional aggregation (COUNT with CASE expressions) for high/low earners.
 * - Extracts highest paid employee name and salary using FIRST/LAST KEEP analytical aggregate functions.
 * - Demonstrates superior execution efficiency by avoiding procedural context switching.
 */
SELECT 
    COUNT(*) AS total_employees,
    SUM(salary) AS total_salary_bill,
    ROUND(AVG(salary), 2) AS average_salary,
    COUNT(CASE WHEN salary > 75000 THEN 1 END) AS high_earners,
    COUNT(CASE WHEN salary < 65000 THEN 1 END) AS low_earners,
    MAX(first_name || ' ' || last_name) KEEP (DENSE_RANK LAST ORDER BY salary) AS highest_paid_name,
    MAX(salary) AS highest_paid_salary
FROM employees
WHERE department = 'Computer Science';
