-- TASK A1(a): Department Overview
SELECT 
    d.department_name,
    d.location,
    COUNT(DISTINCT e.employee_id) AS num_employees,
    NVL(SUM(e.salary), 0) AS total_salary_bill,
    ROUND(NVL(AVG(e.salary), 0), 2) AS avg_salary,
    (SELECT COUNT(*) 
     FROM COURSES c 
     WHERE c.department = d.department_name) AS num_courses
FROM DEPARTMENTS d
LEFT JOIN EMPLOYEES e ON d.department_name = e.department
GROUP BY d.department_name, d.location
ORDER BY total_salary_bill DESC;

-- TASK A1(b): Budget Exceptions
SELECT 
    d.department_name,
    d.budget,
    SUM(e.salary) AS total_salary_bill,
    (SUM(e.salary) - d.budget) AS amount_over_budget
FROM DEPARTMENTS d
JOIN EMPLOYEES e ON d.department_name = e.department
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget;

/*
TASK B1: Variables and DBMS OUTPUT
Student: [Your Name]  ID: [Your ID]
*/
DECLARE
    v_course_name COURSES.course_name%TYPE := 'Database Management Systems';
    v_credits     NUMBER(1) := 4;
    v_start_date  DATE := DATE '2024-09-01';
    v_is_heavy    BOOLEAN := (v_credits >= 3);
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

/*
TASK B2: Course Availability Lookup
Student: [Your Name]  ID: [Your ID]
*/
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

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max_students);

    IF v_max_students <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Limited seats available!');
    END IF;
END;
/

/*
TASK B3: Employee Row Inspection
Student: [Your Name]  ID: [Your ID]
*/
DECLARE
    v_emp EMPLOYEES%ROWTYPE;
    v_hire_year NUMBER;
    v_years_worked NUMBER;
BEGIN
    SELECT * INTO v_emp
    FROM EMPLOYEES
    WHERE employee_id = 22;

    v_hire_year := EXTRACT(YEAR FROM v_emp.hire_date);
    v_years_worked := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12);

    DBMS_OUTPUT.PUT_LINE('Full Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, '999,999'));
    DBMS_OUTPUT.PUT_LINE('Hire Year: ' || v_hire_year);
    DBMS_OUTPUT.PUT_LINE('Years Worked: ' || v_years_worked);
END;
/
/*
TASK C1: Employee Commission Checker
Student: [Your Name]  ID: [Your ID]
*/
DECLARE
    v_emp EMPLOYEES%ROWTYPE;
    v_potential_earnings NUMBER;
BEGIN
    SELECT * INTO v_emp
    FROM EMPLOYEES
    WHERE employee_id = 1;

    IF v_emp.commission_pct IS NOT NULL AND v_emp.salary > 80000 THEN
        DBMS_OUTPUT.PUT_LINE('High-value manager with commission');
    ELSIF v_emp.commission_pct IS NOT NULL AND v_emp.salary <= 80000 THEN
        DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');
    ELSIF v_emp.commission_pct IS NULL AND v_emp.salary > 90000 THEN
        DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Standard employee profile');
    END IF;

    v_potential_earnings := v_emp.salary + (v_emp.salary * NVL(v_emp.commission_pct, 0));
    DBMS_OUTPUT.PUT_LINE('Potential Earnings: RWF ' || TO_CHAR(v_potential_earnings, '999,999.00'));
END;
/
/*
TASK C2: Course Availability Check
Student: [Your Name]  ID: [Your ID]
*/
DECLARE
    v_course_name COURSES.course_name%TYPE;
    v_max_students COURSES.max_students%TYPE;
    v_enrolled NUMBER;
    v_status VARCHAR2(100);
BEGIN
    SELECT course_name, max_students INTO v_course_name, v_max_students
    FROM COURSES WHERE course_id = 103;

    SELECT COUNT(*) INTO v_enrolled
    FROM ENROLLMENTS WHERE course_id = 103;

    IF v_enrolled < (v_max_students * 0.5) THEN
        v_status := 'Open, plenty of seats available';
    ELSIF v_enrolled BETWEEN (v_max_students * 0.5) AND (v_max_students * 0.8) THEN
        v_status := 'Filling up, limited seats';
    ELSIF v_enrolled > (v_max_students * 0.8) AND v_enrolled < v_max_students THEN
        v_status := 'Almost full, enroll soon';
    ELSE
        v_status := 'FULL, enrollment closed';
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Max Capacity: ' || v_max_students);
    DBMS_OUTPUT.PUT_LINE('Enrolled: ' || v_enrolled);
    DBMS_OUTPUT.PUT_LINE('Status: ' || v_status);
END;
/

/*
TASK C3: Student Age and Cohort Check
Student: [Your Name]  ID: [Your ID]
*/
DECLARE
    v_student STUDENTS%ROWTYPE;
    v_age NUMBER;
    v_enroll_year NUMBER;
BEGIN
    SELECT * INTO v_student FROM STUDENTS WHERE student_id = 1020;

    v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_student.date_of_birth) / 12);
    v_enroll_year := EXTRACT(YEAR FROM v_student.enrollment_date);

    IF v_age < 18 THEN
        DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');
    ELSIF v_age BETWEEN 18 AND 25 THEN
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
Student: [Your Name]  ID: [Your ID]
*/
DECLARE
    v_score ENROLLMENTS.score%TYPE;
    v_stored_grade ENROLLMENTS.grade%TYPE;
    v_computed_grade VARCHAR2(2);
BEGIN
    SELECT score, grade INTO v_score, v_stored_grade
    FROM ENROLLMENTS WHERE enrollment_id = 5;

    v_computed_grade := CASE 
        WHEN v_score IS NULL THEN 'Not yet graded'
        WHEN v_score >= 90 THEN 'A'
        WHEN v_score >= 80 THEN 'B'
        WHEN v_score >= 70 THEN 'C'
        WHEN v_score >= 60 THEN 'D'
        ELSE 'F'
    END;

    IF v_computed_grade = v_stored_grade THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || NVL(v_stored_grade, 'NULL') || 
                             ', computed ' || v_computed_grade || ')');
    END IF;
END;
/

/*
TASK D2: Department Building Codes
Student: [Your Name]  ID: [Your ID]
*/
DECLARE
    v_dept DEPARTMENTS%ROWTYPE;
    v_bld_code VARCHAR2(50);
    v_budget_status VARCHAR2(30);
BEGIN
    SELECT * INTO v_dept FROM DEPARTMENTS WHERE department_name = 'Computer Science';

    CASE v_dept.department_name
        WHEN 'Computer Science' THEN v_bld_code := 'BLD-CS | ICT Wing';
        WHEN 'Mathematics'      THEN v_bld_code := 'BLD-MT | Science Wing';
        WHEN 'Business'         THEN v_bld_code := 'BLD-BS | Commerce Wing';
        WHEN 'Engineering'      THEN v_bld_code := 'BLD-EN | Technical Wing';
        WHEN 'Psychology'       THEN v_bld_code := 'BLD-PS | Humanities Wing';
        ELSE                         v_bld_code := 'BLD-GN | General Wing';
    END CASE;

    v_budget_status := CASE 
        WHEN v_dept.budget > 600000 THEN 'Well Funded'
        WHEN v_dept.budget >= 400000 THEN 'Adequately Funded'
        ELSE 'Underfunded'
    END;

    DBMS_OUTPUT.PUT_LINE('Department: ' || v_dept.department_name);
    DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_bld_code);
    DBMS_OUTPUT.PUT_LINE('Budget Status: ' || v_budget_status);
END;
/

/*
TASK D3: Job Title Rank
Student: [Your Name]  ID: [Your ID]
*/
DECLARE
    v_emp EMPLOYEES%ROWTYPE;
    v_rank_num NUMBER;
    v_rank_title VARCHAR2(50);
BEGIN
    SELECT * INTO v_emp FROM EMPLOYEES WHERE employee_id = 14;

    CASE 
        WHEN v_emp.job_title = 'Full Professor' THEN
            v_rank_num := 1; v_rank_title := 'Senior Academic';
        WHEN v_emp.job_title = 'Associate Professor' THEN
            v_rank_num := 2; v_rank_title := 'Mid Academic';
        WHEN v_emp.job_title = 'Assistant Professor' THEN
            v_rank_num := 3; v_rank_title := 'Junior Academic';
        WHEN v_emp.job_title LIKE '%Developer%' OR v_emp.job_title LIKE '%Engineer%' THEN
            v_rank_num := 4; v_rank_title := 'Technical Staff';
        WHEN v_emp.job_title LIKE '%Admin%' OR v_emp.job_title LIKE '%Coordinator%' THEN
            v_rank_num := 5; v_rank_title := 'Administrative Staff';
        ELSE
            v_rank_num := 6; v_rank_title := 'General Staff';
    END CASE;

    DBMS_OUTPUT.PUT_LINE('Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
    DBMS_OUTPUT.PUT_LINE('Rank: ' || v_rank_num || ' (' || v_rank_title || ')');
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, '999,999'));

    IF v_rank_num <= 2 AND v_emp.salary < 100000 THEN
        DBMS_OUTPUT.PUT_LINE('Promotion eligible');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
    END IF;
END;
/
/*
TASK E1: Tuition Fee Calculator
Student: [Your Name]  ID: [Your ID]
*/
DECLARE
    c_rate_per_credit CONSTANT NUMBER := 150000;
    v_curr_id COURSES.course_id%TYPE := 101;
    v_course_name COURSES.course_name%TYPE;
    v_credits COURSES.credits%TYPE;
    v_total_credits NUMBER := 0;
    v_total_tuition NUMBER := 0;
BEGIN
    LOOP
        SELECT course_name, credits INTO v_course_name, v_credits
        FROM COURSES WHERE course_id = v_curr_id;

        v_total_credits := v_total_credits + v_credits;
        v_total_tuition := v_total_tuition + (v_credits * c_rate_per_credit);

        DBMS_OUTPUT.PUT_LINE('Added: ' || v_course_name || ' (' || v_credits || 
                             ') | Total: ' || v_total_credits || ' credits | RWF ' || 
                             TO_CHAR(v_total_tuition, '999,999,999'));

        EXIT WHEN v_total_credits >= 15;
        v_curr_id := v_curr_id + 1;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Final Total Credits: ' || v_total_credits);
    DBMS_OUTPUT.PUT_LINE('Final Total Tuition: RWF ' || TO_CHAR(v_total_tuition, '999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Average Cost/Credit: RWF ' || 
                         TO_CHAR(v_total_tuition / v_total_credits, '999,999.00'));
END;
/

/*
TASK E2: Department Salary Report
Student: [Your Name]  ID: [Your ID]
*/
DECLARE
    CURSOR c_cs_emp IS 
        SELECT first_name, last_name, salary 
        FROM EMPLOYEES 
        WHERE department = 'Computer Science';
    
    v_rec c_cs_emp%ROWTYPE;
    v_count NUMBER := 0;
    v_sum_salary NUMBER := 0;
    v_high_earners NUMBER := 0;
    v_low_earners NUMBER := 0;
    v_max_salary NUMBER := 0;
    v_max_name VARCHAR2(100);
BEGIN
    OPEN c_cs_emp;
    FETCH c_cs_emp INTO v_rec;

    WHILE c_cs_emp%FOUND LOOP
        v_count := v_count + 1;
        v_sum_salary := v_sum_salary + v_rec.salary;

        IF v_rec.salary > 75000 THEN
            v_high_earners := v_high_earners + 1;
        END IF;

        IF v_rec.salary < 65000 THEN
            v_low_earners := v_low_earners + 1;
        END IF;

        IF v_rec.salary > v_max_salary THEN
            v_max_salary := v_rec.salary;
            v_max_name := v_rec.first_name || ' ' || v_rec.last_name;
        END IF;

        FETCH c_cs_emp INTO v_rec;
    END LOOP;
    CLOSE c_cs_emp;

    DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
    DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_count);
    DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TO_CHAR(v_sum_salary, '999,999,999'));
    IF v_count > 0 THEN
        DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' || TO_CHAR(v_sum_salary / v_count, '999,999.00'));
    END IF;
    DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high_earners);
    DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low_earners);
    DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_max_name || ' RWF ' || TO_CHAR(v_max_salary, '999,999'));
    DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/

/*
TASK E3: Academic Performance Table
Student: Ihimbazwe Gisele  ID: [Your ID]
*/
DECLARE
    v_name VARCHAR2(100);
    v_gpa STUDENTS.gpa%TYPE;
    v_enrolled NUMBER;
    v_perf_label VARCHAR2(30);
    v_load_label VARCHAR2(30);
    
    v_processed NUMBER := 0;
    v_summa NUMBER := 0; v_magna NUMBER := 0; 
    v_cum NUMBER := 0;   v_sat NUMBER := 0; 
    v_prob NUMBER := 0;
BEGIN
    FOR i IN 1001..1010 LOOP
        SELECT first_name || ' ' || last_name, gpa INTO v_name, v_gpa
        FROM STUDENTS WHERE student_id = i;

        SELECT COUNT(*) INTO v_enrolled
        FROM ENROLLMENTS WHERE student_id = i;

        v_perf_label := CASE 
            WHEN v_gpa >= 3.9 THEN 'Summa Cum Laude'
            WHEN v_gpa >= 3.7 THEN 'Magna Cum Laude'
            WHEN v_gpa >= 3.5 THEN 'Cum Laude'
            WHEN v_gpa >= 3.0 THEN 'Satisfactory'
            ELSE 'Probation'
        END;

        CASE v_perf_label
            WHEN 'Summa Cum Laude' THEN v_summa := v_summa + 1;
            WHEN 'Magna Cum Laude' THEN v_magna := v_magna + 1;
            WHEN 'Cum Laude'       THEN v_cum   := v_cum + 1;
            WHEN 'Satisfactory'    THEN v_sat   := v_sat + 1;
            ELSE                        v_prob  := v_prob + 1;
        END CASE;

        v_load_label := CASE 
            WHEN v_enrolled <= 1 THEN 'Under-enrolled'
            WHEN v_enrolled <= 3 THEN 'Normal Load'
            ELSE 'Full Load'
        END;

        v_processed := v_processed + 1;

        DBMS_OUTPUT.PUT_LINE('ID:' || i || ' | ' || v_name || ' | GPA:' || TO_CHAR(v_gpa, '0.0') || 
                             ' | ' || v_perf_label || ' | ' || v_load_label);
    END LOOP; 

    DBMS_OUTPUT.PUT_LINE('----------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Total Students Processed: ' || v_processed);
    DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa || ' | Magna Cum Laude: ' || v_magna || 
                         ' | Cum Laude: ' || v_cum || ' | Satisfactory: ' || v_sat || 
                         ' | Probation: ' || v_prob);
END;
/

/*
TASK F1: Employee Profile Report
Student: Ihimbazwe Gisele  ID: [Your ID]
*/
DECLARE
    -- Step 1 Variables
    v_emp EMPLOYEES%ROWTYPE;
    v_years_service NUMBER;
    v_service_status VARCHAR2(30);

   
    v_pay_grade NUMBER;
    v_raise_status VARCHAR2(30);
    v_proposed_salary NUMBER;

    -- Step 3 Variables
    v_dept_colleagues NUMBER := 0;
    v_max_dept_salary NUMBER := 0;
    v_earning_more NUMBER := 0;
BEGIN
    
    SELECT * INTO v_emp FROM EMPLOYEES WHERE employee_id = 5;

    v_years_service := ROUND(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12, 1);

    IF v_years_service < 2 THEN
        v_service_status := 'Probationary';
    ELSIF v_years_service BETWEEN 2 AND 5 THEN
        v_service_status := 'Confirmed';
    ELSE
        v_service_status := 'Senior Staff';
    END IF;

    v_pay_grade := CASE 
        WHEN v_emp.salary < 50000 THEN 1
        WHEN v_emp.salary < 65000 THEN 2
        WHEN v_emp.salary < 80000 THEN 3
        WHEN v_emp.salary < 95000 THEN 4
        ELSE 5
    END;

    IF v_years_service > 3 AND v_emp.salary < 85000 THEN
        v_raise_status := 'Raise recommended';
        v_proposed_salary := v_emp.salary * 1.10;
    ELSE
        v_raise_status := 'No raise due';
        v_proposed_salary := v_emp.salary;
    END IF;

    -- STEP 3: Department Summary via FOR Loop
    FOR rec IN (SELECT employee_id, salary FROM EMPLOYEES WHERE department = v_emp.department) LOOP
        IF rec.employee_id != v_emp.employee_id THEN
            v_dept_colleagues := v_dept_colleagues + 1;
            IF rec.salary > v_emp.salary THEN
                v_earning_more := v_earning_more + 1;
            END IF;
        END IF;

        IF rec.salary > v_max_dept_salary THEN
            v_max_dept_salary := rec.salary;
        END IF;
    END LOOP;

    
    DBMS_OUTPUT.PUT_LINE('====================================================');
    DBMS_OUTPUT.PUT_LINE('EMPLOYEE PROFILE REPORT');
    DBMS_OUTPUT.PUT_LINE('AUCA Staff Records System');
    DBMS_OUTPUT.PUT_LINE('====================================================');
    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name || ' (ID: ' || v_emp.employee_id || ')');
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
    DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(v_emp.hire_date, 'DD-MON-YY') || '   Years of Service: ' || v_years_service);
    DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_service_status);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, '999,999') || ' | Pay Grade: ' || v_pay_grade);
    DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_status);
    DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || TO_CHAR(v_proposed_salary, '999,999'));
    DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_dept_colleagues);
    DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TO_CHAR(v_max_dept_salary, '999,999'));
    DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_earning_more);
    DBMS_OUTPUT.PUT_LINE('====================================================');
END;
/
//TASK G1
SELECT 
    COUNT(*) AS total_employees,
    SUM(salary) AS total_salary_bill,
    ROUND(AVG(salary), 2) AS avg_salary,
    COUNT(CASE WHEN salary > 75000 THEN 1 END) AS high_earners,
    COUNT(CASE WHEN salary < 65000 THEN 1 END) AS low_earners,
    MAX(first_name || ' ' || last_name) KEEP (DENSE_RANK LAST ORDER BY salary) AS highest_paid_name,
    MAX(salary) AS highest_paid_salary
FROM EMPLOYEES
WHERE department = 'Computer Science';