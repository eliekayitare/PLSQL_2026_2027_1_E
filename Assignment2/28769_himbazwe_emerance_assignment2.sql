
-- INSY 8311 - DATABASE DEVELOPMENT WITH PL/SQL
-- ASSIGNMENT 2
-- Student: 28769 Himbazwe Emerance
SET SERVEROUTPUT ON;

-- A1(a) - Department Report
SELECT 
    d.department_name, 
    d.location, 
    COUNT(e.employee_id) AS employee_count, 
    NVL(SUM(e.salary), 0) AS total_salary_bill, 
    NVL(ROUND(AVG(e.salary), 2), 0) AS average_salary, 
    ( 
        SELECT COUNT(*) 
        FROM courses c 
        WHERE c.department = d.department_name 
    ) AS course_count 
FROM departments d 
LEFT JOIN employees e 
    ON e.department = d.department_name 
GROUP BY 
    d.department_name, 
    d.location 
ORDER BY 
    total_salary_bill DESC;

-- A1(b) - Departments Over Budget
SELECT 
    d.department_name, 
    d.budget, 
    SUM(e.salary) AS total_salary_bill 
FROM departments d 
JOIN employees e 
    ON e.department = d.department_name 
GROUP BY 
    d.department_name, 
    d.budget 
HAVING SUM(e.salary) > d.budget 
ORDER BY 
    total_salary_bill DESC;

-- B1 - Variables and Data Types

SET SERVEROUTPUT ON; 
 
DECLARE 
    v_course_name VARCHAR2(100) := 'PL/SQL Programming'; 
    v_credits    NUMBER(1) := 3; 
    v_date       DATE := DATE '2024-09-01'; 
    v_is_valid   BOOLEAN; 
BEGIN 
    v_is_valid := v_credits >= 3; 
 
    DBMS_OUTPUT.PUT_LINE('Course Name: ' || v_course_name); 
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits); 
    DBMS_OUTPUT.PUT_LINE('Date: ' || TO_CHAR(v_date, 'DD-MON-YYYY')); 
 
    IF v_is_valid THEN 
        DBMS_OUTPUT.PUT_LINE('At least 3 credits: TRUE'); 
    ELSE 
        DBMS_OUTPUT.PUT_LINE('At least 3 credits: FALSE'); 
    END IF; 
END; 
/

-- B2 - %TYPE and SELECT INTO

SET SERVEROUTPUT ON; 
 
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
 
    DBMS_OUTPUT.PUT_LINE('Course Name: ' || v_course_name); 
    DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor); 
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits); 
    DBMS_OUTPUT.PUT_LINE('Maximum Students: ' || v_max_students); 
 
    IF v_max_students <= 25 THEN 
        DBMS_OUTPUT.PUT_LINE('Limited seats'); 
    END IF; 
END; 
/

-- B3 %ROWTYPE

SET SERVEROUTPUT ON; 
 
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
 
    DBMS_OUTPUT.PUT_LINE('Full Name: ' || 
                         v_employee.first_name || ' ' || 
                         v_employee.last_name); 
 
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_employee.department); 
    DBMS_OUTPUT.PUT_LINE('Salary: ' || v_employee.salary); 
    DBMS_OUTPUT.PUT_LINE('Hire Year: ' || 
                         TO_CHAR(v_employee.hire_date, 'YYYY')); 
    DBMS_OUTPUT.PUT_LINE('Complete Years Worked: ' || v_years_worked); 
END; 
/

-- C1 IF / ELSIF / ELSE

SET SERVEROUTPUT ON; 
 
DECLARE 
    v_salary employees.salary%TYPE; 
    v_commission employees.commission_pct%TYPE; 
    v_total NUMBER; 
BEGIN 
    SELECT salary, commission_pct 
    INTO v_salary, v_commission 
    FROM employees 
    WHERE employee_id = 1; 
 
    v_total := v_salary + (v_salary * NVL(v_commission, 0)); 
 
    IF v_commission IS NULL THEN 
        DBMS_OUTPUT.PUT_LINE('Commission: No commission'); 
    ELSIF v_commission >= 0.05 THEN 
        DBMS_OUTPUT.PUT_LINE('Commission: High commission'); 
    ELSE 
        DBMS_OUTPUT.PUT_LINE('Commission: Low commission'); 
    END IF; 
 
    IF v_salary >= 90000 THEN 
        DBMS_OUTPUT.PUT_LINE('Salary Level: High'); 
    ELSIF v_salary >= 70000 THEN 
        DBMS_OUTPUT.PUT_LINE('Salary Level: Medium'); 
    ELSE 
        DBMS_OUTPUT.PUT_LINE('Salary Level: Low'); 
    END IF; 
 
    DBMS_OUTPUT.PUT_LINE('Total Potential Earnings: ' || v_total); 
END; 
/

-- C2 - IF / ELSIF / ELSE

SET SERVEROUTPUT ON; 
 
DECLARE 
    v_max_students courses.max_students%TYPE; 
    v_enrolled NUMBER; 
BEGIN 
    SELECT max_students 
    INTO v_max_students 
    FROM courses 
    WHERE course_id = 103; 
 
    SELECT COUNT(*) 
    INTO v_enrolled 
    FROM enrollments 
    WHERE course_id = 103; 
 
    DBMS_OUTPUT.PUT_LINE('Maximum Students: ' || v_max_students); 
    DBMS_OUTPUT.PUT_LINE('Enrolled Students: ' || v_enrolled); 
 
    IF v_enrolled >= v_max_students THEN 
        DBMS_OUTPUT.PUT_LINE('Status: Full'); 
    ELSIF v_enrolled >= v_max_students * 0.8 THEN 
        DBMS_OUTPUT.PUT_LINE('Status: Limited'); 
    ELSE 
        DBMS_OUTPUT.PUT_LINE('Status: Available'); 
    END IF; 
END; 
/
-- C3 - IF / ELSIF / ELSE
SET SERVEROUTPUT ON; 
 
DECLARE 
    v_date_of_birth students.date_of_birth%TYPE; 
    v_enrollment_date students.enrollment_date%TYPE; 
    v_age NUMBER; 
    v_year NUMBER; 
BEGIN 
    SELECT date_of_birth, enrollment_date 
    INTO v_date_of_birth, v_enrollment_date 
    FROM students 
    WHERE student_id = 1020; 
 
    v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_date_of_birth) / 12); 
    v_year := EXTRACT(YEAR FROM v_enrollment_date); 
 
    DBMS_OUTPUT.PUT_LINE('Age: ' || v_age); 
 
    IF v_age < 18 THEN 
        DBMS_OUTPUT.PUT_LINE('Age Category: Minor'); 
    ELSIF v_age <= 25 THEN 
        DBMS_OUTPUT.PUT_LINE('Age Category: Young Adult'); 
    ELSE 
        DBMS_OUTPUT.PUT_LINE('Age Category: Adult'); 
    END IF; 
 
    IF v_year = 2023 THEN 
        DBMS_OUTPUT.PUT_LINE('Enrollment: Enrolled in 2023'); 
    ELSE 
        DBMS_OUTPUT.PUT_LINE('Enrollment: Joined in ' || v_year); 
    END IF; 
END; 
/

-- D1 CASE

SET SERVEROUTPUT ON; 
 
DECLARE 
    v_score enrollments.score%TYPE; 
    v_stored_grade enrollments.grade%TYPE; 
    v_calculated_grade VARCHAR2(2); 
BEGIN 
    SELECT score, grade 
    INTO v_score, v_stored_grade 
    FROM enrollments 
    WHERE enrollment_id = 5; 
 
    v_calculated_grade := 
        CASE 
            WHEN v_score >= 90 THEN 'A' 
            WHEN v_score >= 80 THEN 'B' 
            WHEN v_score >= 70 THEN 'C' 
            WHEN v_score >= 60 THEN 'D' 
            ELSE 'F' 
        END; 
 
    DBMS_OUTPUT.PUT_LINE('Score: ' || v_score); 
    DBMS_OUTPUT.PUT_LINE('Stored Grade: ' || v_stored_grade); 
    DBMS_OUTPUT.PUT_LINE('Calculated Grade: ' || v_calculated_grade); 
 
    IF v_stored_grade = v_calculated_grade THEN 
        DBMS_OUTPUT.PUT_LINE('Grades Match: YES'); 
    ELSE 
        DBMS_OUTPUT.PUT_LINE('Grades Match: NO'); 
    END IF; 
END; 
/

-- D2 CASE

SET SERVEROUTPUT ON; 
 
DECLARE 
    v_department departments.department_name%TYPE := 'Computer Science'; 
    v_budget departments.budget%TYPE; 
    v_building VARCHAR2(20); 
    v_budget_status VARCHAR2(20); 
BEGIN 
    SELECT budget 
    INTO v_budget 
    FROM departments 
    WHERE department_name = v_department; 
 
    v_building := 
        CASE v_department 
            WHEN 'Computer Science' THEN 'ICT-01' 
            WHEN 'Mathematics' THEN 'SCI-01' 
            WHEN 'Business' THEN 'COM-01' 
            WHEN 'Engineering' THEN 'TEC-01' 
            ELSE 'GEN-01' 
        END; 
 
    v_budget_status := 
        CASE 
            WHEN v_budget >= 600000 THEN 'High Budget' 
            WHEN v_budget >= 400000 THEN 'Medium Budget' 
            ELSE 'Low Budget' 
        END; 
 
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_department); 
    DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_building); 
    DBMS_OUTPUT.PUT_LINE('Budget: ' || v_budget); 
    DBMS_OUTPUT.PUT_LINE('Budget Status: ' || v_budget_status); 
END; 
/

-- D3 CASE + IF

SET SERVEROUTPUT ON; 
 
DECLARE 
    v_job_title employees.job_title%TYPE; 
    v_salary employees.salary%TYPE; 
    v_rank VARCHAR2(30); 
BEGIN 
    SELECT job_title, salary 
    INTO v_job_title, v_salary 
    FROM employees 
    WHERE employee_id = 14; 
 
    v_rank := 
        CASE 
            WHEN v_job_title LIKE '%Professor%' THEN 'Academic Senior' 
            WHEN v_job_title LIKE '%Engineer%' THEN 'Technical' 
            WHEN v_job_title LIKE '%Manager%' THEN 'Management' 
            ELSE 'Other' 
        END; 
 
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_job_title); 
    DBMS_OUTPUT.PUT_LINE('Job Rank: ' || v_rank); 
    DBMS_OUTPUT.PUT_LINE('Salary: ' || v_salary); 
 
    IF v_salary >= 80000 THEN 
        DBMS_OUTPUT.PUT_LINE('Promotion Eligibility: Eligible'); 
    ELSE 
        DBMS_OUTPUT.PUT_LINE('Promotion Eligibility: Not Eligible'); 
    END IF; 
END; 
/

-- E1 Basic LOOP

SET SERVEROUTPUT ON; 
 
DECLARE 
    v_course_id courses.course_id%TYPE; 
    v_course_name courses.course_name%TYPE; 
    v_credits courses.credits%TYPE; 
    v_total_credits NUMBER := 0; 
    v_course_count NUMBER := 0; 
    v_current_id NUMBER := 101; 
BEGIN 
    LOOP 
        SELECT course_id, course_name, credits 
        INTO v_course_id, v_course_name, v_credits 
        FROM courses 
        WHERE course_id = ( 
            SELECT MIN(course_id) 
            FROM courses 
            WHERE course_id >= v_current_id 
        ); 
 
        v_total_credits := v_total_credits + v_credits; 
        v_course_count := v_course_count + 1; 
 
        DBMS_OUTPUT.PUT_LINE( 
            'Added: ' || v_course_id || ' - ' || 
            v_course_name || ' (' || v_credits || ' credits)' 
        ); 
 
        EXIT WHEN v_total_credits >= 15; 
 
        v_current_id := v_course_id + 1; 
    END LOOP; 
 
    DBMS_OUTPUT.PUT_LINE('Total Credits: ' || v_total_credits); 
    DBMS_OUTPUT.PUT_LINE('Courses Added: ' || v_course_count); 
    DBMS_OUTPUT.PUT_LINE( 
        'Average Credits: ' || 
        ROUND(v_total_credits / v_course_count, 2) 
    ); 
END; 
/

-- E1 Basic LOOP (Second Copy You Provided)

SET SERVEROUTPUT ON; 
 
DECLARE 
    v_course_id courses.course_id%TYPE; 
    v_course_name courses.course_name%TYPE; 
    v_credits courses.credits%TYPE; 
    v_total_credits NUMBER := 0; 
    v_course_count NUMBER := 0; 
    v_current_id NUMBER := 101; 
BEGIN 
    LOOP 
        SELECT course_id, course_name, credits 
        INTO v_course_id, v_course_name, v_credits 
        FROM courses 
        WHERE course_id = ( 
            SELECT MIN(course_id) 
            FROM courses 
            WHERE course_id >= v_current_id 
        ); 
 
        v_total_credits := v_total_credits + v_credits; 
        v_course_count := v_course_count + 1; 
 
        DBMS_OUTPUT.PUT_LINE( 
            'Added: ' || v_course_id || ' - ' || 
            v_course_name || ' (' || v_credits || ' credits)' 
        ); 
 
        EXIT WHEN v_total_credits >= 15; 
 
        v_current_id := v_course_id + 1; 
    END LOOP; 
 
    DBMS_OUTPUT.PUT_LINE('Total Credits: ' || v_total_credits); 
    DBMS_OUTPUT.PUT_LINE('Courses Added: ' || v_course_count); 
    DBMS_OUTPUT.PUT_LINE( 
        'Average Credits: ' || 
        ROUND(v_total_credits / v_course_count, 2) 
    ); 
END; 
/
-- E2 WHILE LOOP

SET SERVEROUTPUT ON; 
 
DECLARE 
    v_employee_id employees.employee_id%TYPE; 
    v_salary employees.salary%TYPE; 
    v_first_name employees.first_name%TYPE; 
    v_last_name employees.last_name%TYPE; 
 
    v_total_salary NUMBER := 0; 
    v_employee_count NUMBER := 0; 
    v_high_count NUMBER := 0; 
    v_low_count NUMBER := 0; 
    v_highest_salary NUMBER := 0; 
    v_highest_name VARCHAR2(100); 
 
    CURSOR c_emp IS 
        SELECT employee_id, first_name, last_name, salary 
        FROM employees 
        WHERE department = 'Computer Science' 
        ORDER BY employee_id; 
 
    v_index NUMBER := 0; 
BEGIN 
    OPEN c_emp; 
 
    FETCH c_emp INTO v_employee_id, v_first_name, v_last_name, v_salary; 
 
    WHILE c_emp%FOUND LOOP 
        v_index := v_index + 1; 
 
        v_total_salary := v_total_salary + v_salary; 
        v_employee_count := v_employee_count + 1; 
 
        IF v_salary > 75000 THEN 
            v_high_count := v_high_count + 1; 
        END IF; 
 
        IF v_salary < 65000 THEN 
            v_low_count := v_low_count + 1; 
        END IF; 
 
        IF v_salary > v_highest_salary THEN 
            v_highest_salary := v_salary; 
            v_highest_name := v_first_name || ' ' || v_last_name; 
        END IF; 
 
        FETCH c_emp INTO v_employee_id, v_first_name, v_last_name, v_salary; 
    END LOOP; 
 
    CLOSE c_emp; 
 
    DBMS_OUTPUT.PUT_LINE('Department: Computer Science'); 
    DBMS_OUTPUT.PUT_LINE('Employee Count: ' || v_employee_count); 
    DBMS_OUTPUT.PUT_LINE('Total Salary: ' || v_total_salary); 
    DBMS_OUTPUT.PUT_LINE('Above 75000: ' || v_high_count); 
    DBMS_OUTPUT.PUT_LINE('Below 65000: ' || v_low_count); 
    DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_highest_name); 
    DBMS_OUTPUT.PUT_LINE('Highest Salary: ' || v_highest_salary); 
END; 
/

-- E3 - Numeric FOR Loop

SET SERVEROUTPUT ON; 
 
DECLARE 
    v_first_name students.first_name%TYPE; 
    v_last_name students.last_name%TYPE; 
    v_gpa students.gpa%TYPE; 
    v_enrollment_count NUMBER; 
    v_performance VARCHAR2(20); 
    v_course_load VARCHAR2(20); 
BEGIN 
    FOR i IN 1001..1010 LOOP 
 
        SELECT first_name, last_name, gpa 
        INTO v_first_name, v_last_name, v_gpa 
        FROM students 
        WHERE student_id = i; 
 
        SELECT COUNT(*) 
        INTO v_enrollment_count 
        FROM enrollments 
        WHERE student_id = i; 
 
        v_performance := 
            CASE 
                WHEN v_gpa >= 3.5 THEN 'Excellent' 
                WHEN v_gpa >= 3.0 THEN 'Good' 
                WHEN v_gpa >= 2.0 THEN 'Average' 
                ELSE 'Poor' 
            END; 
 
        v_course_load := 
            CASE 
                WHEN v_enrollment_count >= 4 THEN 'Heavy' 
                WHEN v_enrollment_count >= 2 THEN 'Normal' 
                ELSE 'Light' 
            END; 
 
        DBMS_OUTPUT.PUT_LINE( 
            i || ' - ' || 
            v_first_name || ' ' || v_last_name || 
            ' | GPA: ' || v_gpa || 
            ' | Courses: ' || v_enrollment_count || 
            ' | Performance: ' || v_performance || 
            ' | Load: ' || v_course_load 
        ); 
 
    END LOOP; 
END; 
/

-- F - Combined Employee Profile Challenge

SET SERVEROUTPUT ON; 
 
DECLARE 
    v_emp employees%ROWTYPE; 
    v_years_service NUMBER; 
    v_pay_grade VARCHAR2(20); 
    v_highest_salary NUMBER := 0; 
    v_highest_name VARCHAR2(100); 
    v_colleague_count NUMBER := 0; 
    v_higher_count NUMBER := 0; 
BEGIN 
    SELECT * 
    INTO v_emp 
    FROM employees 
    WHERE employee_id = 5; 
 
    v_years_service := 
        TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12); 
 
    DBMS_OUTPUT.PUT_LINE('Employee: ' || 
                         v_emp.first_name || ' ' || v_emp.last_name); 
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department); 
    DBMS_OUTPUT.PUT_LINE('Salary: ' || v_emp.salary); 
    DBMS_OUTPUT.PUT_LINE('Years of Service: ' || v_years_service); 
 
    IF v_years_service > 5 THEN 
        DBMS_OUTPUT.PUT_LINE('Service Classification: Senior'); 
    ELSIF v_years_service >= 3 THEN 
        DBMS_OUTPUT.PUT_LINE('Service Classification: Experienced'); 
    ELSE 
        DBMS_OUTPUT.PUT_LINE('Service Classification: Junior'); 
    END IF; 
 
    v_pay_grade := 
        CASE 
            WHEN v_emp.salary >= 90000 THEN 'Grade A' 
            WHEN v_emp.salary >= 75000 THEN 'Grade B' 
            WHEN v_emp.salary >= 60000 THEN 'Grade C' 
            ELSE 'Grade D' 
        END; 
 
    DBMS_OUTPUT.PUT_LINE('Pay Grade: ' || v_pay_grade); 
 
    IF v_years_service > 3 AND v_emp.salary < 85000 THEN 
        DBMS_OUTPUT.PUT_LINE('Promotion Eligibility: Eligible'); 
    ELSE 
        DBMS_OUTPUT.PUT_LINE('Promotion Eligibility: Not Eligible'); 
    END IF; 
 
    FOR colleague IN ( 
        SELECT first_name, last_name, salary 
        FROM employees 
        WHERE department = v_emp.department 
          AND employee_id <> v_emp.employee_id 
        ORDER BY salary DESC 
    ) LOOP 
 
        v_colleague_count := v_colleague_count + 1; 
 
        IF colleague.salary > v_highest_salary THEN 
            v_highest_salary := colleague.salary; 
            v_highest_name := 
                colleague.first_name || ' ' || colleague.last_name; 
        END IF; 
 
        IF colleague.salary > v_emp.salary THEN 
            v_higher_count := v_higher_count + 1; 
        END IF; 
 
    END LOOP; 
 
    DBMS_OUTPUT.PUT_LINE('Colleagues in Department: ' || v_colleague_count); 
    DBMS_OUTPUT.PUT_LINE('Highest Paid Colleague: ' || 
                         v_highest_name); 
    DBMS_OUTPUT.PUT_LINE('Highest Colleague Salary: ' || 
                         v_highest_salary); 
    DBMS_OUTPUT.PUT_LINE('Colleagues Earning More Than Tom: ' || 
                         v_higher_count); 
END; 
/
-- G1 - Plain SQL Comparison
SELECT 
    COUNT(*) AS employee_count, 
    SUM(salary) AS total_salary, 
    SUM(CASE WHEN salary > 75000 THEN 1 ELSE 0 END) AS above_75000, 
    SUM(CASE WHEN salary < 65000 THEN 1 ELSE 0 END) AS below_65000, 
    MAX(salary) AS highest_salary 
FROM employees 
WHERE department = 'Computer Science';