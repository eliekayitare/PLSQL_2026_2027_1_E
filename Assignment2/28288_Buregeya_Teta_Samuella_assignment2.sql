-- ===========================================
-- TASK A1(a): Department Summary
-- Student: Buregeya Teta Samuella | ID: 28288
-- ===========================================
SELECT 
    d.department_name,
    d.location,
    COUNT(e.employee_id) AS num_employees,
    NVL(SUM(e.salary), 0) AS total_salary_bill,
    ROUND(NVL(AVG(e.salary), 0), 2) AS avg_salary,
    (SELECT COUNT(*) FROM courses c WHERE c.department = d.department_name) AS num_courses
FROM departments d
LEFT JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name, d.location
ORDER BY total_salary_bill DESC;

-- ===========================================
-- TASK A1(b): Departments Over Budget
-- Student: Buregeya Teta Samuella | ID: 28288
-- ===========================================
SELECT 
    d.department_name,
    d.budget,
    SUM(e.salary) AS total_salary_bill,
    SUM(e.salary) - d.budget AS amount_over_budget
FROM departments d
JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget;


-- ===========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: Buregeya Teta Samuella | ID: 28288
-- ===========================================
DECLARE
    v_course_name   VARCHAR2(100) := 'Database Management Systems';
    v_credits       NUMBER(1)     := 4;
    v_sem_start     DATE          := DATE '2024-09-01';
    v_heavy_course  BOOLEAN;
    v_heavy_text    VARCHAR2(5);
BEGIN
    v_heavy_course := (v_credits >= 3);
    
    IF v_heavy_course THEN
        v_heavy_text := 'TRUE';
    ELSE
        v_heavy_text := 'FALSE';
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_sem_start, 'DD-MON-YY'));
    DBMS_OUTPUT.PUT_LINE('Heavy Course: ' || v_heavy_text);
END;
/

-- ===========================================
-- TASK B2: SELECT INTO with %TYPE
-- Student: Buregeya Teta Samuella | ID: 28288
-- ===========================================
DECLARE
    v_course_name   courses.course_name%TYPE;
    v_instructor    courses.instructor%TYPE;
    v_credits       courses.credits%TYPE;
    v_max_students  courses.max_students%TYPE;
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
-- TASK B3: %ROWTYPE
-- Student: Buregeya Teta Samuella | ID: 28288
-- ===========================================
DECLARE
    v_employee   employees%ROWTYPE;
    v_hire_year  NUMBER;
    v_years_worked NUMBER;
BEGIN
    SELECT * INTO v_employee
    FROM employees
    WHERE employee_id = 22;

    v_hire_year := EXTRACT(YEAR FROM v_employee.hire_date);
    v_years_worked := TRUNC(MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12);

    DBMS_OUTPUT.PUT_LINE('Name: ' || v_employee.first_name || ' ' || v_employee.last_name);
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_employee.department);
    DBMS_OUTPUT.PUT_LINE('Salary: ' || v_employee.salary);
    DBMS_OUTPUT.PUT_LINE('Hire Year: ' || v_hire_year);
    DBMS_OUTPUT.PUT_LINE('Years Worked: ' || v_years_worked);
END;
/

-- ===========================================
-- TASK C1: Employee Commission Checker
-- Student: Buregeya Teta Samuella | ID: 28288
-- ===========================================

DECLARE
    v_employee        employees%ROWTYPE;
    v_message         VARCHAR2(100);
    v_total_earnings  NUMBER;
BEGIN
    SELECT * INTO v_employee
    FROM employees
    WHERE employee_id = 1;

    IF v_employee.commission_pct IS NOT NULL AND v_employee.salary > 80000 THEN
        v_message := 'High-value manager with commission';
    ELSIF v_employee.commission_pct IS NOT NULL AND v_employee.salary <= 80000 THEN
        v_message := 'Manager with commission, standard tier';
    ELSIF v_employee.commission_pct IS NULL AND v_employee.salary > 90000 THEN
        v_message := 'Senior employee, consider adding a commission incentive';
    ELSE
        v_message := 'Standard employee profile';
    END IF;

    v_total_earnings := v_employee.salary + (v_employee.salary * NVL(v_employee.commission_pct, 0));

    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_employee.first_name || ' ' || v_employee.last_name);
    DBMS_OUTPUT.PUT_LINE('Message: ' || v_message);
    DBMS_OUTPUT.PUT_LINE('Total Potential Earnings: ' || v_total_earnings);
END;
/

-- ===========================================
-- TASK C2: Course Availability Check
-- Student: Buregeya Teta Samuella | ID: 28288
-- ===========================================
DECLARE
    v_course_name    courses.course_name%TYPE;
    v_max_students   courses.max_students%TYPE;
    v_enrolled       NUMBER;
    v_status         VARCHAR2(50);
BEGIN
    SELECT course_name, max_students
    INTO v_course_name, v_max_students
    FROM courses
    WHERE course_id = 103;

    SELECT COUNT(*) INTO v_enrolled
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
    DBMS_OUTPUT.PUT_LINE('Max Capacity: ' || v_max_students);
    DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);
    DBMS_OUTPUT.PUT_LINE('Status: ' || v_status);
END;
/

-- ===========================================
-- TASK C3: Student Age Check
-- Student: Buregeya Teta Samuella | ID: 28288
-- ===========================================
DECLARE
    v_student        students%ROWTYPE;
    v_age            NUMBER;
    v_enroll_year    NUMBER;
BEGIN
    SELECT * INTO v_student
    FROM students
    WHERE student_id = 1020;

    v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_student.date_of_birth) / 12);
    v_enroll_year := EXTRACT(YEAR FROM v_student.enrollment_date);

    DBMS_OUTPUT.PUT_LINE('Student: ' || v_student.first_name || ' ' || v_student.last_name);
    DBMS_OUTPUT.PUT_LINE('Age: ' || v_age);

    IF v_age < 18 THEN
        DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');
    ELSIF v_age >= 18 AND v_age <= 25 THEN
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



-- ===========================================
-- TASK D1: Score to Grade Conversion
-- Student: Buregeya Teta Samuella | ID: 28288
-- ===========================================
DECLARE
    v_score         enrollments.score%TYPE;
    v_stored_grade  enrollments.grade%TYPE;
    v_computed_grade VARCHAR2(20);
BEGIN
    SELECT score, grade INTO v_score, v_stored_grade
    FROM enrollments
    WHERE enrollment_id = 5;

    v_computed_grade := CASE
        WHEN v_score IS NULL THEN 'Not yet graded'
        WHEN v_score >= 90 THEN 'A'
        WHEN v_score >= 80 THEN 'B'
        WHEN v_score >= 70 THEN 'C'
        WHEN v_score >= 60 THEN 'D'
        ELSE 'F'
    END;

    DBMS_OUTPUT.PUT_LINE('Score: ' || v_score);
    DBMS_OUTPUT.PUT_LINE('Stored Grade: ' || v_stored_grade);
    DBMS_OUTPUT.PUT_LINE('Computed Grade: ' || v_computed_grade);

    IF v_stored_grade = v_computed_grade THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || v_stored_grade || ', computed ' || v_computed_grade || ')');
    END IF;
END;
/

-- ===========================================
-- TASK D2: Department Building Codes
-- Student: Buregeya Teta Samuella | ID: 28288
-- ===========================================
DECLARE
    v_dept          departments%ROWTYPE;
    v_building_code VARCHAR2(50);
    v_budget_status VARCHAR2(30);
BEGIN
    SELECT * INTO v_dept
    FROM departments
    WHERE department_name = 'Computer Science';

    v_building_code := CASE v_dept.department_name
        WHEN 'Computer Science' THEN 'BLD-CS | ICT Wing'
        WHEN 'Mathematics' THEN 'BLD-MT | Science Wing'
        WHEN 'Business' THEN 'BLD-BS | Commerce Wing'
        WHEN 'Engineering' THEN 'BLD-EN | Technical Wing'
        WHEN 'Psychology' THEN 'BLD-PS | Humanities Wing'
        ELSE 'BLD-GN | General Wing'
    END;

    v_budget_status := CASE
        WHEN v_dept.budget > 600000 THEN 'Well Funded'
        WHEN v_dept.budget >= 400000 AND v_dept.budget <= 600000 THEN 'Adequately Funded'
        ELSE 'Underfunded'
    END;

    DBMS_OUTPUT.PUT_LINE('Department: ' || v_dept.department_name);
    DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_building_code);
    DBMS_OUTPUT.PUT_LINE('Budget: ' || v_dept.budget);
    DBMS_OUTPUT.PUT_LINE('Budget Status: ' || v_budget_status);
END;
/

-- ===========================================
-- TASK D3: Job Title Rank
-- Student: Buregeya Teta Samuella | ID: 28288
-- ===========================================
DECLARE
    v_employee     employees%ROWTYPE;
    v_rank_num     NUMBER;
    v_rank_title   VARCHAR2(30);
    v_eligibility  VARCHAR2(30);
BEGIN
    SELECT * INTO v_employee
    FROM employees
    WHERE employee_id = 14;

    CASE
        WHEN v_employee.job_title = 'Full Professor' THEN
            v_rank_num := 1; v_rank_title := 'Senior Academic';
        WHEN v_employee.job_title = 'Associate Professor' THEN
            v_rank_num := 2; v_rank_title := 'Mid Academic';
        WHEN v_employee.job_title = 'Assistant Professor' THEN
            v_rank_num := 3; v_rank_title := 'Junior Academic';
        WHEN v_employee.job_title LIKE '%Developer%' OR v_employee.job_title LIKE '%Engineer%' THEN
            v_rank_num := 4; v_rank_title := 'Technical Staff';
        WHEN v_employee.job_title LIKE '%Admin%' OR v_employee.job_title LIKE '%Coordinator%' THEN
            v_rank_num := 5; v_rank_title := 'Administrative Staff';
        ELSE
            v_rank_num := 6; v_rank_title := 'General Staff';
    END CASE;

    IF v_rank_num <= 2 AND v_employee.salary < 100000 THEN
        v_eligibility := 'Promotion eligible';
    ELSE
        v_eligibility := 'Not eligible for promotion yet';
    END IF;

    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_employee.first_name || ' ' || v_employee.last_name);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_employee.job_title);
    DBMS_OUTPUT.PUT_LINE('Rank: ' || v_rank_num || ' - ' || v_rank_title);
    DBMS_OUTPUT.PUT_LINE('Salary: ' || v_employee.salary);
    DBMS_OUTPUT.PUT_LINE('Eligibility: ' || v_eligibility);
END;
/


-- ===========================================
-- TASK E1: Basic LOOP - Tuition Fee Calculator
-- Student: Buregeya Teta Samuella | ID: 28288
-- ===========================================
DECLARE
    v_course_id     NUMBER := 101;
    v_course_name   courses.course_name%TYPE;
    v_credits       courses.credits%TYPE;
    v_total_credits NUMBER := 0;
    v_total_tuition NUMBER := 0;
    v_tuition_per_credit NUMBER := 150000;
BEGIN
    LOOP
        SELECT course_name, credits
        INTO v_course_name, v_credits
        FROM courses
        WHERE course_id = v_course_id;

        v_total_credits := v_total_credits + v_credits;
        v_total_tuition := v_total_tuition + (v_credits * v_tuition_per_credit);

        DBMS_OUTPUT.PUT_LINE('Added: ' || v_course_name || ' (' || v_credits || ') | Total: ' 
            || v_total_credits || ' credits | RWF ' || v_total_tuition);

        v_course_id := v_course_id + 1;

        EXIT WHEN v_total_credits >= 15;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Final Total: ' || v_total_credits || ' credits | RWF ' || v_total_tuition);
    DBMS_OUTPUT.PUT_LINE('Average Cost per Credit: RWF ' || ROUND(v_total_tuition / v_total_credits, 2));
END;
/

-- ===========================================
-- TASK E2: WHILE Loop - Department Salary Report
-- Student: Buregeya Teta Samuella | ID: 28288
-- ===========================================
DECLARE
    CURSOR c_emp IS
        SELECT * FROM employees WHERE department = 'Computer Science';
    v_emp           employees%ROWTYPE;
    v_total_salary  NUMBER := 0;
    v_total_emp     NUMBER := 0;
    v_high_earners  NUMBER := 0;
    v_low_earners   NUMBER := 0;
    v_highest_name  VARCHAR2(100);
    v_highest_salary NUMBER := 0;
BEGIN
    OPEN c_emp;
    FETCH c_emp INTO v_emp;

    WHILE c_emp%FOUND LOOP
        v_total_salary := v_total_salary + v_emp.salary;
        v_total_emp := v_total_emp + 1;

        IF v_emp.salary > 75000 THEN
            v_high_earners := v_high_earners + 1;
        END IF;

        IF v_emp.salary < 65000 THEN
            v_low_earners := v_low_earners + 1;
        END IF;

        IF v_emp.salary > v_highest_salary THEN
            v_highest_salary := v_emp.salary;
            v_highest_name := v_emp.first_name || ' ' || v_emp.last_name;
        END IF;

        FETCH c_emp INTO v_emp;
    END LOOP;
    CLOSE c_emp;

    DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
    DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_total_emp);
    DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || v_total_salary);
    DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' || ROUND(v_total_salary / v_total_emp, 2));
    DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high_earners);
    DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low_earners);
    DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_highest_name || ' - RWF ' || v_highest_salary);
    DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/

-- ===========================================
-- TASK E3: FOR Loop - Academic Performance Table
-- Student: Buregeya Teta Samuella | ID: 28288
-- ===========================================
DECLARE
    v_student       students%ROWTYPE;
    v_enroll_count  NUMBER;
    v_perf_label    VARCHAR2(30);
    v_load_label    VARCHAR2(30);
    v_student_count NUMBER := 0;
    v_summa         NUMBER := 0;
    v_magna         NUMBER := 0;
    v_cum           NUMBER := 0;
    v_satisfactory  NUMBER := 0;
    v_probation     NUMBER := 0;
BEGIN
    FOR v_id IN 1001..1010 LOOP
        SELECT * INTO v_student FROM students WHERE student_id = v_id;

        SELECT COUNT(*) INTO v_enroll_count
        FROM enrollments WHERE student_id = v_id;

        v_perf_label := CASE
            WHEN v_student.gpa >= 3.9 THEN 'Summa Cum Laude'
            WHEN v_student.gpa >= 3.7 THEN 'Magna Cum Laude'
            WHEN v_student.gpa >= 3.5 THEN 'Cum Laude'
            WHEN v_student.gpa >= 3.0 THEN 'Satisfactory'
            ELSE 'Probation'
        END;

        v_load_label := CASE
            WHEN v_enroll_count <= 1 THEN 'Under-enrolled'
            WHEN v_enroll_count <= 3 THEN 'Normal Load'
            ELSE 'Full Load'
        END;

        DBMS_OUTPUT.PUT_LINE('ID:' || v_id || ' | ' || v_student.first_name || ' ' || v_student.last_name 
            || ' | GPA:' || v_student.gpa || ' | ' || v_perf_label || ' | ' || v_load_label);

        v_student_count := v_student_count + 1;

        CASE v_perf_label
            WHEN 'Summa Cum Laude' THEN v_summa := v_summa + 1;
            WHEN 'Magna Cum Laude' THEN v_magna := v_magna + 1;
            WHEN 'Cum Laude' THEN v_cum := v_cum + 1;
            WHEN 'Satisfactory' THEN v_satisfactory := v_satisfactory + 1;
            WHEN 'Probation' THEN v_probation := v_probation + 1;
        END CASE;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Total Students: ' || v_student_count);
    DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa);
    DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_magna);
    DBMS_OUTPUT.PUT_LINE('Cum Laude: ' || v_cum);
    DBMS_OUTPUT.PUT_LINE('Satisfactory: ' || v_satisfactory);
    DBMS_OUTPUT.PUT_LINE('Probation: ' || v_probation);
END;
/

-- ===========================================
-- TASK F1: Combined Challenge - Employee Profile Report
-- Student: Buregeya Teta Samuella | ID: 28288
-- Pay Grade ranges: 1: >=90000 | 2: 75000-89999 | 3: 65000-74999 | 4: 50000-64999 | 5: <50000
-- ===========================================
DECLARE
    v_emp            employees%ROWTYPE;
    v_years_service  NUMBER;
    v_service_status VARCHAR2(20);
    v_pay_grade      NUMBER;
    v_raise_status   VARCHAR2(30);
    v_proposed_salary NUMBER;
    v_colleagues     NUMBER := 0;
    v_highest_salary NUMBER := 0;
    v_earning_more   NUMBER := 0;

    CURSOR c_dept IS
        SELECT * FROM employees WHERE department = (SELECT department FROM employees WHERE employee_id = 5);
BEGIN
    -- Step 1: Profile
    SELECT * INTO v_emp FROM employees WHERE employee_id = 5;
    v_years_service := MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12;

    IF v_years_service < 2 THEN
        v_service_status := 'Probationary';
    ELSIF v_years_service <= 5 THEN
        v_service_status := 'Confirmed';
    ELSE
        v_service_status := 'Senior Staff';
    END IF;

    -- Step 2: Salary Analysis
    v_pay_grade := CASE
        WHEN v_emp.salary >= 90000 THEN 1
        WHEN v_emp.salary >= 75000 THEN 2
        WHEN v_emp.salary >= 65000 THEN 3
        WHEN v_emp.salary >= 50000 THEN 4
        ELSE 5
    END;

    IF v_years_service > 3 AND v_emp.salary < 85000 THEN
        v_raise_status := 'Raise recommended';
        v_proposed_salary := v_emp.salary * 1.10;
    ELSE
        v_raise_status := 'No raise due';
        v_proposed_salary := v_emp.salary;
    END IF;

    -- Step 3: Department Summary
    FOR rec IN c_dept LOOP
        IF rec.employee_id != 5 THEN
            v_colleagues := v_colleagues + 1;
            IF rec.salary > v_emp.salary THEN
                v_earning_more := v_earning_more + 1;
            END IF;
        END IF;
        IF rec.salary > v_highest_salary THEN
            v_highest_salary := rec.salary;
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
    DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(v_emp.hire_date, 'DD-MON-YY') || ' | Years of Service: ' || ROUND(v_years_service, 1));
    DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_service_status);
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, '999,999') || ' | Pay Grade: ' || v_pay_grade);
    DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_status);
    DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || TO_CHAR(v_proposed_salary, '999,999'));
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleagues);
    DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TO_CHAR(v_highest_salary, '999,999'));
    DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_earning_more);
    DBMS_OUTPUT.PUT_LINE('========================================');
END;
/


-- ===========================================
-- TASK G1: Plain SQL matching E2's report
-- Student: Buregeya Teta Samuella | ID: 28288
-- ===========================================
SELECT 
    COUNT(*) AS total_employees,
    SUM(salary) AS total_salary_bill,
    ROUND(AVG(salary), 2) AS avg_salary,
    SUM(CASE WHEN salary > 75000 THEN 1 ELSE 0 END) AS high_earners,
    SUM(CASE WHEN salary < 65000 THEN 1 ELSE 0 END) AS low_earners,
    MAX(first_name || ' ' || last_name) KEEP (DENSE_RANK FIRST ORDER BY salary DESC) AS highest_paid_name,
    MAX(salary) AS highest_paid_salary
FROM employees
WHERE department = 'Computer Science';