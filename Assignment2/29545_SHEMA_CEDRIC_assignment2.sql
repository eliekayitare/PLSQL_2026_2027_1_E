-- ===========================================
-- TASK A1(a): Department overview
-- Student: SHEMA CEDRIC | ID: 29545
-- ===========================================
-- It provides a complete summary of all the departments.
-- 1. LEFT JOIN allows inclusion of departments that do not have any employee at all (aggregates to 0/NULL).
-- 2. NVL deals with NULL aggregates of departments that do not have any employee.
-- 3. Correlated subquery calculates number of courses in each department individually.

SELECT d.department_name,
       d.location,
       COUNT(e.employee_id)                AS num_employees,
       NVL(SUM(e.salary), 0)               AS total_salary_bill,
       NVL(ROUND(AVG(e.salary), 2), 0)     AS avg_salary,
       (SELECT COUNT(*)
          FROM courses c
         WHERE c.department = d.department_name) AS num_courses
FROM   departments d
LEFT JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name, d.location
ORDER BY total_salary_bill DESC;

-- ===========================================
-- TASK A1(b): Departments over budget
-- Student: SHEMA CEDRIC | ID: 29545
-- ===========================================
-- Determines which departments have the combined payroll of their employees greater than their budgeted amount.
-- 1. INNER JOIN ensures that only those departments with active payroll of employees are selected.
-- 2. GROUP BY aggregates base measures for each department.
-- 3. HAVING uses aggregate functions to narrow down the results based on SUM condition.

SELECT d.department_name,
       d.budget,
       SUM(e.salary)            AS total_salary_bill,
       SUM(e.salary) - d.budget AS over_budget
FROM   departments d
JOIN   employees e ON e.department = d.department_name
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget;

-- ===========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: SHEMA CEDRIC | ID: 29545
-- ===========================================
-- Shows basic PL/SQL variable declaration, assignments and formatting outputs.
-- 1. Initialization of variables covers all basic data types (VARCHAR2, NUMBER, DATE, BOOLEAN).
-- 2. Direct evaluation of logical expressions into variables of type BOOLEAN.
-- 3. Use of explicit conversions (TO_CHAR) and CASE statements to properly output dates and boolean states.

DECLARE
    v_course_name VARCHAR2(100);               -- Target variable for fetched course title
    v_credits     NUMBER(1) := 4;              -- Credit weight assigned to the course
    v_sem_start   DATE := DATE '2024-09-01';   -- Academic semester launch date
    v_heavy       BOOLEAN;                     -- Flag indicating heavy workload status
BEGIN
    -- Query a valid course record from the COURSES table
    SELECT course_name INTO v_course_name
    FROM   courses
    WHERE  course_id = 101;

    -- Directly store the result of a relational evaluation into a BOOLEAN variable
    v_heavy := (v_credits >= 3);

    -- Format and display scalar values to the output buffer
    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_sem_start, 'DD-MON-YY'));
    
    -- Map non-printable BOOLEAN values to readable strings using a Searched CASE
    DBMS_OUTPUT.PUT_LINE('Heavy Course: ' || CASE WHEN v_heavy THEN 'TRUE' ELSE 'FALSE' END);
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Course not found!');
END;
/

-- ===========================================
-- TASK B2: SELECT INTO with %TYPE
-- Student: SHEMA CEDRIC | ID: 29545
-- ===========================================
-- Uses declaration of anchor attribute via %TYPE for structural integrity.
-- 1. Dynamic binding guarantees variables will change along with types in database columns.
-- 2. Acquires attributes from columns through a SINGLE implicit SELECT INTO command.
-- 3. Uses simple procedural branching for threshold logic evaluation.

DECLARE
    -- Bind scalar variable data types dynamically to table column definitions
    v_course_name  courses.course_name%TYPE;
    v_instructor   courses.instructor%TYPE;
    v_credits      courses.credits%TYPE;
    v_max_students courses.max_students%TYPE;
BEGIN
    -- Query specified course attributes into anchored target variables
    SELECT course_name, instructor, credits, max_students
    INTO   v_course_name, v_instructor, v_credits, v_max_students
    FROM   courses
    WHERE  course_id = 110;

    -- Output course details
    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max_students);

    -- Check capacity limits and output a conditional warning
    IF v_max_students <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Limited seats available!');
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Course 110 not found!');
END;
/

-- ===========================================
-- TASK B3: %ROWTYPE
-- Student: SHEMA CEDRIC | ID: 29545
-- ===========================================
-- Shows record variable encapsulation via %ROWTYPE.
-- 1. Defines a composite record based on the row format of EMPLOYEES table.
-- 2. Computes tenure in whole years by applying TRUNC and MONTHS_BETWEEN.
-- 3. Presents monetary measures using local currency strings and masks.

DECLARE
    v_emp   employees%ROWTYPE;   -- Composite record variable matching EMPLOYEES table structure
    v_years NUMBER;              -- Calculated full years of continuous service
BEGIN
    -- Extract an entire row into the single record variable
    SELECT * INTO v_emp
    FROM   employees
    WHERE  employee_id = 22;

    -- Calculate total service years, truncating fractional values for whole completed years
    v_years := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12);

    -- Access record fields using standard dot notation
    DBMS_OUTPUT.PUT_LINE('Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, 'FM999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Hire Year: ' || EXTRACT(YEAR FROM v_emp.hire_date));
    DBMS_OUTPUT.PUT_LINE('Complete Years of Service: ' || v_years);
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Employee 22 not found!');
END;
/
-- ===========================================
-- TASK C1: Employee Commission Checker (IF/ELSIF/ELSE)
-- Student: SHEMA CEDRIC | ID: 29545
-- ===========================================
-- Shows usage of multi-branch conditional logic evaluation through IF-ELSIF-ELSE constructs.
-- 1. Performs evaluation of logical conditions that involve NULL statuses and value ranges.
-- 2. Utilizes safe factoring of nullable columns in mathematical operations through use of NVL.

DECLARE
    v_emp      employees%ROWTYPE;
    v_earnings NUMBER;
BEGIN
    SELECT * INTO v_emp FROM employees WHERE employee_id = 1;

    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name);

    -- Sequentially evaluate combined salary and commission parameters
    IF v_emp.commission_pct IS NOT NULL AND v_emp.salary > 80000 THEN
        DBMS_OUTPUT.PUT_LINE('High-value manager with commission');
    ELSIF v_emp.commission_pct IS NOT NULL AND v_emp.salary <= 80000 THEN
        DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');
    ELSIF v_emp.commission_pct IS NULL AND v_emp.salary > 90000 THEN
        DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Standard employee profile');
    END IF;

    -- Safely calculate potential total compensation by handling potential NULL commissions
    v_earnings := v_emp.salary + (v_emp.salary * NVL(v_emp.commission_pct, 0));
    DBMS_OUTPUT.PUT_LINE('Total potential earnings: RWF ' || TO_CHAR(v_earnings, 'FM999,999,999.99'));
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Employee 1 not found!');
END;
/

-- ===========================================
-- TASK C2: Course Availability Check
-- Student: SHEMA CEDRIC | ID: 29545
-- ===========================================
-- Shows aggregate functions in combination with ratio conditional classification.
-- 1. Integrates metrics from two different SELECT statements into the database.
-- 2. Calculates dynamic saturation percentages based on total permitted capacity.
-- 3. Uses cascading percentage tests starting from the highest to the lowest filling ratios.

DECLARE
    v_course_name  courses.course_name%TYPE;
    v_max_students courses.max_students%TYPE;
    v_enrolled     NUMBER;
    v_status       VARCHAR2(50);
BEGIN
    -- Retrieve specific course baseline capacity configuration
    SELECT course_name, max_students
    INTO   v_course_name, v_max_students
    FROM   courses
    WHERE  course_id = 103;

    -- Determine active registration metrics dynamically from enrollments
    SELECT COUNT(*) INTO v_enrolled
    FROM   enrollments
    WHERE  course_id = 103;

    -- Evaluate enrollment threshold ranges to determine course availability state
    IF v_enrolled >= v_max_students THEN
        v_status := 'FULL, enrollment closed';
    ELSIF v_enrolled > v_max_students * 0.8 THEN
        v_status := 'Almost full, enroll soon';
    ELSIF v_enrolled >= v_max_students * 0.5 THEN
        v_status := 'Filling up, limited seats';
    ELSE
        v_status := 'Open, plenty of seats available';
    END IF;

    -- Print operational summary
    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Maximum Capacity: ' || v_max_students);
    DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);
    DBMS_OUTPUT.PUT_LINE('Status: ' || v_status);
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Course 103 not found!');
END;
/

-- ===========================================
-- TASK C3: Student Age Check
-- Student: SHEMA CEDRIC | ID: 29545
-- ===========================================
-- Shows date arithmetic, number truncation, and independent if conditions.
-- 1. Calculates the age metric by using MONTHS_BETWEEN from the date of birth.
-- 2. Uses main IF-ELSIF conditional to categorize population segments.
-- 3. Shows independent if condition for the second if block for cohort monitoring.

DECLARE
    v_student students%ROWTYPE;
    v_age     NUMBER;
BEGIN
    SELECT * INTO v_student FROM students WHERE student_id = 1020;

    -- Determine age by calculating completed years between DOB and the current date
    v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_student.date_of_birth) / 12);

    DBMS_OUTPUT.PUT_LINE('Student: ' || v_student.first_name || ' ' || v_student.last_name);
    DBMS_OUTPUT.PUT_LINE('Age: ' || v_age);

    -- Primary demographic categorization logic
    IF v_age < 18 THEN
        DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');
    ELSIF v_age <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Traditional student age');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Mature student, eligible for the evening program');
    END IF;

    -- Independent secondary condition evaluating historical entry cohort
    IF EXTRACT(YEAR FROM v_student.enrollment_date) = 2023 THEN
        DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Joined in ' || EXTRACT(YEAR FROM v_student.enrollment_date));
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Student 1020 not found!');
END;
/
-- ===========================================
-- TASK D1: Score to Grade (searched CASE)
-- Student: SHEMA CEDRIC | ID: 29545
-- ===========================================
-- Shows procedural CASE statement searching involving NULL evaluation.
-- 1. Uses range condition evaluations through specific WHEN clauses.
-- 2. Positions the NULL condition at the start to avoid faulty scalar condition checks.
-- 3. Compares procedural output with stored database records considering NULL equivalency.

DECLARE
    v_score   enrollments.score%TYPE;
    v_stored  enrollments.grade%TYPE;
    v_computed VARCHAR2(20);
BEGIN
    SELECT score, grade INTO v_score, v_stored
    FROM   enrollments
    WHERE  enrollment_id = 5;

    -- Searched CASE statement: NULL evaluation must precede numeric range tests
    CASE
        WHEN v_score IS NULL THEN v_computed := 'Not yet graded';
        WHEN v_score >= 90   THEN v_computed := 'A';
        WHEN v_score >= 80   THEN v_computed := 'B';
        WHEN v_score >= 70   THEN v_computed := 'C';
        WHEN v_score >= 60   THEN v_computed := 'D';
        ELSE                      v_computed := 'F';
    END CASE;

    DBMS_OUTPUT.PUT_LINE('Score: ' || NVL(TO_CHAR(v_score), 'NULL'));
    DBMS_OUTPUT.PUT_LINE('Stored grade: ' || NVL(v_stored, 'NULL'));
    DBMS_OUTPUT.PUT_LINE('Computed grade: ' || v_computed);

    -- Verification logic: compares calculated output with persisted row value
    IF v_stored = v_computed OR (v_stored IS NULL AND v_score IS NULL) THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || NVL(v_stored, 'NULL') ||
                             ', computed ' || v_computed || ')');
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Enrollment 5 not found!');
END;
/

-- ===========================================
-- TASK D2: Department Building Codes (simple CASE + CASE expression)
-- Student: SHEMA CEDRIC | ID: 29545
-- ===========================================
-- Simple CASE examples along with inline CASE examples.
-- Example 1: Simple CASE is based on equality between selector value and different literals.
-- Example 2: Inline CASE usage in procedures.

DECLARE
    v_dept     departments%ROWTYPE;
    v_building VARCHAR2(50);
BEGIN
    SELECT * INTO v_dept
    FROM   departments
    WHERE  department_name = 'Computer Science';

    -- Simple CASE: Maps exact string matches to specific facility codes
    CASE v_dept.department_name
        WHEN 'Computer Science' THEN v_building := 'BLD-CS | ICT Wing';
        WHEN 'Mathematics'      THEN v_building := 'BLD-MT | Science Wing';
        WHEN 'Business'         THEN v_building := 'BLD-BS | Commerce Wing';
        WHEN 'Engineering'      THEN v_building := 'BLD-EN | Technical Wing';
        WHEN 'Psychology'       THEN v_building := 'BLD-PS | Humanities Wing';
        ELSE                         v_building := 'BLD-GN | General Wing';
    END CASE;

    DBMS_OUTPUT.PUT_LINE('Department: ' || v_dept.department_name);
    DBMS_OUTPUT.PUT_LINE('Building: ' || v_building);
    DBMS_OUTPUT.PUT_LINE('Budget: RWF ' || TO_CHAR(v_dept.budget, 'FM999,999,999'));

    -- Inline CASE Expression: Returns string values dynamically inside DBMS_OUTPUT
    DBMS_OUTPUT.PUT_LINE('Budget Status: ' ||
        CASE
            WHEN v_dept.budget > 600000  THEN 'Well Funded'
            WHEN v_dept.budget >= 400000 THEN 'Adequately Funded'
            ELSE 'Underfunded'
        END);
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Department not found!');
END;
/

-- ===========================================
-- TASK D3: Job Title Rank (searched CASE + IF)
-- Student: SHEMA CEDRIC | ID: 29545
-- ===========================================
-- Incorporates CASE text search operators with IF decision logic.
-- 1. Makes use of string operator (LIKE) in the CASE statement to aggregate job role data.
-- 2. Evaluates various variables using only one WHEN condition.
-- 3. Uses the resultant ranked variable in IF statements for decision making.

DECLARE
    v_emp        employees%ROWTYPE;
    v_rank_no    NUMBER;
    v_rank_title VARCHAR2(30);
BEGIN
    SELECT * INTO v_emp FROM employees WHERE employee_id = 14;

    -- Searched CASE: Evaluates exact values and pattern matches to assign operational ranks
    CASE
        WHEN v_emp.job_title = 'Full Professor' THEN
            v_rank_no := 1; v_rank_title := 'Senior Academic';
        WHEN v_emp.job_title = 'Associate Professor' THEN
            v_rank_no := 2; v_rank_title := 'Mid Academic';
        WHEN v_emp.job_title = 'Assistant Professor' THEN
            v_rank_no := 3; v_rank_title := 'Junior Academic';
        WHEN v_emp.job_title LIKE '%Developer%' OR v_emp.job_title LIKE '%Engineer%' THEN
            v_rank_no := 4; v_rank_title := 'Technical Staff';
        WHEN v_emp.job_title LIKE '%Admin%' OR v_emp.job_title LIKE '%Coordinator%' THEN
            v_rank_no := 5; v_rank_title := 'Administrative Staff';
        ELSE
            v_rank_no := 6; v_rank_title := 'General Staff';
    END CASE;

    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
    DBMS_OUTPUT.PUT_LINE('Rank: ' || v_rank_no || ' (' || v_rank_title || ')');
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, 'FM999,999,999'));

    -- Post-processing evaluation using assigned rank integer boundaries
    IF v_rank_no <= 2 AND v_emp.salary < 100000 THEN
        DBMS_OUTPUT.PUT_LINE('Promotion eligible');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Employee 14 not found!');
END;
/
-- ===========================================
-- TASK E1: Basic LOOP - Tuition Fee Calculator
-- Student: SHEMA CEDRIC | ID: 29545
-- ===========================================
-- Shows the use of the INDEFINITE BASIC LOOP that is determined by EXIT WHEN conditions.
-- 1. Constant keyword is used to assign constant values of cost variables.
-- 2. Calculates running totals within the loop.
-- 3. Exits the loop structure when the limits of the threshold are reached.
-- 4. Handled the NO_DATA_FOUND exception in case database sequence limit is reached.

DECLARE
    c_fee_per_credit CONSTANT NUMBER := 150000;     -- Fixed per-credit tuition fee rate
    v_course_id      courses.course_id%TYPE := 101; -- Initial sequence pointer
    v_course_name    courses.course_name%TYPE;
    v_credits        courses.credits%TYPE;
    v_total_credits  NUMBER := 0;                   -- Running credit counter
    v_total_fee      NUMBER := 0;                   -- Running tuition cost accumulator
BEGIN
    LOOP
        -- Fetch row details based on current primary key pointer
        SELECT course_name, credits
        INTO   v_course_name, v_credits
        FROM   courses
        WHERE  course_id = v_course_id;

        -- Update cumulative values
        v_total_credits := v_total_credits + v_credits;
        v_total_fee     := v_total_fee + (v_credits * c_fee_per_credit);

        DBMS_OUTPUT.PUT_LINE('Added: ' || v_course_name || ' (' || v_credits ||
                             ') | Total: ' || v_total_credits || ' credits | RWF ' ||
                             TO_CHAR(v_total_fee, 'FM999,999,999'));

        -- Evaluate loop exit condition
        EXIT WHEN v_total_credits >= 15;
        
        -- Increment primary key pointer to process subsequent record
        v_course_id := v_course_id + 1;
    END LOOP;

    -- Output final summary and calculated metrics
    DBMS_OUTPUT.PUT_LINE('-------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Final total: ' || v_total_credits || ' credits | RWF ' ||
                         TO_CHAR(v_total_fee, 'FM999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Average cost per credit: RWF ' ||
                         TO_CHAR(v_total_fee / v_total_credits, 'FM999,999,999'));
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        -- Graceful fallback if course table sequence terminates early
        DBMS_OUTPUT.PUT_LINE('No more courses found. Total so far: ' ||
                             v_total_credits || ' credits');
END;
/

-- ===========================================
-- TASK E2: WHILE Loop - Computer Science Salary Report
-- Student: SHEMA CEDRIC | ID: 29545
-- ===========================================
-- Shows how to handle cursor manually through a WHILE loop that relies on %FOUND.
-- 1. Manually opens, fetches, checks, and closes the cursor for an active database.
-- 2. Incorporates primed fetching before loop.
-- 3. Maintains several summary variables, conditional measures, and peak values.

DECLARE
    -- Explicit cursor definition targeting a specific department
    CURSOR c_cs_emp IS
        SELECT first_name, last_name, salary
        FROM   employees
        WHERE  department = 'Computer Science';

    v_row         c_cs_emp%ROWTYPE;      -- Record container for fetched cursor rows
    v_count       NUMBER := 0;           -- Total processed record counter
    v_total       NUMBER := 0;           -- Running salary sum accumulator
    v_high        NUMBER := 0;           -- High-earner count (>75k)
    v_low         NUMBER := 0;           -- Standard/low earner count (<65k)
    v_max_salary  NUMBER := 0;           -- Top salary value tracker
    v_max_name    VARCHAR2(100);         -- Top earner name holder
BEGIN
    OPEN c_cs_emp;
    FETCH c_cs_emp INTO v_row;                 -- Priming fetch before loop entry
    
    -- Execute loop iterations while the active cursor continues returning valid rows
    WHILE c_cs_emp%FOUND LOOP
        v_count := v_count + 1;
        v_total := v_total + v_row.salary;

        -- Categorize salary brackets
        IF v_row.salary > 75000 THEN v_high := v_high + 1; END IF;
        IF v_row.salary < 65000 THEN v_low  := v_low  + 1; END IF;

        -- Track peak salary record details dynamically
        IF v_row.salary > v_max_salary THEN
            v_max_salary := v_row.salary;
            v_max_name   := v_row.first_name || ' ' || v_row.last_name;
        END IF;

        FETCH c_cs_emp INTO v_row;             -- Advance cursor pointer to next record
    END LOOP;
    CLOSE c_cs_emp;                            -- Clean up resources by closing the cursor

    -- Format and output aggregate summary report
    DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
    DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_count);
    DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TO_CHAR(v_total, 'FM999,999,999'));
    
    -- Zero-division check
    IF v_count > 0 THEN
        DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' ||
                             TO_CHAR(ROUND(v_total / v_count, 2), 'FM999,999,999.00'));
    END IF;
    
    DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high);
    DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low);
    DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_max_name || ' - RWF ' ||
                         TO_CHAR(v_max_salary, 'FM999,999,999'));
    DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/

-- ===========================================
-- TASK E3: FOR Loop - Academic Performance Table
-- Student: SHEMA CEDRIC | ID: 29545
-- ===========================================
-- Features numeric FOR loop iterations with built-in exception handling in block level.
-- 1. Loop iterations through a defined range of integer key of the sequence.
-- 2. Implementation of a stand-alone BEGIN-END block in the loop iterations.
-- 3. Handling of exceptions of missing sequence keys using NO_DATA_FOUND.

DECLARE
    v_name        VARCHAR2(100);
    v_gpa         students.gpa%TYPE;
    v_enrollments NUMBER;
    v_label       VARCHAR2(30);
    v_load        VARCHAR2(20);
    v_printed     NUMBER := 0;     -- Track actual rendered records
    v_summa NUMBER := 0;  v_magna NUMBER := 0;  v_cum NUMBER := 0;
    v_satis NUMBER := 0;  v_prob  NUMBER := 0;  -- Category tracking counters
BEGIN
    -- Iterate through a static integer key range
    FOR v_id IN 1001..1010 LOOP
        BEGIN
            -- Attempt data lookup for current iteration index key
            SELECT first_name || ' ' || last_name, gpa
            INTO   v_name, v_gpa
            FROM   students
            WHERE  student_id = v_id;

            SELECT COUNT(*) INTO v_enrollments
            FROM   enrollments
            WHERE  student_id = v_id;

            -- Determine academic performance label from GPA score ranges
            v_label := CASE
                WHEN v_gpa >= 3.9 THEN 'Summa Cum Laude'
                WHEN v_gpa >= 3.7 THEN 'Magna Cum Laude'
                WHEN v_gpa >= 3.5 THEN 'Cum Laude'
                WHEN v_gpa >= 3.0 THEN 'Satisfactory'
                ELSE 'Probation'
            END;

            -- Determine student workload based on active course enrollments
            v_load := CASE
                WHEN v_enrollments <= 1 THEN 'Under-enrolled'
                WHEN v_enrollments <= 3 THEN 'Normal Load'
                ELSE 'Full Load'
            END;

            -- Update category counters
            CASE v_label
                WHEN 'Summa Cum Laude' THEN v_summa := v_summa + 1;
                WHEN 'Magna Cum Laude' THEN v_magna := v_magna + 1;
                WHEN 'Cum Laude'        THEN v_cum   := v_cum + 1;
                WHEN 'Satisfactory'    THEN v_satis := v_satis + 1;
                ELSE                        v_prob  := v_prob + 1;
            END CASE;

            v_printed := v_printed + 1;
            DBMS_OUTPUT.PUT_LINE('ID:' || v_id || ' | ' || v_name || ' | GPA:' || v_gpa ||
                                 ' | ' || v_label || ' | ' || v_load);
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                -- Catch missing IDs locally so the loop continues uninterrupted
                NULL;
        END;
    END LOOP;

    -- Render execution summary counters
    DBMS_OUTPUT.PUT_LINE('-------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Students printed: ' || v_printed);
    DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa);
    DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_magna);
    DBMS_OUTPUT.PUT_LINE('Cum Laude: '       || v_cum);
    DBMS_OUTPUT.PUT_LINE('Satisfactory: '    || v_satis);
    DBMS_OUTPUT.PUT_LINE('Probation: '       || v_prob);
END;
/

-- ===========================================
-- TASK F1: Employee Profile Report (combined challenge)
-- Student: SHEMA CEDRIC | ID: 29545
-- ===========================================
-- Incorporation of PL/SQL techniques into a comprehensive analytical reporting process.
-- 1. Implementation of database query, date calculation, conditional construct, and sub-query techniques.
-- 2. Implementation of inline cursor FOR loop for sub-collections without manual cursor handling.
-- 3. Comparison of an individual’s metrics against group-based metrics.

DECLARE
    v_emp           employees%ROWTYPE;
    v_years         NUMBER;
    v_status        VARCHAR2(20);
    v_grade         NUMBER;
    v_raise_status  VARCHAR2(30);
    v_proposed      VARCHAR2(30);
    v_colleagues    NUMBER := 0;
    v_max_salary    NUMBER;
    v_earn_more     NUMBER := 0;
BEGIN
    -- STEP 1: Fetch Target Profile and Calculate Tenure Metrics ----------------
    SELECT * INTO v_emp FROM employees WHERE employee_id = 5;
    v_years := MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12;

    IF v_years < 2 THEN
        v_status := 'Probationary';
    ELSIF v_years <= 5 THEN
        v_status := 'Confirmed';
    ELSE
        v_status := 'Senior Staff';
    END IF;

    -- STEP 2: Assess Pay Grade and Calculate Compensation Adjustments -----------
    v_grade := CASE
        WHEN v_emp.salary < 50000 THEN 1
        WHEN v_emp.salary < 65000 THEN 2
        WHEN v_emp.salary < 80000 THEN 3
        WHEN v_emp.salary < 95000 THEN 4
        ELSE 5
    END;

    IF v_years > 3 AND v_emp.salary < 85000 THEN
        v_raise_status := 'Raise recommended';
        v_proposed := 'RWF ' || TO_CHAR(v_emp.salary * 1.10, 'FM999,999');
    ELSE
        v_raise_status := 'No raise due';
        v_proposed := 'N/A';
    END IF;

    -- STEP 3: Department Peer Analysis via Implicit Cursor FOR Loop -------------
    v_max_salary := v_emp.salary;   -- Seed high-water mark with target employee's salary
    
    -- Automatically open, fetch, and close cursor over peer dataset
    FOR c IN (SELECT salary
              FROM   employees
              WHERE  department = v_emp.department
              AND    employee_id <> v_emp.employee_id) LOOP
        v_colleagues := v_colleagues + 1;
        
        IF c.salary > v_max_salary THEN
            v_max_salary := c.salary;
        END IF;
        
        IF c.salary > v_emp.salary THEN
            v_earn_more := v_earn_more + 1;
        END IF;
    END LOOP;

    -- STEP 4: Render Composite Executive Summary -------------------------------
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE(' EMPLOYEE PROFILE REPORT');
    DBMS_OUTPUT.PUT_LINE(' AUCA Staff Records System');
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name ||
                         ' (ID: ' || v_emp.employee_id || ')');
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
    DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(v_emp.hire_date, 'DD-MON-YY') ||
                         ' | Years of Service: ' || TO_CHAR(v_years, 'FM990.0'));
    DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_status);
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, 'FM999,999') ||
                         ' | Pay Grade: ' || v_grade);
    DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_status);
    DBMS_OUTPUT.PUT_LINE('Proposed Salary: ' || v_proposed);
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleagues);
    DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TO_CHAR(v_max_salary, 'FM999,999'));
    DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_earn_more);
    DBMS_OUTPUT.PUT_LINE('========================================');
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Employee 5 not found!');
END;
/

-- ===========================================
-- TASK G1: Plain SQL version of the E2 report
-- Student: SHEMA CEDRIC | ID: 29545
-- ===========================================
-- Replaces procedural cursors in PL/SQL (Task E2) by using one declarative SQL statement.
-- 1. Evaluates conditional metrics with aggregate functions with CASE expressions within them.
-- 2. Applies KEEP (DENSE_RANK FIRST …) syntax for analytical functions to get attributes
--    associated with extreme metrics (e.g., name for maximum salary) without self joins.

SELECT COUNT(*)                                         AS total_employees,
       SUM(salary)                                      AS total_salary_bill,
       ROUND(AVG(salary), 2)                            AS average_salary,
       COUNT(CASE WHEN salary > 75000 THEN 1 END)      AS high_earners,
       COUNT(CASE WHEN salary < 65000 THEN 1 END)      AS low_earners,
       MAX(first_name || ' ' || last_name)
           KEEP (DENSE_RANK FIRST ORDER BY salary DESC) AS highest_paid,
       MAX(salary)                                      AS highest_salary
FROM   employees
WHERE  department = 'Computer Science';
-- ===========================================
-- TASK E1: Basic LOOP - Tuition Fee Calculator
-- Student: SHEMA CEDRIC | ID: 29545
-- ===========================================
-- Shows the use of the INDEFINITE BASIC LOOP that is determined by EXIT WHEN conditions.
-- 1. Constant keyword is used to assign constant values of cost variables.
-- 2. Calculates running totals within the loop.
-- 3. Exits the loop structure when the limits of the threshold are reached.
-- 4. Handled the NO_DATA_FOUND exception in case database sequence limit is reached.

DECLARE
    c_fee_per_credit CONSTANT NUMBER := 150000;     -- Fixed per-credit tuition fee rate
    v_course_id      courses.course_id%TYPE := 101; -- Initial sequence pointer
    v_course_name    courses.course_name%TYPE;
    v_credits        courses.credits%TYPE;
    v_total_credits  NUMBER := 0;                   -- Running credit counter
    v_total_fee      NUMBER := 0;                   -- Running tuition cost accumulator
BEGIN
    LOOP
        -- Fetch row details based on current primary key pointer
        SELECT course_name, credits
        INTO   v_course_name, v_credits
        FROM   courses
        WHERE  course_id = v_course_id;

        -- Update cumulative values
        v_total_credits := v_total_credits + v_credits;
        v_total_fee     := v_total_fee + (v_credits * c_fee_per_credit);

        DBMS_OUTPUT.PUT_LINE('Added: ' || v_course_name || ' (' || v_credits ||
                             ') | Total: ' || v_total_credits || ' credits | RWF ' ||
                             TO_CHAR(v_total_fee, 'FM999,999,999'));

        -- Evaluate loop exit condition
        EXIT WHEN v_total_credits >= 15;
        
        -- Increment primary key pointer to process subsequent record
        v_course_id := v_course_id + 1;
    END LOOP;

    -- Output final summary and calculated metrics
    DBMS_OUTPUT.PUT_LINE('-------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Final total: ' || v_total_credits || ' credits | RWF ' ||
                         TO_CHAR(v_total_fee, 'FM999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Average cost per credit: RWF ' ||
                         TO_CHAR(v_total_fee / v_total_credits, 'FM999,999,999'));
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        -- Graceful fallback if course table sequence terminates early
        DBMS_OUTPUT.PUT_LINE('No more courses found. Total so far: ' ||
                             v_total_credits || ' credits');
END;
/

-- ===========================================
-- TASK E2: WHILE Loop - Computer Science Salary Report
-- Student: SHEMA CEDRIC | ID: 29545
-- ===========================================
-- Shows how to handle cursor manually through a WHILE loop that relies on %FOUND.
-- 1. Manually opens, fetches, checks, and closes the cursor for an active database.
-- 2. Incorporates primed fetching before loop.
-- 3. Maintains several summary variables, conditional measures, and peak values.

DECLARE
    -- Explicit cursor definition targeting a specific department
    CURSOR c_cs_emp IS
        SELECT first_name, last_name, salary
        FROM   employees
        WHERE  department = 'Computer Science';

    v_row         c_cs_emp%ROWTYPE;      -- Record container for fetched cursor rows
    v_count       NUMBER := 0;           -- Total processed record counter
    v_total       NUMBER := 0;           -- Running salary sum accumulator
    v_high        NUMBER := 0;           -- High-earner count (>75k)
    v_low         NUMBER := 0;           -- Standard/low earner count (<65k)
    v_max_salary  NUMBER := 0;           -- Top salary value tracker
    v_max_name    VARCHAR2(100);         -- Top earner name holder
BEGIN
    OPEN c_cs_emp;
    FETCH c_cs_emp INTO v_row;                 -- Priming fetch before loop entry
    
    -- Execute loop iterations while the active cursor continues returning valid rows
    WHILE c_cs_emp%FOUND LOOP
        v_count := v_count + 1;
        v_total := v_total + v_row.salary;

        -- Categorize salary brackets
        IF v_row.salary > 75000 THEN v_high := v_high + 1; END IF;
        IF v_row.salary < 65000 THEN v_low  := v_low  + 1; END IF;

        -- Track peak salary record details dynamically
        IF v_row.salary > v_max_salary THEN
            v_max_salary := v_row.salary;
            v_max_name   := v_row.first_name || ' ' || v_row.last_name;
        END IF;

        FETCH c_cs_emp INTO v_row;             -- Advance cursor pointer to next record
    END LOOP;
    CLOSE c_cs_emp;                            -- Clean up resources by closing the cursor

    -- Format and output aggregate summary report
    DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
    DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_count);
    DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TO_CHAR(v_total, 'FM999,999,999'));
    
    -- Zero-division check
    IF v_count > 0 THEN
        DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' ||
                             TO_CHAR(ROUND(v_total / v_count, 2), 'FM999,999,999.00'));
    END IF;
    
    DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high);
    DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low);
    DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_max_name || ' - RWF ' ||
                         TO_CHAR(v_max_salary, 'FM999,999,999'));
    DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/

-- ===========================================
-- TASK E3: FOR Loop - Academic Performance Table
-- Student: SHEMA CEDRIC | ID: 29545
-- ===========================================
-- Features numeric FOR loop iterations with built-in exception handling in block level.
-- 1. Loop iterations through a defined range of integer key of the sequence.
-- 2. Implementation of a stand-alone BEGIN-END block in the loop iterations.
-- 3. Handling of exceptions of missing sequence keys using NO_DATA_FOUND.

DECLARE
    v_name        VARCHAR2(100);
    v_gpa         students.gpa%TYPE;
    v_enrollments NUMBER;
    v_label       VARCHAR2(30);
    v_load        VARCHAR2(20);
    v_printed     NUMBER := 0;     -- Track actual rendered records
    v_summa NUMBER := 0;  v_magna NUMBER := 0;  v_cum NUMBER := 0;
    v_satis NUMBER := 0;  v_prob  NUMBER := 0;  -- Category tracking counters
BEGIN
    -- Iterate through a static integer key range
    FOR v_id IN 1001..1010 LOOP
        BEGIN
            -- Attempt data lookup for current iteration index key
            SELECT first_name || ' ' || last_name, gpa
            INTO   v_name, v_gpa
            FROM   students
            WHERE  student_id = v_id;

            SELECT COUNT(*) INTO v_enrollments
            FROM   enrollments
            WHERE  student_id = v_id;

            -- Determine academic performance label from GPA score ranges
            v_label := CASE
                WHEN v_gpa >= 3.9 THEN 'Summa Cum Laude'
                WHEN v_gpa >= 3.7 THEN 'Magna Cum Laude'
                WHEN v_gpa >= 3.5 THEN 'Cum Laude'
                WHEN v_gpa >= 3.0 THEN 'Satisfactory'
                ELSE 'Probation'
            END;

            -- Determine student workload based on active course enrollments
            v_load := CASE
                WHEN v_enrollments <= 1 THEN 'Under-enrolled'
                WHEN v_enrollments <= 3 THEN 'Normal Load'
                ELSE 'Full Load'
            END;

            -- Update category counters
            CASE v_label
                WHEN 'Summa Cum Laude' THEN v_summa := v_summa + 1;
                WHEN 'Magna Cum Laude' THEN v_magna := v_magna + 1;
                WHEN 'Cum Laude'        THEN v_cum   := v_cum + 1;
                WHEN 'Satisfactory'    THEN v_satis := v_satis + 1;
                ELSE                        v_prob  := v_prob + 1;
            END CASE;

            v_printed := v_printed + 1;
            DBMS_OUTPUT.PUT_LINE('ID:' || v_id || ' | ' || v_name || ' | GPA:' || v_gpa ||
                                 ' | ' || v_label || ' | ' || v_load);
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                -- Catch missing IDs locally so the loop continues uninterrupted
                NULL;
        END;
    END LOOP;

    -- Render execution summary counters
    DBMS_OUTPUT.PUT_LINE('-------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Students printed: ' || v_printed);
    DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa);
    DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_magna);
    DBMS_OUTPUT.PUT_LINE('Cum Laude: '       || v_cum);
    DBMS_OUTPUT.PUT_LINE('Satisfactory: '    || v_satis);
    DBMS_OUTPUT.PUT_LINE('Probation: '       || v_prob);
END;
/
-- ===========================================
-- TASK F1: Employee Profile Report (combined challenge)
-- Student: SHEMA CEDRIC | ID: 29545
-- ===========================================
-- Incorporation of PL/SQL techniques into a comprehensive analytical reporting process.
-- 1. Implementation of database query, date calculation, conditional construct, and sub-query techniques.
-- 2. Implementation of inline cursor FOR loop for sub-collections without manual cursor handling.
-- 3. Comparison of an individual’s metrics against group-based metrics.

DECLARE
    v_emp           employees%ROWTYPE;
    v_years         NUMBER;
    v_status        VARCHAR2(20);
    v_grade         NUMBER;
    v_raise_status  VARCHAR2(30);
    v_proposed      VARCHAR2(30);
    v_colleagues    NUMBER := 0;
    v_max_salary    NUMBER;
    v_earn_more     NUMBER := 0;
BEGIN
    -- STEP 1: Fetch Target Profile and Calculate Tenure Metrics ----------------
    SELECT * INTO v_emp FROM employees WHERE employee_id = 5;
    v_years := MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12;

    IF v_years < 2 THEN
        v_status := 'Probationary';
    ELSIF v_years <= 5 THEN
        v_status := 'Confirmed';
    ELSE
        v_status := 'Senior Staff';
    END IF;

    -- STEP 2: Assess Pay Grade and Calculate Compensation Adjustments -----------
    v_grade := CASE
        WHEN v_emp.salary < 50000 THEN 1
        WHEN v_emp.salary < 65000 THEN 2
        WHEN v_emp.salary < 80000 THEN 3
        WHEN v_emp.salary < 95000 THEN 4
        ELSE 5
    END;

    IF v_years > 3 AND v_emp.salary < 85000 THEN
        v_raise_status := 'Raise recommended';
        v_proposed := 'RWF ' || TO_CHAR(v_emp.salary * 1.10, 'FM999,999');
    ELSE
        v_raise_status := 'No raise due';
        v_proposed := 'N/A';
    END IF;

    -- STEP 3: Department Peer Analysis via Implicit Cursor FOR Loop -------------
    v_max_salary := v_emp.salary;   -- Seed high-water mark with target employee's salary
    
    -- Automatically open, fetch, and close cursor over peer dataset
    FOR c IN (SELECT salary
              FROM   employees
              WHERE  department = v_emp.department
              AND    employee_id <> v_emp.employee_id) LOOP
        v_colleagues := v_colleagues + 1;
        
        IF c.salary > v_max_salary THEN
            v_max_salary := c.salary;
        END IF;
        
        IF c.salary > v_emp.salary THEN
            v_earn_more := v_earn_more + 1;
        END IF;
    END LOOP;

    -- STEP 4: Render Composite Executive Summary -------------------------------
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE(' EMPLOYEE PROFILE REPORT');
    DBMS_OUTPUT.PUT_LINE(' AUCA Staff Records System');
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name ||
                         ' (ID: ' || v_emp.employee_id || ')');
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
    DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(v_emp.hire_date, 'DD-MON-YY') ||
                         ' | Years of Service: ' || TO_CHAR(v_years, 'FM990.0'));
    DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_status);
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, 'FM999,999') ||
                         ' | Pay Grade: ' || v_grade);
    DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_status);
    DBMS_OUTPUT.PUT_LINE('Proposed Salary: ' || v_proposed);
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleagues);
    DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TO_CHAR(v_max_salary, 'FM999,999'));
    DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_earn_more);
    DBMS_OUTPUT.PUT_LINE('========================================');
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Employee 5 not found!');
END;
/
-- ===========================================
-- TASK G1: Plain SQL version of the E2 report
-- Student: SHEMA CEDRIC | ID: 29545
-- ===========================================
-- Replaces procedural cursors in PL/SQL (Task E2) by using one declarative SQL statement.
-- 1. Evaluates conditional metrics with aggregate functions with CASE expressions within them.
-- 2. Applies KEEP (DENSE_RANK FIRST …) syntax for analytical functions to get attributes
--    associated with extreme metrics (e.g., name for maximum salary) without self joins.

SELECT COUNT(*)                                         AS total_employees,
       SUM(salary)                                      AS total_salary_bill,
       ROUND(AVG(salary), 2)                            AS average_salary,
       COUNT(CASE WHEN salary > 75000 THEN 1 END)      AS high_earners,
       COUNT(CASE WHEN salary < 65000 THEN 1 END)      AS low_earners,
       MAX(first_name || ' ' || last_name)
           KEEP (DENSE_RANK FIRST ORDER BY salary DESC) AS highest_paid,
       MAX(salary)                                      AS highest_salary
FROM   employees
WHERE  department = 'Computer Science';
