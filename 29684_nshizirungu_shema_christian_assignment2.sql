-- Section A
-- A1: Shows every department with employee count, total/average salaries, and course count,
-- including departments with no employees or courses.
-- a)
    SELECT d.department_name, d.location, COUNT(e.employee_id) AS number_of_employees,  NVL(SUM(e.salary), 0) AS total_salary_bill, 
    NVL(ROUND(AVG(e.salary), 2), 0) AS average_salary,(SELECT COUNT(*) FROM courses c  WHERE c.department = d.department_name)
    AS number_of_courses FROM departments d LEFT JOIN employees e ON e.department = d.department_name GROUP BY  d.department_name, 
    d.location ORDER BY total_salary_bill DESC;

-- b) Shows departments where the total employee salary is greater than the department budget.
SELECT d.department_name, d.budget, SUM(e.salary) AS total_salary_bill, SUM(e.salary) - d.budget AS amount_over_budget FROM departments d 
JOIN employees e ON e.department = d.department_name GROUP BY d.department_name, d.budget HAVING SUM(e.salary) > d.budget; 

-- Section B
-- B1. Declares and initializes course, credits, semester date, and a BOOLEAN indicating whether the course is heavy.
set SERVEROUTPUT ON
DECLARE
    v_course_name VARCHAR2(100) := 'Database Management Systems';
    v_credits NUMBER(1) := 4;
    v_semester_start DATE := DATE '2024-09-01';
    v_heavy_course BOOLEAN;
BEGIN
    v_heavy_course := v_credits >= 3;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_semester_start, 'DD-MON-YY'));
    
    IF v_heavy_course THEN
        DBMS_OUTPUT.PUT_LINE('Heavy Course: TRUE');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Heavy Course: FALSE');
    END IF;
END;
/ 

--B2. Fetches course details for course_id 110 and displays a warning when seats are limited.
DECLARE
    v_course_name courses.course_name%TYPE;
    v_instructor courses.instructor%TYPE;
    v_credits courses.credits%TYPE;
    v_max_students courses.max_students%TYPE;
BEGIN
    SELECT course_name, instructor, credits, max_students INTO v_course_name, v_instructor, v_credits, v_max_students FROM courses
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
    
--B3. Fetches the complete employee row for employee_id 22 and calculates her completed years of service.
DECLARE
    v_employee employees%ROWTYPE;
    v_years_worked NUMBER;
BEGIN
    SELECT * INTO v_employee FROM employees WHERE employee_id = 22;

    DBMS_OUTPUT.PUT_LINE('Full Name: ' || v_employee.first_name || ' ' || v_employee.last_name);

    DBMS_OUTPUT.PUT_LINE('Department: ' || v_employee.department);
    DBMS_OUTPUT.PUT_LINE('Salary: ' || v_employee.salary);
    DBMS_OUTPUT.PUT_LINE('Hire Year: ' || EXTRACT(YEAR FROM v_employee.hire_date));

    v_years_worked := TRUNC(MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12);

    DBMS_OUTPUT.PUT_LINE('Complete Years Worked: ' || v_years_worked);
END;
/  

--Sction C
--C1. Checks employee 1's commission and salary, then calculates total potential earnings.
DECLARE
    v_employee employees%ROWTYPE;
    v_total_earnings NUMBER;
BEGIN
    SELECT * INTO v_employee FROM employees WHERE employee_id = 1;

    IF v_employee.commission_pct IS NOT NULL
       AND v_employee.salary > 80000 THEN
        DBMS_OUTPUT.PUT_LINE('High-value manager with commission');
    ELSIF v_employee.commission_pct IS NOT NULL
          AND v_employee.salary <= 80000 THEN
        DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');
    ELSIF v_employee.commission_pct IS NULL
          AND v_employee.salary > 90000 THEN
        DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive' );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Standard employee profile');
    END IF;

    v_total_earnings := v_employee.salary + (v_employee.salary * NVL(v_employee.commission_pct, 0));

    DBMS_OUTPUT.PUT_LINE('Total Potential Earnings: ' || v_total_earnings);
END;
/ 

--C2. Checks the enrollment level of course 103 and prints its availability status.
DECLARE
    v_course_name courses.course_name%TYPE;
    v_max_students courses.max_students%TYPE;
    v_enrolled NUMBER;
    v_status VARCHAR2(100);
BEGIN
    SELECT course_name, max_students INTO v_course_name, v_max_students FROM courses
    WHERE course_id = 103;

    SELECT COUNT(*) INTO v_enrolled FROM enrollments WHERE course_id = 103;

    IF v_enrolled < v_max_students * 0.5 THEN
        v_status := 'Open, plenty of seats available';
    ELSIF v_enrolled <= v_max_students * 0.8 THEN
        v_status := 'Filling up, limited seats';
    ELSIF v_enrolled < v_max_students THEN
        v_status := 'Almost full, enroll soon';
    ELSE
        v_status := 'FULL, enrollment closed';
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course Name: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Maximum Capacity: ' || v_max_students);
    DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);
    DBMS_OUTPUT.PUT_LINE('Availability Status: ' || v_status);
END;
/ 

--C3.Fetches student 1020, calculates his age, and displays his age category and enrollment information.
DECLARE
    v_student students%ROWTYPE;
    v_age NUMBER;
    v_year NUMBER;
BEGIN
    SELECT * INTO v_student FROM students WHERE student_id = 1020;

    v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_student.date_of_birth) / 12);

    IF v_age < 18 THEN
        DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');
    ELSIF v_age BETWEEN 18 AND 25 THEN
        DBMS_OUTPUT.PUT_LINE('Traditional student age');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Mature student, eligible for the evening program');
    END IF;

    v_year := EXTRACT(YEAR FROM v_student.enrollment_date);
    IF v_year = 2023 THEN
        DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Joined in ' || v_year);
    END IF;
END;
/ 

--Section D
--D1.-- Fetches the score and stored grade for enrollment 5, computes the correct grade, and compares both grades.
DECLARE
    v_score enrollments.score%TYPE;
    v_stored_grade enrollments.grade%TYPE;
    v_computed_grade VARCHAR2(20);
BEGIN
    SELECT score, grade INTO v_score, v_stored_grade FROM enrollments WHERE enrollment_id = 5;

    v_computed_grade :=
        CASE
            WHEN v_score IS NULL THEN 'Not yet graded'
            WHEN v_score >= 90 THEN 'A'
            WHEN v_score >= 80 THEN 'B'
            WHEN v_score >= 70 THEN 'C'
            WHEN v_score >= 60 THEN 'D'
            ELSE 'F'
        END;

    IF v_stored_grade = v_computed_grade THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' ||v_stored_grade || ', computed ' || v_computed_grade || ')');
    END IF;
END;
/ 
    
--D2. Fetches the Computer Science department, assigns its building code, and determines its budget status.
DECLARE
    v_department_name departments.department_name%TYPE;
    v_budget departments.budget%TYPE;
    v_building_code VARCHAR2(100);
BEGIN
    SELECT department_name, budget INTO v_department_name, v_budget FROM departments WHERE department_name = 'Computer Science';

    v_building_code :=
        CASE v_department_name
            WHEN 'Computer Science' THEN 'BLD-CS | ICT Wing'
            WHEN 'Mathematics' THEN 'BLD-MT | Science Wing'
            WHEN 'Business' THEN 'BLD-BS | Commerce Wing'
            WHEN 'Engineering' THEN 'BLD-EN | Technical Wing'
            WHEN 'Psychology' THEN 'BLD-PS | Humanities Wing'
            ELSE 'BLD-GN | General Wing'
        END;

    DBMS_OUTPUT.PUT_LINE('Department: ' || v_department_name);
    DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_building_code);
    DBMS_OUTPUT.PUT_LINE('Budget Status: ' ||
        CASE
            WHEN v_budget > 600000 THEN 'Well Funded'
            WHEN v_budget >= 400000 THEN 'Adequately Funded'
            ELSE 'Underfunded'
        END
    );
END;
/ 
    
--D3. Fetches employee 14, assigns a rank based on job title, and checks promotion eligibility.
DECLARE
    v_employee employees%ROWTYPE;
    v_rank_number NUMBER;
    v_rank_title VARCHAR2(50);
BEGIN
    SELECT * INTO v_employee FROM employees WHERE employee_id = 14;

    CASE
        WHEN v_employee.job_title = 'Full Professor' THEN
            v_rank_number := 1;
            v_rank_title := 'Senior Academic';
        WHEN v_employee.job_title = 'Associate Professor' THEN
            v_rank_number := 2;
            v_rank_title := 'Mid Academic';
        WHEN v_employee.job_title = 'Assistant Professor' THEN
            v_rank_number := 3;
            v_rank_title := 'Junior Academic';
        WHEN v_employee.job_title LIKE '%Developer%'
          OR v_employee.job_title LIKE '%Engineer%' THEN
            v_rank_number := 4;
            v_rank_title := 'Technical Staff';
        WHEN v_employee.job_title LIKE '%Admin%'
          OR v_employee.job_title LIKE '%Coordinator%' THEN
            v_rank_number := 5;
            v_rank_title := 'Administrative Staff';
        ELSE
            v_rank_number := 6;
            v_rank_title := 'General Staff';
    END CASE;

    DBMS_OUTPUT.PUT_LINE('Employee: ' ||v_employee.first_name || ' ' ||v_employee.last_name);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_employee.job_title);
    DBMS_OUTPUT.PUT_LINE('Rank Number: ' || v_rank_number);
    DBMS_OUTPUT.PUT_LINE('Rank Title: ' || v_rank_title);
    DBMS_OUTPUT.PUT_LINE('Salary: ' || v_employee.salary);

    IF v_rank_number <= 2 AND v_employee.salary < 100000 THEN
        DBMS_OUTPUT.PUT_LINE('Promotion eligible');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
    END IF;
END;
/ 
    
--Section E 
--E1. Adds courses in course_id order until the total credits reach at least 15, calculating the running tuition cost.
DECLARE
    v_course_id courses.course_id%TYPE := 101;
    v_course_name courses.course_name%TYPE;
    v_credits courses.credits%TYPE;
    v_total_credits NUMBER := 0;
    v_total_tuition NUMBER := 0;
    v_tuition_per_credit CONSTANT NUMBER := 150000;
BEGIN
    LOOP
        SELECT course_name, credits INTO v_course_name, v_credits FROM courses WHERE course_id = v_course_id;

        v_total_credits := v_total_credits + v_credits;
        v_total_tuition := v_total_tuition + (v_credits * v_tuition_per_credit);

        DBMS_OUTPUT.PUT_LINE( 'Added: ' || v_course_name || ' (' || v_credits || ')' || ' | Total: ' || v_total_credits ||
            ' credits | RWF ' || TO_CHAR(v_total_tuition, 'FM999,999,999'));

        EXIT WHEN v_total_credits >= 15;
        
        v_course_id := v_course_id + 1;
    END LOOP;
    
    DBMS_OUTPUT.PUT_LINE('Final Total Credits: ' || v_total_credits);
    DBMS_OUTPUT.PUT_LINE('Final Total Tuition: RWF ' || TO_CHAR(v_total_tuition, 'FM999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Average Cost per Credit: RWF ' || TO_CHAR(v_total_tuition / v_total_credits, 'FM999,999,999'));
END;
/ 

--E2. Processes Computer Science employees with a WHILE loop and calculates salary statistics.
DECLARE
    CURSOR c_employees IS 
    SELECT first_name, last_name, salary FROM employees WHERE department = 'Computer Science' ORDER BY employee_id;

    v_first_name employees.first_name%TYPE;
    v_last_name employees.last_name%TYPE;
    v_salary employees.salary%TYPE;

    v_total_employees NUMBER := 0;
    v_total_salary NUMBER := 0;
    v_high_earners NUMBER := 0;
    v_low_earners NUMBER := 0;
    v_highest_salary NUMBER := 0;
    v_highest_name VARCHAR2(200);
    v_average_salary NUMBER;
BEGIN
    OPEN c_employees;
    FETCH c_employees INTO v_first_name, v_last_name, v_salary;

    WHILE c_employees%FOUND LOOP

        v_total_employees := v_total_employees + 1;
        v_total_salary := v_total_salary + v_salary;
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
        FETCH c_employees INTO v_first_name, v_last_name, v_salary;

    END LOOP;

    CLOSE c_employees;
    IF v_total_employees > 0 THEN
        v_average_salary := v_total_salary / v_total_employees;
    ELSE
        v_average_salary := 0;
    END IF;
    DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
    DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_total_employees);
    DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' ||TO_CHAR(v_total_salary, 'FM999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' || TO_CHAR(v_average_salary, 'FM999,999,999.00'));
    DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high_earners);
    DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low_earners);
    DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_highest_name || ' - RWF ' || TO_CHAR(v_highest_salary, 'FM999,999,999'));
    DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/

--E3. Processes student IDs 1001 to 1010, assigns performance and course-load labels, and prints a summary.
DECLARE
    v_first_name students.first_name%TYPE;
    v_last_name students.last_name%TYPE;
    v_gpa students.gpa%TYPE;
    v_enrollments NUMBER;

    v_performance VARCHAR2(30);
    v_course_load  VARCHAR2(30);
    v_students_printed NUMBER := 0;
    v_summa NUMBER := 0;
    v_magna NUMBER := 0;
    v_cum_laude NUMBER := 0;
    v_satisfactory NUMBER := 0;
    v_probation NUMBER := 0;
BEGIN
    FOR i IN 1001..1010 LOOP
        SELECT first_name, last_name, gpa INTO v_first_name, v_last_name, v_gpa FROM students WHERE student_id = i;

        SELECT COUNT(*) INTO v_enrollments FROM enrollments WHERE student_id = i;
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
        DBMS_OUTPUT.PUT_LINE('ID:' || i || ' | ' || v_first_name || ' ' || v_last_name || ' | GPA:' || TO_CHAR(v_gpa, 'FM0.0') ||
            ' | ' || v_performance ||' | ' || v_course_load );

        v_students_printed := v_students_printed + 1;

        CASE v_performance
            WHEN 'Summa Cum Laude' THEN
                v_summa := v_summa + 1;
            WHEN 'Magna Cum Laude' THEN
                v_magna := v_magna + 1;
            WHEN 'Cum Laude' THEN
                v_cum_laude := v_cum_laude + 1;
            WHEN 'Satisfactory' THEN
                v_satisfactory := v_satisfactory + 1;
            WHEN 'Probation' THEN
                v_probation := v_probation + 1;
        END CASE;

    END LOOP;

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('===== Academic Performance Summary =====');
    DBMS_OUTPUT.PUT_LINE('Students Printed: ' || v_students_printed);
    DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa);
    DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_magna);
    DBMS_OUTPUT.PUT_LINE('Cum Laude: ' || v_cum_laude);
    DBMS_OUTPUT.PUT_LINE('Satisfactory: ' || v_satisfactory);
    DBMS_OUTPUT.PUT_LINE('Probation: ' || v_probation);
    DBMS_OUTPUT.PUT_LINE('========================================');
END;
/ 

--Section F
--F1. Employee Profile Report: combines employee profile, salary analysis,
-- and department salary comparison into one anonymous PL/SQL block.
DECLARE
    v_employee employees%ROWTYPE;
    v_years_service NUMBER;
    v_service_status VARCHAR2(30);
    v_pay_grade NUMBER;
    v_raise_status VARCHAR2(50);
    v_proposed_salary NUMBER;
    v_colleagues NUMBER := 0;
    v_highest_salary NUMBER := 0;
    v_earning_more NUMBER := 0;

BEGIN
    -- STEP 1: PROFILE
    SELECT * INTO v_employee FROM employees WHERE employee_id = 5;

    v_years_service := MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12;

    IF v_years_service < 2 THEN
        v_service_status := 'Probationary';
    ELSIF v_years_service <= 5 THEN
        v_service_status := 'Confirmed';
    ELSE
        v_service_status := 'Senior Staff';
    END IF;


    -- STEP 2: SALARY ANALYSIS

    v_pay_grade :=
        CASE
            WHEN v_employee.salary < 60000 THEN 1
            WHEN v_employee.salary < 75000 THEN 2
            WHEN v_employee.salary < 90000 THEN 3
            WHEN v_employee.salary < 110000 THEN 4
            ELSE 5
        END;

    IF v_years_service > 3
       AND v_employee.salary < 85000 THEN
        v_raise_status := 'Raise recommended';
        v_proposed_salary := v_employee.salary * 1.10;
    ELSE
        v_raise_status := 'No raise due';
        v_proposed_salary := v_employee.salary;
    END IF;

    -- STEP 3: DEPARTMENT SUMMARY

    FOR emp IN (SELECT employee_id, salary FROM employees WHERE department = v_employee.department) LOOP

        IF emp.employee_id <> v_employee.employee_id THEN
            v_colleagues := v_colleagues + 1;
            IF emp.salary > v_employee.salary THEN
                v_earning_more := v_earning_more + 1;
            END IF;
        END IF;
        IF emp.salary > v_highest_salary THEN
            v_highest_salary := emp.salary;
        END IF;

    END LOOP;

    -- STEP 4: FINAL REPORT

    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('         EMPLOYEE PROFILE REPORT');
    DBMS_OUTPUT.PUT_LINE('        AUCA Staff Records System');
    DBMS_OUTPUT.PUT_LINE('========================================');

    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_employee.first_name || ' ' || v_employee.last_name || ' 
    (ID: ' || v_employee.employee_id || ')');
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_employee.department);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_employee.job_title);
    DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(v_employee.hire_date, 'DD-MON-YY') ||' | Years of Service: ' ||
    TO_CHAR(v_years_service, 'FM0.0'));
    DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_service_status);
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_employee.salary, 'FM999,999') || ' | Pay Grade: ' || v_pay_grade);
    DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_status);
    DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || TO_CHAR(v_proposed_salary, 'FM999,999'));
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleagues);
    DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TO_CHAR(v_highest_salary, 'FM999,999') );
    DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_earning_more);
    DBMS_OUTPUT.PUT_LINE('========================================');

END;
/ 

--Section G
--G1. Returns the Computer Science salary statistics and the highest-paid employee with simple sql not pl/sql
WITH Stats AS (
    SELECT
        COUNT(*) AS total_employees,
        SUM(salary) AS total_salary_bill,
        ROUND(AVG(salary), 2) AS average_salary,
        SUM(CASE WHEN salary > 75000 THEN 1 ELSE 0 END) AS high_earners,
        SUM(CASE WHEN salary < 65000 THEN 1 ELSE 0 END) AS low_earners,
        MAX(salary) AS highest_paid_salary
    FROM employees
    WHERE department = 'Computer Science'
),
TopEmployee AS (
    SELECT first_name || ' ' || last_name AS highest_paid_employee
    FROM employees
    WHERE department = 'Computer Science'
    ORDER BY salary DESC
    FETCH FIRST 1 ROW ONLY
)
SELECT 
    s.total_employees,
    s.total_salary_bill,
    s.average_salary,
    s.high_earners,
    s.low_earners,
    e.highest_paid_employee,
    s.highest_paid_salary
FROM Stats s
CROSS JOIN TopEmployee e; 
 

    
    
    
    
    