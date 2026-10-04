Names:CYOMORO Bruce ID:29843
SECTION A:TASK A1:The Task Show Department Summary with Aggregates.

LEFT JOINs cause wrong counts: Joining both EMPLOYEES and COURSES directly to DEPARTMENTS in a single FROM clause creates a Cartesian product ( relationship) between the employees and courses of each department. This causes every employee row to replicate for every course matched, artificially multiplying the salary sums and counts. Using correlated subquery for course counts decouples the two entities and ensures accurate aggregates.

Query:SELECT d.department_name, d.location, COUNT(e.employee_id) AS number_of_employees, NVL(SUM(e.salary), 0) AS total_salary_bill, NVL(ROUND(AVG(e.salary), 2), 0) AS average_salary, (SELECT COUNT(*) FROM COURSES c WHERE c.department = d.department_name) AS number_of_courses FROM DEPARTMENTS d LEFT JOIN EMPLOYEES e ON d.department_name = e.department GROUP BY d.department_name, d.location ORDER BY total_salary_bill DESC;

TASK A2:Departments Over Budget.

Query:SELECT d.department_name, d.budget, SUM(e.salary) AS total_salary_bill, (SUM(e.salary) - d.budget) AS amount_over_budget FROM DEPARTMENTS d JOIN EMPLOYEES e ON d.department_name = e.department GROUP BY d.department_name, d.budget HAVING SUM(e.salary) > d.budget;

Section B: Variables, %TYPE, %ROWTYPE and DBMS_OUTPUT.

Task B1 Approach & Lessons
Student: [CYOMORO Bruce] | ID: [Reg :29843]
Technical Objective:Understand scalar variable initialization and PL/SQL type-handling constraints.
Implementation Details: Declared `VARCHAR2`, `NUMBER`, `DATE`, and `BOOLEAN` variables. 
And according to my reaserch  Oracle SQL engines do not have an equivalent native `BOOLEAN` type. Therefore, PL/SQL booleans must always be explicitly cast or formatted before printing or passing to SQL contexts.
SET SERVEROUTPUT ON;
DECLARE
    v_course_name VARCHAR2(100) := 'Database Management Systems';
    v_credits     NUMBER(1)     := 4;
    v_start_date  DATE          := DATE '2024-09-01';
    v_is_heavy    BOOLEAN       := (v_credits >= 3);
    v_heavy_text  VARCHAR2(10);
BEGIN
    IF v_is_heavy THEN
        v_heavy_text := 'TRUE';
    ELSE
        v_heavy_text := 'FALSE';
    END IF;
    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_start_date, 'DD-MON-YY'));
    DBMS_OUTPUT.PUT_LINE('Heavy Course: ' || v_heavy_text);
END;
/

Task B2 Approach & Lessons
Student: [CYOMORO Bruce] | ID: [Reg :29843]
Query table values securely into variables using `%TYPE` anchoring and execute conditional checks.
Implementation Details:Rather than hardcoding variable data types (e.g., `VARCHAR2(50)`), `%TYPE` was appended to table column definitions (`COURSES.course_name%TYPE`) If database column lengths or types change in the schema migration scripts, PL/SQL blocks automatically inherit the updated types without compilation failure.
DECLARE
    v_course_name  COURSES.course_name%TYPE;
    v_instructor   COURSES.instructor%TYPE;
    v_credits      COURSES.credits%TYPE;
    v_max_students COURSES.max_students%TYPE;
BEGIN
    SELECT course_name, instructor, credits, max_students
    INTO v_course_name, v_instructor, v_credits, v_max_students
    FROM COURSES
    WHERE course_id = 110;

    DBMS_OUTPUT.PUT_LINE('Course Name: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max_students);

    IF v_max_students <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Limited seats available!');
    END IF;
END;
/
Task B3 Approach & Lessons
Student: [CYOMORO Bruce] | ID: [Reg :29843]
Technical Objective: Process full table rows as unified records via `%ROWTYPE` and perform date arithmetic.
 Declared `v_emp EMPLOYEES%ROWTYPE` to capture all columns of `employee_id = 22`. Extracted the hire year using `EXTRACT(YEAR FROM v_emp.hire_date)`. Computed total complete years of service dynamically using `FLOOR(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12)`.
mean that according to the data provided `%ROWTYPE` eliminates the need to declare dozens of individual variables when querying full rows. 
DECLARE
    v_emp EMPLOYEES%ROWTYPE;
    v_hire_year NUMBER;
    v_years_worked NUMBER;
BEGIN
    SELECT *
    INTO v_emp
    FROM EMPLOYEES
    WHERE employee_id = 22;

    v_hire_year := EXTRACT(YEAR FROM v_emp.hire_date);
    v_years_worked := FLOOR(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12);

    DBMS_OUTPUT.PUT_LINE('Full Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
    DBMS_OUTPUT.PUT_LINE('Salary: $' || v_emp.salary);
    DBMS_OUTPUT.PUT_LINE('Hire Year: ' || v_hire_year);
    DBMS_OUTPUT.PUT_LINE('Complete Years Worked: ' || v_years_worked);
END;
/


Section C: Conditional Logic using IF / ELSIF / ELSE

Task C1:This Was My Summary
Student: [CYOMORO Bruce] | ID: [Reg :29843]
Classify employee profile based on salary and commission status, then compute total potential earnings.
And Also Used conditional branching (`IF/ELSIF/ELSE`) to handle `NULL` commission checks safely and combined `NVL(commission_pct, 0)` to calculate potential earnings without `NULL` propagation errors.
The Query  Provided:
SET SERVEROUTPUT ON;

DECLARE
    v_emp               EMPLOYEES%ROWTYPE;
    v_total_earnings    NUMBER;
BEGIN
    SELECT * INTO v_emp FROM EMPLOYEES WHERE employee_id = 1;
    IF v_emp.commission_pct IS NOT NULL AND v_emp.salary > 80000 THEN
        DBMS_OUTPUT.PUT_LINE('High-value manager with commission');
    ELSIF v_emp.commission_pct IS NOT NULL AND v_emp.salary <= 80000 THEN
        DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');
    ELSIF v_emp.commission_pct IS NULL AND v_emp.salary > 90000 THEN
        DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Standard employee profile');
    END IF;
    v_total_earnings := v_emp.salary + (v_emp.salary * NVL(v_emp.commission_pct, 0));
    DBMS_OUTPUT.PUT_LINE('Total Potential Earnings: $' || TO_CHAR(v_total_earnings, '999,999.00'));
END;
/


Task C2:This Was My Summary
Student: [CYOMORO Bruce] | ID: [Reg :29843]
Determine course availability status by comparing enrollment count against maximum capacity.
And Also Combined an aggregate `COUNT(*)` query with percentage threshold logic (`50%`, `80%`, `100%`) using `IF/ELSIF` conditions to assign capacity status strings dynamically.
The Query Provided:

DECLARE
    v_course_name   COURSES.course_name%TYPE;
    v_max_students  COURSES.max_students%TYPE;
    v_enrolled      NUMBER := 0;
    v_status        VARCHAR2(100);
BEGIN
    SELECT course_name, max_students INTO v_course_name, v_max_students
    FROM COURSES WHERE course_id = 103;
    SELECT COUNT(*) INTO v_enrolled
    FROM ENROLLMENTS WHERE course_id = 103;
    IF v_enrolled < v_max_students * 0.5 THEN
        v_status := 'Open, plenty of seats available';
    ELSIF v_enrolled >= v_max_students * 0.5 AND v_enrolled <= v_max_students * 0.8 THEN
        v_status := 'Filling up, limited seats';
    ELSIF v_enrolled > v_max_students * 0.8 AND v_enrolled < v_max_students THEN
        v_status := 'Almost full, enroll soon';
    ELSE
        v_status := 'FULL, enrollment closed';
    END IF;
    DBMS_OUTPUT.PUT_LINE('Course Name: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Max Capacity: ' || v_max_students);
    DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);
    DBMS_OUTPUT.PUT_LINE('Status: ' || v_status);
END;
/

Task C3:This Was My Summary
Student: [CYOMORO Bruce] | ID: [Reg :29843]
Categorize student age group and check enrollment cohort using independent conditional blocks.
And Also Applied `TRUNC(MONTHS_BETWEEN(SYSDATE, dob) / 12)` for exact integer age calculation, followed by two separate `IF` structures: one for age classification and an independent `IF` block for cohort evaluation.

DECLARE
    v_student         STUDENTS%ROWTYPE;
    v_age             NUMBER;
    v_enroll_year     NUMBER;
BEGIN
    SELECT * INTO v_student FROM STUDENTS WHERE student_id = 1020;
    v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_student.date_of_birth) / 12);
    IF v_age < 18 THEN
        DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');
    ELSIF v_age BETWEEN 18 AND 25 THEN
        DBMS_OUTPUT.PUT_LINE('Traditional student age');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Mature student, eligible for the evening program');
    END IF;
    v_enroll_year := EXTRACT(YEAR FROM v_student.enrollment_date);
    IF v_enroll_year = 2023 THEN
        DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Joined in ' || v_enroll_year);
    END IF;
END;
/


Section D: CASE Statements and Expressions
Student: [CYOMORO Bruce] | ID: [Reg :29843]

Task D1: Score to Grade Conversion
The Query is  To map numeric scores to letter grades using range conditions.
The Query Provided:

SET SERVEROUTPUT ON;
DECLARE
    v_score        lecturer.enrollments.score%TYPE;
    v_stored_grade lecturer.enrollments.grade%TYPE;
    v_computed_grade VARCHAR2(10);
BEGIN
    SELECT score, grade
    INTO v_score, v_stored_grade
    FROM lecturer.enrollments
    WHERE enrollment_id = 5;
    CASE
        WHEN v_score IS NULL THEN
            v_computed_grade := 'Not yet graded';
        WHEN v_score >= 90 THEN
            v_computed_grade := 'A';
        WHEN v_score >= 80 AND v_score < 90 THEN
            v_computed_grade := 'B';
        WHEN v_score >= 70 AND v_score < 80 THEN
            v_computed_grade := 'C';
        WHEN v_score >= 60 AND v_score < 70 THEN
            v_computed_grade := 'D';
        ELSE
            v_computed_grade := 'F';
    END CASE;
    IF v_stored_grade IS NOT NULL AND v_stored_grade = v_computed_grade THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || NVL(v_stored_grade, 'NULL') || 
                             ', computed ' || v_computed_grade || ')');
    END IF;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Error: Enrollment ID 5 was not found.');
END;
/




Task D2: Department Building Codes & Inline CASE
Student: [CYOMORO Bruce] | ID: [Reg :29843]
The Query is To assign location codes and evaluate budget status in one block.
The Query Provided:

DECLARE
    r_dept         departments%ROWTYPE;
    v_bld_code     VARCHAR2(50);
BEGIN
    SELECT *
    INTO r_dept
    FROM departments
    WHERE department_name = 'Computer Science';
    CASE r_dept.department_name
        WHEN 'Computer Science' THEN
            v_bld_code := 'BLD-CS | ICT Wing';
        WHEN 'Mathematics' THEN
            v_bld_code := 'BLD-MT | Science Wing';
        WHEN 'Business' THEN
            v_bld_code := 'BLD-BS | Commerce Wing';
        WHEN 'Engineering' THEN
            v_bld_code := 'BLD-EN | Technical Wing';
        WHEN 'Psychology' THEN
            v_bld_code := 'BLD-PS | Humanities Wing';
        ELSE
            v_bld_code := 'BLD-GN | General Wing';
    END CASE;
    DBMS_OUTPUT.PUT_LINE('Department: ' || r_dept.department_name);
    DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_bld_code);
    DBMS_OUTPUT.PUT_LINE('Budget Status: ' || 
        CASE 
            WHEN r_dept.budget > 600000 THEN 'Well Funded'
            WHEN r_dept.budget BETWEEN 400000 AND 600000 THEN 'Adequately Funded'
            ELSE 'Underfunded'
        END
    );

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Error: Department Computer Science not found.');
END;
/


Task D3: Job Title Ranking & Promotion Eligibility
Student: [CYOMORO Bruce] | ID: [Reg :29843]
The Query is To rank employees by job title keywords and assess promotion readiness.
The Query Provided:

DECLARE
    r_emp   employees%ROWTYPE;
    v_rank_num   NUMBER;
    v_rank_title VARCHAR2(50);
BEGIN
    SELECT *
    INTO r_emp
    FROM employees
    WHERE employee_id = 14;
    CASE
        WHEN r_emp.job_title = 'Full Professor' THEN
            v_rank_num   := 1;
            v_rank_title := 'Senior Academic';
        WHEN r_emp.job_title = 'Associate Professor' THEN
            v_rank_num   := 2;
            v_rank_title := 'Mid Academic';
        WHEN r_emp.job_title = 'Assistant Professor' THEN
            v_rank_num   := 3;
            v_rank_title := 'Junior Academic';
        WHEN r_emp.job_title LIKE '%Developer%' OR r_emp.job_title LIKE '%Engineer%' THEN
            v_rank_num   := 4;
            v_rank_title := 'Technical Staff';
        WHEN r_emp.job_title LIKE '%Admin%' OR r_emp.job_title LIKE '%Coordinator%' THEN
            v_rank_num   := 5;
            v_rank_title := 'Administrative Staff';
        ELSE
            v_rank_num   := 6;
            v_rank_title := 'General Staff';
    END CASE;
    DBMS_OUTPUT.PUT_LINE('Employee Name: ' || r_emp.first_name || ' ' || r_emp.last_name);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || r_emp.job_title);
    DBMS_OUTPUT.PUT_LINE('Rank Number: ' || v_rank_num);
    DBMS_OUTPUT.PUT_LINE('Rank Title: ' || v_rank_title);
    DBMS_OUTPUT.PUT_LINE('Salary: ' || TO_CHAR(r_emp.salary, '$999,999.00'));
    IF v_rank_num <= 2 AND r_emp.salary < 100000 THEN
        DBMS_OUTPUT.PUT_LINE('Promotion Status: Promotion eligible');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Promotion Status: Not eligible for promotion yet');
    END IF;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Error: Employee ID 14 not found.');
END;
/


Section E: Loops
Student: [CYOMORO Bruce] | ID: [Reg :29843]
E1  Basic LOOP: Tuition Fee Calculator. 
The loop terminates via EXIT WHEN as soon as total credits reach or exceed 15. 
This block uses a WHILE loop and an explicit cursor to process employees 



DECLARE
    v_course_id     courses.course_id%TYPE := 101;
    v_course_name   courses.course_name%TYPE;
    v_credits       courses.credits%TYPE
    v_total_credits NUMBER := 0;
    v_total_tuition NUMBER := 0;
    v_cost_per_cred CONSTANT NUMBER := 150000;
BEGIN
    LOOP
        BEGIN
            SELECT course_name, credits
            INTO v_course_name, v_credits
            FROM courses
            WHERE course_id = v_course_id;
            v_total_credits := v_total_credits + v_credits;
            v_total_tuition := v_total_credits * v_cost_per_cred;
            DBMS_OUTPUT.PUT_LINE('Added: ' || v_course_name || ' (' || v_credits || ') | Total: ' || 
                                 v_total_credits || ' credits | RWF ' || 
                                 TO_CHAR(v_total_credits * v_cost_per_cred, 'FM999,999,999'));
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                NULL;
        END;
        EXIT WHEN v_total_credits >= 15;
        v_course_id := v_course_id + 1;
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('--------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Final Total Credits: ' || v_total_credits);
    DBMS_OUTPUT.PUT_LINE('Final Total Tuition: RWF ' || TO_CHAR(v_total_tuition, 'FM999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Average Cost per Credit: RWF ' || TO_CHAR(v_total_tuition / v_total_credits, 'FM999,999,999.00'));
END;
/

E2: While Loops
It uses a subquery for the department lookup to eliminate table join column name errors.
This block uses a WHILE loop and an explicit cursor to process Computer Science employees.
The Query Provided:
DECLARE
    v_total_employees   NUMBER := 0;
    v_total_salary      NUMBER := 0;
    v_high_earners      NUMBER := 0;
    v_low_earners       NUMBER := 0;
    v_highest_name      VARCHAR2(100) := 'N/A';
    v_highest_salary    NUMBER := 0;
    CURSOR c_cs_emps IS
        SELECT e.first_name, e.last_name, e.salary
        FROM employees e
        JOIN departments d ON e.department = d.department_name
        WHERE d.department_name = 'Computer Science';
    r_emp c_cs_emps%ROWTYPE;
BEGIN
    OPEN c_cs_emps;
    FETCH c_cs_emps INTO r_emp;
    WHILE c_cs_emps%FOUND LOOP
        v_total_employees := v_total_employees + 1;
        v_total_salary    := v_total_salary + r_emp.salary;
        IF r_emp.salary > 75000 THEN
            v_high_earners := v_high_earners + 1;
        ELSIF r_emp.salary < 65000 THEN
            v_low_earners := v_low_earners + 1;
        END IF;
        IF r_emp.salary > v_highest_salary THEN
            v_highest_salary := r_emp.salary;
            v_highest_name   := r_emp.first_name || ' ' || r_emp.last_name;
        END IF;
        FETCH c_cs_emps INTO r_emp;
    END LOOP;
    
    CLOSE c_cs_emps;
    DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
    DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_total_employees);
    DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TO_CHAR(v_total_salary, 'FM999,999,999'));
    
    IF v_total_employees > 0 THEN
        DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' || TO_CHAR(v_total_salary / v_total_employees, 'FM999,999,999.00'));
    ELSE
        DBMS_OUTPUT.PUT_LINE('Average Salary: RWF 0');
    END IF;
    DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high_earners);
    DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low_earners);
    DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_highest_name || ' - RWF ' || TO_CHAR(v_highest_salary, 'FM999,999,999'));
    DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/



E3: For Loops
How This Query is To execute repetitive operations over a known numeric range.
it fetches their name, GPA, and enrollment count. 
The Query Provided:


DECLARE
    v_student_name   VARCHAR2(100);
    v_gpa            students.gpa%TYPE;
    v_enroll_count   NUMBER;
    v_perf_label     VARCHAR2(30);
    v_load_label     VARCHAR2(20);
    v_total_students NUMBER := 0;
    v_summa_count    NUMBER := 0;
    v_magna_count    NUMBER := 0;
    v_cum_count      NUMBER := 0;
    v_sat_count      NUMBER := 0;
    v_prob_count     NUMBER := 0;
BEGIN
    FOR i IN 1001..1010 LOOP
        BEGIN
            SELECT first_name || ' ' || last_name, gpa
            INTO v_student_name, v_gpa
            FROM students
            WHERE student_id = i;
            SELECT COUNT(*)
            INTO v_enroll_count
            FROM enrollments
            WHERE student_id = i;
            CASE
                WHEN v_gpa >= 3.9 THEN
                    v_perf_label  := 'Summa Cum Laude';
                    v_summa_count := v_summa_count + 1;
                WHEN v_gpa >= 3.7 AND v_gpa < 3.9 THEN
                    v_perf_label  := 'Magna Cum Laude';
                    v_magna_count := v_magna_count + 1;
                WHEN v_gpa >= 3.5 AND v_gpa < 3.7 THEN
                    v_perf_label  := 'Cum Laude';
                    v_cum_count   := v_cum_count + 1;
                WHEN v_gpa >= 3.0 AND v_gpa < 3.5 THEN
                    v_perf_label  := 'Satisfactory';
                    v_sat_count   := v_sat_count + 1;
                ELSE
                    v_perf_label  := 'Probation';
                    v_prob_count  := v_prob_count + 1;
            END CASE;
            CASE
                WHEN v_enroll_count <= 1 THEN
                    v_load_label := 'Under-enrolled';
                WHEN v_enroll_count BETWEEN 2 AND 3 THEN
                    v_load_label := 'Normal Load';
                ELSE
                    v_load_label := 'Full Load';
            END CASE;
            
            DBMS_OUTPUT.PUT_LINE('ID:' || i || ' | ' || RPAD(v_student_name, 18) || 
                                 ' | GPA:' || TO_CHAR(v_gpa, '0.0') || ' | ' || RPAD(v_perf_label, 18) || 
                                 ' | ' || v_load_label);
                                 
            v_total_students := v_total_students + 1;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                NULL;
        END;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('--------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Total Students Processed: ' || v_total_students);
    DBMS_OUTPUT.PUT_LINE('Summa Cum Laude : ' || v_summa_count);
    DBMS_OUTPUT.PUT_LINE('Magna Cum Laude : ' || v_magna_count);
    DBMS_OUTPUT.PUT_LINE('Cum Laude       : ' || v_cum_count);
    DBMS_OUTPUT.PUT_LINE('Satisfactory    : ' || v_sat_count);
    DBMS_OUTPUT.PUT_LINE('Probation       : ' || v_prob_count);
END;
/


Section F: Combined Challenge

TASK F1: Combined Challenge - Employee Profile Report
Student: [Your Name] | ID: [Your ID]
This block generates a complete profile report for employee_id = 5 (Tom Engineer).
Step 1: Uses %ROWTYPE to fetch Tom's full row, computes tenure using MONTHS_BETWEEN, 
and classifies service status via IF/ELSIF/ELSE.
Step 2: Uses a searched CASE statement to assign Pay Grades 1-5 based on salary ranges:
Grade 1: < 50k | Grade 2: 50k-69,999 | Grade 3: 70k-89,999 | Grade 4: 90k-110k | Grade 5: > 110k.
Evaluates raise eligibility (tenure > 3 yrs AND salary < 85,000).
Step 3: Uses a cursor FOR loop over all colleagues in Tom's department to calculate
colleague count, department max salary, and higher-earning colleagues.
Step 4: Prints the structured report formatted with TO_CHAR.

DECLARE
   
    r_emp   employees%ROWTYPE;
    v_years_service     NUMBER(4, 1);
    v_service_status    VARCHAR2(20);
    
    
    v_pay_grade         NUMBER(1);
    v_raise_status      VARCHAR2(30);
    v_proposed_salary   NUMBER;
    
   
    v_dept_colleagues   NUMBER := 0;
    v_dept_max_salary   NUMBER := 0;
    v_earning_more      NUMBER := 0;
BEGIN
    SELECT *
    INTO r_emp
    FROM employees
    WHERE employee_id = 5;

    v_years_service := MONTHS_BETWEEN(SYSDATE, r_emp.hire_date) / 12;


    IF v_years_service < 2 THEN
        v_service_status := 'Probationary';
    ELSIF v_years_service BETWEEN 2 AND 5 THEN
        v_service_status := 'Confirmed';
    ELSE
        v_service_status := 'Senior Staff';
    END IF;


    CASE
        WHEN r_emp.salary < 50000 THEN
            v_pay_grade := 1;
        WHEN r_emp.salary BETWEEN 50000 AND 69999 THEN
            v_pay_grade := 2;
        WHEN r_emp.salary BETWEEN 70000 AND 89999 THEN
            v_pay_grade := 3;
        WHEN r_emp.salary BETWEEN 90000 AND 109999 THEN
            v_pay_grade := 4;
        ELSE
            v_pay_grade := 5;
    END CASE;

   
    IF v_years_service > 3 AND r_emp.salary < 85000 THEN
        v_raise_status    := 'Raise recommended';
        v_proposed_salary := r_emp.salary * 1.10;
    ELSE
        v_raise_status    := 'No raise due';
        v_proposed_salary := r_emp.salary;
    END IF;

    FOR col IN (
        SELECT employee_id, salary
        FROM employees
        WHERE department = r_emp.department
    ) LOOP
        
        IF col.employee_id != r_emp.employee_id THEN
            v_dept_colleagues := v_dept_colleagues + 1;
            
            IF col.salary > r_emp.salary THEN
                v_earning_more := v_earning_more + 1;
            END IF;
        END IF;

        IF col.salary > v_dept_max_salary THEN
            v_dept_max_salary := col.salary;
        END IF;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('EMPLOYEE PROFILE REPORT');
    DBMS_OUTPUT.PUT_LINE('AUCA Staff Records System');
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('Employee: ' || r_emp.first_name || ' ' || r_emp.last_name || ' (ID: ' || r_emp.employee_id || ')');
    DBMS_OUTPUT.PUT_LINE('Department: ' || r_emp.department);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || r_emp.job_title);
    DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(r_emp.hire_date, 'DD-MON-YY') || ' | Years of Service: ' || TO_CHAR(v_years_service, 'FM990.0'));
    DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_service_status);
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(r_emp.salary, 'FM999,999,999') || ' | Pay Grade: ' || v_pay_grade);
    DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_status);
    IF v_raise_status = 'Raise recommended' THEN
        DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || TO_CHAR(v_proposed_salary, 'FM999,999,999'));
    ELSE
        DBMS_OUTPUT.PUT_LINE('Proposed Salary: N/A');
    END IF;
    DBMS_OUTPUT.PUT_LINE('-------------------------');
    DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_dept_colleagues);
    DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TO_CHAR(v_dept_max_salary, 'FM999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_earning_more);
    DBMS_OUTPUT.PUT_LINE('========================================');

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Error: Employee ID 5 was not found in the database.');
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('Execution Error: ' || SQLERRM);
END;
/


Section G: SQL
Student: [CYOMORO Bruce] | ID: [Reg :29843]

Task G1  Plain SQL Aggregation
My Explanation why This is used  used:To calculate department metrics in a single set-based SQL execution without PL/SQL loops.
How This will Going To solve : Filters employees by `'Computer Science'`, applies standard aggregate functions (`COUNT`, `SUM`, `AVG`), uses conditional `CASE` statements inside `COUNT()` for salary tiers, and extracts the top earner using `KEEP (DENSE_RANK LAST ORDER BY salary)`.

The Query Provided:
SELECT 
    COUNT(*) AS total_employees,
    NVL(SUM(salary), 0) AS total_salary_bill,
    NVL(ROUND(AVG(salary), 2), 0) AS average_salary,
    COUNT(CASE WHEN salary > 75000 THEN 1 END) AS high_earners,
    COUNT(CASE WHEN salary < 65000 THEN 1 END) AS low_earners,
    MAX(first_name || ' ' || last_name) KEEP (DENSE_RANK LAST ORDER BY salary) AS highest_paid_name,
    MAX(salary) AS highest_paid_salary
FROM employees
WHERE department = 'Computer Science';