-- SECTION A

------------ first query a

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
    
--------------- second query b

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
    
    
 
 
-- SECTION B


------------- first query b1


-- ===========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: [Your Name] | ID: [Your ID]
-- ===========================================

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

    
---------- second query b2


-- ===========================================
-- TASK B2: SELECT INTO and %TYPE
-- Student: [Your Name] | ID: [Your ID]
-- ===========================================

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
  
  

---------- third query b3


-- ===========================================
-- TASK B3: %ROWTYPE
-- Student: [Your Name] | ID: [Your ID]
-- ===========================================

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

-- SECTION C IF/ ELSIF/ELSE


------------ first query c1




-- ===========================================
-- TASK C1: Employee Commission Checker
-- Student: [Your Name] | ID: [Your ID]
-- ===========================================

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


--------------- second query c2



-- ===========================================
-- TASK C2: Course Availability Check
-- Student: [Your Name] | ID: [Your ID]
-- ===========================================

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

------------- third query c3



-- ===========================================
-- TASK C3: Student Age Check
-- Student: [Your Name] | ID: [Your ID]
-- ===========================================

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

-- SECTION D Score to Grade Conversion



--------------- first query d1


-- ===========================================
-- TASK D1: Score to Grade Conversion
-- Student: [Your Name] | ID: [Your ID]
-- ===========================================

DECLARE
    v_score enrollments.score%TYPE;
    v_stored_grade enrollments.grade%TYPE;
    v_computed_grade VARCHAR2(20);
BEGIN

    SELECT score, grade
    INTO v_score, v_stored_grade
    FROM enrollments
    WHERE enrollment_id = 5;

    v_computed_grade :=
        CASE
            WHEN v_score IS NULL THEN 'Not yet graded'
            WHEN v_score >= 90 THEN 'A'
            WHEN v_score >= 80 THEN 'B'
            WHEN v_score >= 70 THEN 'C'
            WHEN v_score >= 60 THEN 'D'
            ELSE 'F'
        END;

    DBMS_OUTPUT.PUT_LINE('Score: ' || NVL(TO_CHAR(v_score), 'NULL'));
    DBMS_OUTPUT.PUT_LINE('Stored Grade: ' || v_stored_grade);
    DBMS_OUTPUT.PUT_LINE('Computed Grade: ' || v_computed_grade);

    IF v_stored_grade = v_computed_grade THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Grade match: NO (stored ' ||
            v_stored_grade ||
            ', computed ' ||
            v_computed_grade || ')'
        );
    END IF;

END;
/

------------- second query d2


/* ====================================================================
   TASK D2: Department Building Codes
   Student: [Your Name]  ID: [Your ID]
   Description: Fetches the Computer Science department row, assigns a 
                building code using a simple CASE, and determines budget 
                status using an inline CASE expression.
   ==================================================================== */
DECLARE
    v_dept_rec       departments%ROWTYPE;
    v_building_code  VARCHAR2(50);
    v_budget_status  VARCHAR2(30);
BEGIN
    -- Fetch the Computer Science row from DEPARTMENTS
    SELECT *
    INTO v_dept_rec
    FROM departments
    WHERE department_name = 'Computer Science';

    -- Assign building code using a simple CASE on department_name
    CASE v_dept_rec.department_name
        WHEN 'Computer Science' THEN v_building_code := 'BLD-CS | ICT Wing';
        WHEN 'Mathematics'      THEN v_building_code := 'BLD-MT | Science Wing';
        WHEN 'Business'         THEN v_building_code := 'BLD-BS | Commerce Wing';
        WHEN 'Engineering'      THEN v_building_code := 'BLD-EN | Technical Wing';
        WHEN 'Psychology'       THEN v_building_code := 'BLD-PS | Humanities Wing';
        ELSE                         v_building_code := 'BLD-GN | General Wing';
    END CASE;

    -- Assign budget status using an inline CASE expression based on budget ranges
    v_budget_status := CASE 
        WHEN v_dept_rec.budget > 600000 THEN 'Well Funded'
        WHEN v_dept_rec.budget >= 400000 AND v_dept_rec.budget <= 600000 THEN 'Adequately Funded'
        ELSE 'Underfunded'
    END;

    -- Print the output report matching expectations
    DBMS_OUTPUT.PUT_LINE('Department Name: ' || v_dept_rec.department_name);
    DBMS_OUTPUT.PUT_LINE('Building Location: ' || v_building_code);
    DBMS_OUTPUT.PUT_LINE('Department Budget: RWF ' || TO_CHAR(v_dept_rec.budget, '999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Budget Status: ' || v_budget_status);
END;
/

--------- third query d3



/* ====================================================================
   TASK D3: Job Title Rank
   Student: [Your Name]  ID: [Your ID]
   Description: Fetches employee 14, assigns a rank and title using a 
                searched CASE, and checks promotion eligibility.
   ==================================================================== */
DECLARE
    v_emp_id      employees.employee_id%TYPE := 14;
    v_first_name  employees.first_name%TYPE;
    v_last_name   employees.last_name%TYPE;
    v_job_title   employees.job_title%TYPE;
    v_salary      employees.salary%TYPE;
    v_rank_num    NUMBER(1);
    v_rank_title  VARCHAR2(50);
BEGIN
    -- Fetch target employee details
    SELECT first_name, last_name, job_title, salary
    INTO v_first_name, v_last_name, v_job_title, v_salary
    FROM employees
    WHERE employee_id = v_emp_id;

    -- Determine rank and title using a searched CASE
    CASE 
        WHEN v_job_title = 'Full Professor' THEN
            v_rank_num   := 1;
            v_rank_title := 'Senior Academic';
        WHEN v_job_title = 'Associate Professor' THEN
            v_rank_num   := 2;
            v_rank_title := 'Mid Academic';
        WHEN v_job_title = 'Assistant Professor' THEN
            v_rank_num   := 3;
            v_rank_title := 'Junior Academic';
        WHEN v_job_title LIKE '%Developer%' OR v_job_title LIKE '%Engineer%' THEN
            v_rank_num   := 4;
            v_rank_title := 'Technical Staff';
        WHEN v_job_title LIKE '%Admin%' OR v_job_title LIKE '%Coordinator%' THEN
            v_rank_num   := 5;
            v_rank_title := 'Administrative Staff';
        ELSE
            v_rank_num   := 6;
            v_rank_title := 'General Staff';
    END CASE;

    -- Print employee information
    DBMS_OUTPUT.PUT_LINE('Employee Name: ' || v_first_name || ' ' || v_last_name);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_job_title);
    DBMS_OUTPUT.PUT_LINE('Rank Number: ' || v_rank_num);
    DBMS_OUTPUT.PUT_LINE('Rank Title: ' || v_rank_title);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_salary, '999,999,999'));

    -- Check promotion eligibility
    IF v_rank_num <= 2 AND v_salary < 100000 THEN
        DBMS_OUTPUT.PUT_LINE('Promotion status: Promotion eligible');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Promotion status: Not eligible for promotion yet');
    END IF;
END;
/


-- SECTION F Combined Challenge


-------------- first query f1


/* ====================================================================
   TASK F1: Combined Challenge
   Student: [Your Name]  ID: [Your ID]
   Description: Unified process evaluating Tom Engineer across multiple 
                analytical steps and loop metrics.
   ==================================================================== */
DECLARE
    -- Step 1 Variables
    v_emp            employees%ROWTYPE;
    v_years_service  NUMBER(4,1);
    v_status         VARCHAR2(20);
    
    -- Step 2 Variables
    v_pay_grade      NUMBER(1);
    v_raise_status   VARCHAR2(20);
    v_proposed_sal   NUMBER;
    
    -- Step 3 Variables
    v_colleagues     NUMBER := 0;
    v_max_dept_sal   NUMBER := 0;
    v_higher_earners NUMBER := 0;
BEGIN
    -- Step 1: Base Profile Retrieval & Calculations
    SELECT * INTO v_emp FROM employees WHERE employee_id = 5;
    
    v_years_service := MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12;
    
    IF v_years_service < 2.0 THEN
        v_status := 'Probationary';
    ELSIF v_years_service <= 5.0 THEN
        v_status := 'Confirmed';
    ELSE
        v_status := 'Senior Staff';
    END IF;
    
    -- Step 2: Salary Tier Analysis
    /* Pay Grade Salary Scales Design Comment:
       Grade 1: < 40,000 | Grade 2: 40,000 - 59,999 | Grade 3: 60,000 - 79,999
       Grade 4: 80,000 - 99,999 | Grade 5: >= 100,000 */
    CASE 
        WHEN v_emp.salary < 40000  THEN v_pay_grade := 1;
        WHEN v_emp.salary < 60000  THEN v_pay_grade := 2;
        WHEN v_emp.salary < 80000  THEN v_pay_grade := 3;
        WHEN v_emp.salary < 100000 THEN v_pay_grade := 4;
        ELSE                            v_pay_grade := 5;
    END CASE;
    
    IF v_years_service > 3.0 AND v_emp.salary < 85000 THEN
        v_raise_status := 'Raise recommended';
        v_proposed_sal := v_emp.salary * 1.10;
    ELSE
        v_raise_status := 'No raise due';
        v_proposed_sal := v_emp.salary;
    END IF;
    
    -- Step 3: Loop metrics processing department cohorts
    FOR r IN (SELECT employee_id, salary FROM employees WHERE department = v_emp.department) LOOP
        IF r.employee_id != v_emp.employee_id THEN
            v_colleagues := v_colleagues + 1;
            
            IF r.salary > v_emp.salary THEN
                v_higher_earners := v_higher_earners + 1;
            END IF;
        END IF;
        
        -- Identify highest base value inside target dept
        IF r.salary > v_max_dept_sal THEN
            v_max_dept_sal := r.salary;
        END IF;
    END LOOP;
    
    -- Step 4: Generate precise formatted text block output
    DBMS_OUTPUT.PUT_LINE('====================================================');
    DBMS_OUTPUT.PUT_LINE('EMPLOYEE PROFILE REPORT');
    DBMS_OUTPUT.PUT_LINE('AUCA Staff Records System');
    DBMS_OUTPUT.PUT_LINE('====================================================');
    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name || ' (ID: ' || v_emp.employee_id || ')');
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
    DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(v_emp.hire_date, 'DD-MON-YY') || ' | Years of Service: ' || TO_CHAR(v_years_service, '99.0'));
    DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_status);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TRIM(TO_CHAR(v_emp.salary, '999,999,999')) || ' | Pay Grade: ' || v_pay_grade);
    DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_status);
    DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || TRIM(TO_CHAR(v_proposed_sal, '999,999,999')));
    DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleagues);
    DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TRIM(TO_CHAR(v_max_dept_sal, '999,999,999')));
    DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_higher_earners);
    DBMS_OUTPUT.PUT_LINE('====================================================');
END;
/



`n-- Section F: Combined Challenge`nDECLARE`n    v_emp            employees%%ROWTYPE;`n    v_years_service  NUMBER(4,1);`n    v_status         VARCHAR2(20);`n    v_pay_grade      NUMBER(1);`n    v_raise_status   VARCHAR2(20);`n    v_proposed_sal   NUMBER;`n    v_colleagues     NUMBER := 0;`n    v_max_dept_sal   NUMBER := 0;`n    v_higher_earners NUMBER := 0;`nBEGIN`n    SELECT * INTO v_emp FROM employees WHERE employee_id = 5;`n    v_years_service := MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12;`n    IF v_years_service < 2.0 THEN v_status := 'Probationary';`n    ELSIF v_years_service <= 5.0 THEN v_status := 'Confirmed';`n    ELSE v_status := 'Senior Staff'; END IF;`n    CASE `n        WHEN v_emp.salary < 40000 THEN v_pay_grade := 1;`n        WHEN v_emp.salary < 60000 THEN v_pay_grade := 2;`n        WHEN v_emp.salary < 80000 THEN v_pay_grade := 3;`n        WHEN v_emp.salary < 100000 THEN v_pay_grade := 4;`n        ELSE v_pay_grade := 5;`n    END CASE;`n    IF v_years_service > 3.0 AND v_emp.salary < 85000 THEN`n        v_raise_status := 'Raise recommended'; v_proposed_sal := v_emp.salary * 1.10;`n    ELSE v_raise_status := 'No raise due'; v_proposed_sal := v_emp.salary; END IF;`n    FOR r IN (SELECT employee_id, salary FROM employees WHERE department = v_emp.department) LOOP`n        IF r.employee_id != v_emp.employee_id THEN`n            v_colleagues := v_colleagues + 1;`n            IF r.salary > v_emp.salary THEN v_higher_earners := v_higher_earners + 1; END IF;`n        END IF;`n        IF r.salary > v_max_dept_sal THEN v_max_dept_sal := r.salary; END IF;`n    END LOOP;`n    DBMS_OUTPUT.PUT_LINE('Employee: ' ^|^| v_emp.first_name ^|^| ' ' ^|^| v_emp.last_name);`n    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' ^|^| v_emp.salary ^|^| ' | Grade: ' ^|^| v_pay_grade);`nEND;`n/



-- SECTION G SQL



----------- first query d1


/* ====================================================================
   TASK F1: Combined Challenge
   Student: [Your Name]  ID: [Your ID]
   Description: Unified process evaluating Tom Engineer across multiple 
                analytical steps and loop metrics.
   ==================================================================== */
DECLARE
    -- Step 1 Variables
    v_emp            employees%ROWTYPE;
    v_years_service  NUMBER(4,1);
    v_status         VARCHAR2(20);
    
    -- Step 2 Variables
    v_pay_grade      NUMBER(1);
    v_raise_status   VARCHAR2(20);
    v_proposed_sal   NUMBER;
    
    -- Step 3 Variables
    v_colleagues     NUMBER := 0;
    v_max_dept_sal   NUMBER := 0;
    v_higher_earners NUMBER := 0;
BEGIN
    -- Step 1: Base Profile Retrieval & Calculations
    SELECT * INTO v_emp FROM employees WHERE employee_id = 5;
    
    v_years_service := MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12;
    
    IF v_years_service < 2.0 THEN
        v_status := 'Probationary';
    ELSIF v_years_service <= 5.0 THEN
        v_status := 'Confirmed';
    ELSE
        v_status := 'Senior Staff';
    END IF;
    
    -- Step 2: Salary Tier Analysis
    /* Pay Grade Salary Scales Design Comment:
       Grade 1: < 40,000 | Grade 2: 40,000 - 59,999 | Grade 3: 60,000 - 79,999
       Grade 4: 80,000 - 99,999 | Grade 5: >= 100,000 */
    CASE 
        WHEN v_emp.salary < 40000  THEN v_pay_grade := 1;
        WHEN v_emp.salary < 60000  THEN v_pay_grade := 2;
        WHEN v_emp.salary < 80000  THEN v_pay_grade := 3;
        WHEN v_emp.salary < 100000 THEN v_pay_grade := 4;
        ELSE                            v_pay_grade := 5;
    END CASE;
    
    IF v_years_service > 3.0 AND v_emp.salary < 85000 THEN
        v_raise_status := 'Raise recommended';
        v_proposed_sal := v_emp.salary * 1.10;
    ELSE
        v_raise_status := 'No raise due';
        v_proposed_sal := v_emp.salary;
    END IF;
    
    -- Step 3: Loop metrics processing department cohorts
    FOR r IN (SELECT employee_id, salary FROM employees WHERE department = v_emp.department) LOOP
        IF r.employee_id != v_emp.employee_id THEN
            v_colleagues := v_colleagues + 1;
            
            IF r.salary > v_emp.salary THEN
                v_higher_earners := v_higher_earners + 1;
            END IF;
        END IF;
        
        -- Identify highest base value inside target dept
        IF r.salary > v_max_dept_sal THEN
            v_max_dept_sal := r.salary;
        END IF;
    END LOOP;
    
    -- Step 4: Generate precise formatted text block output
    DBMS_OUTPUT.PUT_LINE('====================================================');
    DBMS_OUTPUT.PUT_LINE('EMPLOYEE PROFILE REPORT');
    DBMS_OUTPUT.PUT_LINE('AUCA Staff Records System');
    DBMS_OUTPUT.PUT_LINE('====================================================');
    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name || ' (ID: ' || v_emp.employee_id || ')');
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
    DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(v_emp.hire_date, 'DD-MON-YY') || ' | Years of Service: ' || TO_CHAR(v_years_service, '99.0'));
    DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_status);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TRIM(TO_CHAR(v_emp.salary, '999,999,999')) || ' | Pay Grade: ' || v_pay_grade);
    DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_status);
    DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || TRIM(TO_CHAR(v_proposed_sal, '999,999,999')));
    DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleagues);
    DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TRIM(TO_CHAR(v_max_dept_sal, '999,999,999')));
    DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_higher_earners);
    DBMS_OUTPUT.PUT_LINE('====================================================');
END;
/


`n-- SECTION G SQL`n-- Final verification check query`nSELECT * FROM employees WHERE employee_id = 5;
