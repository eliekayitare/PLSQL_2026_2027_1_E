-----Section A: SQL Recap
---- question 1: Using LEFT JOIN to join table Department and Employees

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
ORDER BY
    total_salary_bill DESC;
    
    
    
----- question 2 by using GROUP BY AND HAVING ----

SELECT
    d.department_name,
    d.budget,
    SUM(e.salary) AS total_salary_bill,
    SUM(e.salary) - d.budget AS amount_over_budget
FROM departments d
JOIN employees e
    ON e.department = d.department_name
GROUP BY
    d.department_name,
    d.budget
HAVING SUM(e.salary) > d.budget
ORDER BY
    amount_over_budget DESC;
    
    
----Section B: Variables, %TYPE, %ROWTYPE and DBMS_OUTPUT

/*block that declares and initializes the variables, then
prints all four values in a formatted way */

SET SERVEROUTPUT ON
DECLARE
    v_course_name VARCHAR2(100) := 'Database Management Systems';
    v_credits NUMBER(1) := 4;
    v_semester_start DATE := DATE '2024-09-01';
    v_heavy_course BOOLEAN;
BEGIN

    IF v_credits >= 3 THEN
        v_heavy_course := TRUE;
    ELSE
        v_heavy_course := FALSE;
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Semester Start: ' ||
                         TO_CHAR(v_semester_start, 'DD-MON-YY'));

    IF v_heavy_course THEN
        DBMS_OUTPUT.PUT_LINE('Heavy Course: TRUE');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Heavy Course: FALSE');
    END IF;
END;
/

/* B2 Using SELECT INTO and variables declared with %TYPE, fetch the course name,
instructor, credits and max_students of course_id 110 (Machine Learning) and print them. If the
course has 25 or fewer seats (max_students), also print 'Limited seats available!'.*/

SET SERVEROUTPUT ON 
DECLARE
    v_course_name courses.course_name%TYPE;
    v_instructor courses.instructor%TYPE;
    v_credits courses.credits%TYPE;
    v_max_students courses.max_students%TYPE;
BEGIN

    SELECT course_name,
           instructor,
           credits,
           max_students
    INTO v_course_name,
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


/* Declare a variable of type employees%ROWTYPE and fetch the full row for
employee_id 22 (Amy, Full Professor) into it. Print her full name, department, salary and hire year
(use EXTRACT(YEAR FROM hire_date)). Then calculate and print how many complete years
she has worked at the university */

SET SERVEROUPUT ON 
DECLARE
    v_employee employees%ROWTYPE;
    v_years_worked NUMBER;
BEGIN

    SELECT *
    INTO v_employee
    FROM employees
    WHERE employee_id = 22;

    v_years_worked :=
        TRUNC(MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12);

    DBMS_OUTPUT.PUT_LINE(
        'Full Name: ' ||
        v_employee.first_name || ' ' ||
        v_employee.last_name
    );

    DBMS_OUTPUT.PUT_LINE(
        'Department: ' || v_employee.department
    );

    DBMS_OUTPUT.PUT_LINE(
        'Salary: RWF ' || v_employee.salary
    );

    DBMS_OUTPUT.PUT_LINE(
        'Hire Year: ' ||
        EXTRACT(YEAR FROM v_employee.hire_date)
    );

    DBMS_OUTPUT.PUT_LINE(
        'Complete Years Worked: ' || v_years_worked
    );

END;
/

------- Section C: IF / ELSIF / ELSE Conditions

/* Employee Commission Checker. Fetch employee_id 1 (John Manager). Using
IF/ELSIF/ELSE */

SET SERVEROUTPUT ON 
DECLARE
    v_salary employees.salary%TYPE;
    v_commission employees.commission_pct%TYPE;
    v_total_earnings NUMBER;
BEGIN

    SELECT salary, commission_pct
    INTO v_salary, v_commission
    FROM employees
    WHERE employee_id = 1;

    IF v_commission IS NOT NULL AND v_salary > 80000 THEN
        DBMS_OUTPUT.PUT_LINE(
            'High-value manager with commission'
        );

    ELSIF v_commission IS NOT NULL AND v_salary <= 80000 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Manager with commission, standard tier'
        );

    ELSIF v_commission IS NULL AND v_salary > 90000 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Senior employee, consider adding a commission incentive'
        );

    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Standard employee profile'
        );
    END IF;

    v_total_earnings :=
        v_salary + (v_salary * NVL(v_commission, 0));

    DBMS_OUTPUT.PUT_LINE(
        'Total Potential Earnings: RWF ' || v_total_earnings
    );

END;
/

----------------------------------------------

/* C2 Course Availability Check. Fetch course_id 103 (PL/SQL Programming) and count
the students enrolled in it using the ENROLLMENTS table */

SET SERVEROUTPUT ON
DECLARE
    v_course_name courses.course_name%TYPE;
    v_max_students courses.max_students%TYPE;
    v_enrolled NUMBER;
    v_status VARCHAR2(100);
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
    DBMS_OUTPUT.PUT_LINE('Availability Status: ' || v_status);

END;
/

/* C3 Student Age Check. Fetch student_id 1020 (Tom Clark) and calculate his age in whole
years with TRUNC(MONTHS_BETWEEN(SYSDATE, date_of_birth) / 12) */

SET SERVEROUTPUT ON
DECLARE
    v_student_name students.first_name%TYPE;
    v_date_of_birth students.date_of_birth%TYPE;
    v_enrollment_date students.enrollment_date%TYPE;
    v_age NUMBER;
BEGIN

    SELECT first_name,
           date_of_birth,
           enrollment_date
    INTO v_student_name,
         v_date_of_birth,
         v_enrollment_date
    FROM students
    WHERE student_id = 1020;

    v_age := TRUNC(
        MONTHS_BETWEEN(SYSDATE, v_date_of_birth) / 12
    );

    DBMS_OUTPUT.PUT_LINE('Student: ' || v_student_name);
    DBMS_OUTPUT.PUT_LINE('Age: ' || v_age);

    IF v_age < 18 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Minor student, parental consent required'
        );

    ELSIF v_age <= 25 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Traditional student age'
        );

    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Mature student, eligible for the evening program'
        );
    END IF;

    IF EXTRACT(YEAR FROM v_enrollment_date) = 2023 THEN
        DBMS_OUTPUT.PUT_LINE(
            'First-year cohort (2023)'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Joined in ' ||
            EXTRACT(YEAR FROM v_enrollment_date)
        );
    END IF;

END;
/
-----  Section D
/* D1 Score to Grade Conversion.*/

SET SERVEROUTPUT ON
DECLARE
    v_score        NUMBER;
    v_stored_grade VARCHAR2(10);
    v_comp_grade   VARCHAR2(20);
BEGIN
    -- Fetch the score and stored grade for enrollment_id 5
    SELECT score, grade
    INTO v_score, v_stored_grade
    FROM enrollments
    WHERE enrollment_id = 5;

    -- Evaluates score using a searched CASE statement
    CASE 
        WHEN v_score IS NULL THEN v_comp_grade := 'Not yet graded';
        WHEN v_score >= 90   THEN v_comp_grade := 'A';
        WHEN v_score >= 80   THEN v_comp_grade := 'B';
        WHEN v_score >= 70   THEN v_comp_grade := 'C';
        WHEN v_score >= 60   THEN v_comp_grade := 'D';
        ELSE v_comp_grade := 'F';
    END CASE;

    -- Compare computed grade with stored grade and output results
    IF (v_stored_grade = v_comp_grade) OR (v_stored_grade IS NULL AND v_comp_grade = 'Not yet graded') THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || NVL(v_stored_grade, 'NULL') || ', computed ' || v_comp_grade || ')');
    END IF;
    
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Error: Enrollment ID 5 does not exist.');
END;
/


/*D2 (5 pts). Department Building Codes.*/

SET SERVEROUTPUT ON
DECLARE
    v_dept           departments%ROWTYPE;
    v_building_code  VARCHAR2(50);
BEGIN

    SELECT *
    INTO v_dept
    FROM departments
    WHERE department_name = 'Computer Science'
      AND ROWNUM = 1; -- Prevents ORA-01422


    CASE v_dept.department_name
        WHEN 'Computer Science' THEN v_building_code := 'BLD-CS | ICT Wing';
        WHEN 'Mathematics'      THEN v_building_code := 'BLD-MT | Science Wing';
        WHEN 'Business'         THEN v_building_code := 'BLD-BS | Commerce Wing';
        WHEN 'Engineering'      THEN v_building_code := 'BLD-EN | Technical Wing';
        WHEN 'Psychology'       THEN v_building_code := 'BLD-PS | Humanities Wing';
        ELSE                         v_building_code := 'BLD-GN | General Wing';
    END CASE;

    DBMS_OUTPUT.PUT_LINE('Department: ' || v_dept.department_name);
    DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_building_code);

    DBMS_OUTPUT.PUT_LINE('Budget Status: ' || 
        CASE 
            WHEN v_dept.budget > 600000 THEN 'Well Funded'
            WHEN v_dept.budget >= 400000 THEN 'Adequately Funded'
            ELSE 'Underfunded'
        END
    );
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Error: Computer Science department not found.');
    WHEN TOO_MANY_ROWS THEN
        DBMS_OUTPUT.PUT_LINE('Error: Multiple rows returned.');
END;
/

/*Job Title Rank. Fetch employee_id 14 (Nina, Assistant Professor). */

SET SERVEROUTPUT ON
DECLARE
    v_emp_id       employees.employee_id%TYPE := 14;
    v_first_name   employees.first_name%TYPE;
    v_job_title    employees.job_title%TYPE;
    v_salary       employees.salary%TYPE;
    
    v_rank_num     NUMBER;
    v_rank_title   VARCHAR2(50);
BEGIN
 
    SELECT first_name, job_title, salary
    INTO v_first_name, v_job_title, v_salary
    FROM employees
    WHERE employee_id = v_emp_id;

 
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


    DBMS_OUTPUT.PUT_LINE('Employee Name: ' || v_first_name);
    DBMS_OUTPUT.PUT_LINE('Job Title:     ' || v_job_title);
    DBMS_OUTPUT.PUT_LINE('Rank Number:   ' || v_rank_num);
    DBMS_OUTPUT.PUT_LINE('Rank Title:    ' || v_rank_title);
    DBMS_OUTPUT.PUT_LINE('Salary:        ' || TO_CHAR(v_salary, '$999,999.00'));


    IF v_rank_num <= 2 AND v_salary < 100000 THEN
        DBMS_OUTPUT.PUT_LINE('Promotion status: Promotion eligible');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Promotion status: Not eligible for promotion yet');
    END IF;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Error: Employee ID ' || v_emp_id || ' does not exist.');
END;
/

/* Section E: Loops */

------------- Basic LOOP: Tuition Fee Calculator

SET SERVEROUTPUT ON 
DECLARE
    
    c_fee_per_credit CONSTANT NUMBER := 150000;
    c_max_credits    CONSTANT NUMBER := 15;
    
    
    v_current_id     NUMBER := 101;
    
    
    v_course_name    courses.course_name%TYPE;
    v_credits        courses.credits%TYPE;
    

    v_total_credits  NUMBER := 0;
    v_total_tuition  NUMBER := 0;
    v_avg_per_credit NUMBER := 0;
BEGIN
    LOOP
        BEGIN
            
            SELECT course_name, credits
            INTO v_course_name, v_credits
            FROM courses
            WHERE course_id = v_current_id;
            
            -- Update accumulator variables
            v_total_credits := v_total_credits + v_credits;
            v_total_tuition := v_total_tuition + (v_credits * c_fee_per_credit);
            
            
            DBMS_OUTPUT.PUT_LINE('Added: ' || v_course_name || ' (' || v_credits || ') | ' ||
                                 'Total: ' || v_total_credits || ' credits | ' ||
                                 'RWF ' || TO_CHAR(v_credits * c_fee_per_credit, '999,999,999'));
                                 
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
              
                NULL;
        END;
        
       
        EXIT WHEN v_total_credits >= c_max_credits;
        
       
        v_current_id := v_current_id + 1;
    END LOOP;
    
    
    IF v_total_credits > 0 THEN
        v_avg_per_credit := v_total_tuition / v_total_credits;
    END IF;
    
    -- Print final execution summaries
    DBMS_OUTPUT.PUT_LINE('---------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Final Total: ' || v_total_credits ||
    ' credits | Total Tuition: RWF ' || TO_CHAR(v_total_tuition, '999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Average Cost per Credit: RWF ' ||
    TO_CHAR(v_avg_per_credit, '999,999,999'));

END;
/

/* WHILE Loop: Department Salary Report. */ 
 
SET SERVEROUTPUT ON 
DECLARE
   
     CURSOR c_cs_employees IS
        SELECT first_name, last_name, salary 
        FROM employees
        WHERE department = 'Computer Science';
        
    
    v_emp               c_cs_employees%ROWTYPE;
    
   
    v_total_employees   NUMBER := 0;
    v_total_salary      NUMBER := 0;
    v_avg_salary        NUMBER := 0;
    v_high_earners      NUMBER := 0;
    v_low_earners       NUMBER := 0;
    
    
    v_max_salary        NUMBER := -1;
    v_highest_paid_name VARCHAR2(100) := 'None';
BEGIN
    
    OPEN c_cs_employees;
    FETCH c_cs_employees INTO v_emp;
    
    
    WHILE c_cs_employees%FOUND LOOP
        
        v_total_employees := v_total_employees + 1;
        v_total_salary    := v_total_salary + v_emp.salary;
        
     
        IF v_emp.salary > 75000 THEN
            v_high_earners := v_high_earners + 1;
        ELSIF v_emp.salary < 65000 THEN
            v_low_earners  := v_low_earners + 1;
        END IF;
        
        
        IF v_emp.salary > v_max_salary THEN
            v_max_salary        := v_emp.salary;
            v_highest_paid_name := v_emp.first_name || ' ' || v_emp.last_name;
        END IF;
        
       
        FETCH c_cs_employees INTO v_emp;
    END LOOP;
    
   
    CLOSE c_cs_employees;
    
   
    IF v_total_employees > 0 THEN
        v_avg_salary := v_total_salary / v_total_employees;
    END IF;
    
    -- Print formatted output report
    DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
    DBMS_OUTPUT.PUT_LINE('Total Employees:     ' || v_total_employees);
    DBMS_OUTPUT.PUT_LINE('Total Salary Bill:   RWF ' || TO_CHAR(v_total_salary, '999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Average Salary:      RWF ' || TO_CHAR(v_avg_salary, '999,999,999'));
    DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high_earners);
    DBMS_OUTPUT.PUT_LINE('Low Earners (<65k):  ' || v_low_earners);
    DBMS_OUTPUT.PUT_LINE('Highest Paid:        ' || v_highest_paid_name || 
    ' - RWF ' || TO_CHAR(v_max_salary, '999,999,999'));
    DBMS_OUTPUT.PUT_LINE('==========================================');

END;
/

/* E3 FOR Loop: Academic Performance Table */

SET SERVEROUTPUT ON
DECLARE
   
    v_student_name    VARCHAR2(100);
    v_gpa             NUMBER;
    v_enroll_count    NUMBER;
    
   
    v_perf_label      VARCHAR2(30);
    v_load_label      VARCHAR2(30);
    
    
    v_total_printed   NUMBER := 0;
    v_cnt_summa       NUMBER := 0;
    v_cnt_magna       NUMBER := 0;
    v_cnt_cum         NUMBER := 0;
    v_cnt_satisfactory NUMBER := 0;
    v_cnt_probation   NUMBER := 0;
BEGIN
   
    FOR v_id IN 1001..1010 LOOP
        BEGIN
           
            SELECT s.first_name || ' ' || s.last_name, s.gpa, COUNT(e.enrollment_id)
            INTO v_student_name, v_gpa, v_enroll_count
            FROM students s
            LEFT JOIN enrollments e ON s.student_id = e.student_id
            WHERE s.student_id = v_id
            GROUP BY s.first_name, s.last_name, s.gpa;
            
            
            CASE 
                WHEN v_gpa >= 3.9 THEN v_perf_label := 'Summa Cum Laude'; v_cnt_summa := v_cnt_summa + 1;
                WHEN v_gpa >= 3.7 THEN v_perf_label := 'Magna Cum Laude'; v_cnt_magna := v_cnt_magna + 1;
                WHEN v_gpa >= 3.5 THEN v_perf_label := 'Cum Laude';       v_cnt_cum := v_cnt_cum + 1;
                WHEN v_gpa >= 3.0 THEN v_perf_label := 'Satisfactory';    v_cnt_satisfactory := v_cnt_satisfactory + 1;
                ELSE                   v_perf_label := 'Probation';       v_cnt_probation := v_cnt_probation + 1;
            END CASE;
            
           
            CASE 
                WHEN v_enroll_count <= 1 THEN v_load_label := 'Under-enrolled';
                WHEN v_enroll_count <= 3 THEN v_load_label := 'Normal Load';
                ELSE                          v_load_label := 'Full Load';
            END CASE;
            
          
            DBMS_OUTPUT.PUT_LINE('ID:' || v_id || ' | ' || v_student_name
            || ' | GPA:' || TO_CHAR(v_gpa, '0.0') || ' | ' || v_perf_label 
            || ' | ' || v_load_label);
            
            
            v_total_printed := v_total_printed + 1;
            
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
               
                NULL;
        END;
       
    END LOOP;
    
    
    DBMS_OUTPUT.PUT_LINE('---------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Total Students Printed: ' || v_total_printed);
    DBMS_OUTPUT.PUT_LINE('--- Counts per Performance Label ---');
    DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_cnt_summa);
    DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_cnt_magna);
    DBMS_OUTPUT.PUT_LINE('Cum Laude:       ' || v_cnt_cum);
    DBMS_OUTPUT.PUT_LINE('Satisfactory:    ' || v_cnt_satisfactory);
    DBMS_OUTPUT.PUT_LINE('Probation:       ' || v_cnt_probation);

END;
/

/* Section F: Combined Challenge */


SET SERVEROUTPUT ON
DECLARE
    -- Step 1: Declare record variable using %ROWTYPE
    v_emp                  employees%ROWTYPE;
    
    -- Step 1 Calculations
    v_years_service        NUMBER;
    v_service_status       VARCHAR2(30);
    
    -- Step 2 Salary Design Variables
    v_pay_grade            NUMBER;
    v_raise_status         VARCHAR2(30);
    v_proposed_salary      NUMBER := 0;
    
    -- Step 3 Department Loop Accumulators
    v_colleague_count      NUMBER := 0;
    v_highest_dept_salary  NUMBER := 0;
    v_higher_earners_count NUMBER := 0;
BEGIN
    -- =========================================================================
    -- STEP 1: PROFILE 
    -- =========================================================================
    -- Fetch the complete row structure for employee_id 5
    SELECT *
    INTO v_emp
    FROM employees
    WHERE employee_id = 5;
    
    -- Calculate precise years of service using MONTHS_BETWEEN
    v_years_service := MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12;
    
    -- Classify the service using IF/ELSIF/ELSE bounds
    IF v_years_service < 2 THEN
        v_service_status := 'Probationary';
    ELSIF v_years_service <= 5 THEN
        v_service_status := 'Confirmed';
    ELSE
        v_service_status := 'Senior Staff';
    END IF;

    -- =========================================================================
    -- STEP 2: SALARY ANALYSIS
    -- =========================================================================
    /* Custom Pay Grade Design Ranges:
       Grade 1: Under 50,000
       Grade 2: 50,000 to 69,999
       Grade 3: 70,000 to 89,999
       Grade 4: 90,000 to 119,999
       Grade 5: 120,000 and above */
    CASE 
        WHEN v_emp.salary < 50000  THEN v_pay_grade := 1;
        WHEN v_emp.salary < 70000  THEN v_pay_grade := 2;
        WHEN v_emp.salary < 90000  THEN v_pay_grade := 3;
        WHEN v_emp.salary < 120000 THEN v_pay_grade := 4;
        ELSE                            v_pay_grade := 5;
    END CASE;
    
    -- Evaluate raise criteria parameters
    IF v_years_service > 3 AND v_emp.salary < 85000 THEN
        v_raise_status    := 'Raise recommended';
        v_proposed_salary := v_emp.salary * 1.10;
    ELSE
        v_raise_status    := 'No raise due';
        v_proposed_salary := v_emp.salary;
    END IF;

    -- =========================================================================
    -- STEP 3: DEPARTMENT SUMMARY
    -- =========================================================================
    -- Loop over all employees sharing Tom's exact department_name text value
    FOR r_colleague IN (
        SELECT employee_id, salary 
        FROM employees 
        WHERE department = v_emp.department
    ) LOOP
        -- Filter out Tom himself from colleague statistics
        IF r_colleague.employee_id != v_emp.employee_id THEN
            -- Count total colleagues
            v_colleague_count := v_colleague_count + 1;
            
            -- Track how many colleagues earn more than Tom
            IF r_colleague.salary > v_emp.salary THEN
                v_higher_earners_count := v_higher_earners_count + 1;
            END IF;
        END IF;
        
        -- Track the absolute maximum salary in the department (includes Tom)
        IF r_colleague.salary > v_highest_dept_salary THEN
            v_highest_dept_salary := r_colleague.salary;
        END IF;
    END LOOP;

    -- =========================================================================
    -- STEP 4: REPORT PRODUCTION
    -- =========================================================================
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE(' EMPLOYEE PROFILE REPORT');
    DBMS_OUTPUT.PUT_LINE(' AUCA Staff Records System');
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('Employee:        ' || v_emp.first_name || ' ' || v_emp.last_name || ' (ID: ' || v_emp.employee_id || ')');
    DBMS_OUTPUT.PUT_LINE('Department:      ' || v_emp.department);
    DBMS_OUTPUT.PUT_LINE('Job Title:       ' || v_emp.job_title);
    DBMS_OUTPUT.PUT_LINE('Hire Date:       ' || TO_CHAR(v_emp.hire_date, 'DD-MON-YY') || ' | Years of Service: ' || TO_CHAR(v_years_service, '990.0'));
    DBMS_OUTPUT.PUT_LINE('Service Status:  ' || v_service_status);
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Salary:          RWF ' || TO_CHAR(v_emp.salary, '999,999') || ' | Pay Grade: ' || v_pay_grade);
    DBMS_OUTPUT.PUT_LINE('Raise Status:    ' || v_raise_status);
    DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || TO_CHAR(v_proposed_salary, '999,999'));
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Dept. Colleagues:        ' || v_colleague_count);
    DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary:    RWF ' || TO_CHAR(v_highest_dept_salary, '999,999'));
    DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_higher_earners_count);
    DBMS_OUTPUT.PUT_LINE('========================================');

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Configuration Error: Employee ID 5 record not found.');
END;
/


/* Section G: SQL*/

SELECT 
    COUNT(*) AS total_employees,
    SUM(salary) AS total_salary_bill,
    ROUND(AVG(salary), 2) AS average_salary,
    SUM(CASE WHEN salary > 75000 THEN 1 ELSE 0 END) AS high_earners,
    SUM(CASE WHEN salary < 65000 THEN 1 ELSE 0 END) AS low_earners,
    -- Fetches the name of the highest-paid employee in Computer Science
    (SELECT first_name || ' ' || last_name 
     FROM employees 
     WHERE department = 'Computer Science' 
       AND rownum = 1 
       AND salary = (SELECT MAX(salary) FROM employees WHERE department = 'Computer Science')
    ) AS highest_paid_name,
    MAX(salary) AS highest_salary
FROM employees
WHERE department = 'Computer Science'
GROUP BY department;