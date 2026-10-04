

SET SERVEROUTPUT ON;
--SECTION A:

-- TASK A1(a): Department Summary

SELECT d.department_name,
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
GROUP BY d.department_name, d.location
ORDER BY total_salary_bill DESC;

-- TASK A1(b): Departments Over Budget

SELECT d.department_name,
       d.budget,
       SUM(e.salary) AS total_salary_bill,
       SUM(e.salary) - d.budget AS amount_over_budget
FROM departments d
JOIN employees e
    ON e.department = d.department_name
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget;



--SECTION B:


-- TASK B1: Variables and DBMS_OUTPUT
-- Declare variables and display their values.
DECLARE
    v_course_name VARCHAR2(100) := 'Database Management Systems';
    v_credits    NUMBER(1) := DBMS_RANDOM.VALUE(1,5);
    v_start_date DATE := DATE '2024-09-01';
    v_heavy      BOOLEAN;
BEGIN
    v_heavy := v_credits >= 3;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_start_date, 'DD-MON-YY'));

    IF v_heavy THEN
        DBMS_OUTPUT.PUT_LINE('Heavy Course: TRUE');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Heavy Course: FALSE');
    END IF;
END;
/

-- TASK B2: SELECT INTO and %TYPE
-- Fetch course_id 110 and display its information.
DECLARE
    v_course_name   courses.course_name%TYPE;
    v_instructor    courses.instructor%TYPE;
    v_credits      courses.credits%TYPE;
    v_max_students courses.max_students%TYPE;
BEGIN
    SELECT course_name,
           instructor,
           credits,
           max_students
    INTO   v_course_name,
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

-- TASK B3:%ROWTYPE and Years of Service
-- Fetch employee_id 22 and calculate complete years worked.
DECLARE
    v_employee employees%ROWTYPE;
    v_years    NUMBER;
BEGIN
    SELECT *
    INTO v_employee
    FROM employees
    WHERE employee_id = 22;

    v_years := TRUNC(
        MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12
    );

    DBMS_OUTPUT.PUT_LINE(
        'Employee: ' || v_employee.first_name || ' ' || v_employee.last_name
    );

    DBMS_OUTPUT.PUT_LINE(
        'Department: ' || v_employee.department
    );

    DBMS_OUTPUT.PUT_LINE(
        'Salary: RWF ' || TO_CHAR(v_employee.salary, '999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Hire Year: ' || EXTRACT(YEAR FROM v_employee.hire_date)
    );

    DBMS_OUTPUT.PUT_LINE(
        'Complete Years Worked: ' || v_years
    );
END;
/


--SECTION C:

-- C1: Check employee commission and salary using IF/ELSIF/ELSE
-- Fetch employee_id 1 and display the appropriate employee profile message.
-- Also calculate and display the employee's total potential earnings.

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
        DBMS_OUTPUT.PUT_LINE('High-value manager with commission');

    ELSIF v_commission IS NOT NULL AND v_salary <= 80000 THEN
        DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');

    ELSIF v_commission IS NULL AND v_salary > 90000 THEN
        DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive');

    ELSE
        DBMS_OUTPUT.PUT_LINE('Standard employee profile');
    END IF;

    v_total_earnings := v_salary +
                        (v_salary * NVL(v_commission, 0));

    DBMS_OUTPUT.PUT_LINE(
        'Total potential earnings: RWF ' ||
        TO_CHAR(v_total_earnings, '999,999.99')
    );
END;
/

-- C2: Check course enrollment and availability
-- Fetch course_id 103, count enrolled students, and display the course status.

DECLARE
    v_course_name courses.course_name%TYPE;
    v_max_students courses.max_students%TYPE;
    v_current_enrollment NUMBER;
BEGIN
    SELECT course_name, max_students
    INTO v_course_name, v_max_students
    FROM courses
    WHERE course_id = 103;

    SELECT COUNT(*)
    INTO v_current_enrollment
    FROM enrollments
    WHERE course_id = 103;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Maximum Students: ' || v_max_students);
    DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_current_enrollment);

    IF v_current_enrollment < (v_max_students * 0.50) THEN
        DBMS_OUTPUT.PUT_LINE('Status: Open');

    ELSIF v_current_enrollment <= (v_max_students * 0.80) THEN
        DBMS_OUTPUT.PUT_LINE('Status: Filling');

    ELSIF v_current_enrollment < v_max_students THEN
        DBMS_OUTPUT.PUT_LINE('Status: Almost Full');

    ELSE
        DBMS_OUTPUT.PUT_LINE('Status: FULL');
    END IF;
END;
/

-- C3: Determine student age category and enrollment cohort
-- Fetch student_id 1020, calculate age, and display the enrollment cohort.

DECLARE
    v_first_name students.first_name%TYPE;
    v_last_name students.last_name%TYPE;
    v_date_of_birth students.date_of_birth%TYPE;
    v_enrollment_date students.enrollment_date%TYPE;
    v_age NUMBER;
    v_enrollment_year NUMBER;
BEGIN
    SELECT first_name,
           last_name,
           date_of_birth,
           enrollment_date
    INTO v_first_name,
         v_last_name,
         v_date_of_birth,
         v_enrollment_date
    FROM students
    WHERE student_id = 1020;

    v_age := TRUNC(
        MONTHS_BETWEEN(SYSDATE, v_date_of_birth) / 12
    );

    v_enrollment_year := EXTRACT(
        YEAR FROM v_enrollment_date
    );

    DBMS_OUTPUT.PUT_LINE(
        'Student: ' || v_first_name || ' ' || v_last_name
    );

    DBMS_OUTPUT.PUT_LINE(
        'Age: ' || v_age
    );

    IF v_age < 20 THEN
        DBMS_OUTPUT.PUT_LINE('Age Category: Under 20');

    ELSIF v_age BETWEEN 20 AND 24 THEN
        DBMS_OUTPUT.PUT_LINE('Age Category: 20-24');

    ELSIF v_age BETWEEN 25 AND 29 THEN
        DBMS_OUTPUT.PUT_LINE('Age Category: 25-29');

    ELSE
        DBMS_OUTPUT.PUT_LINE('Age Category: 30 and above');
    END IF;

    IF v_enrollment_year = 2023 THEN
        DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Joined in ' || v_enrollment_year
        );
    END IF;
END;
/

--SECTION D:

-- D1: Calculate grade using CASE and compare with stored grade
-- Fetch enrollment_id 5, calculate the grade from the score, and compare both grades.

DECLARE
    v_score enrollments.score%TYPE;
    v_stored_grade enrollments.grade%TYPE;
    v_calculated_grade VARCHAR2(20);
BEGIN
    SELECT score, grade
    INTO v_score, v_stored_grade
    FROM enrollments
    WHERE enrollment_id = 5;

    v_calculated_grade :=
        CASE
            WHEN v_score IS NULL THEN 'Not yet graded'
            WHEN v_score >= 90 THEN 'A'
            WHEN v_score >= 80 THEN 'B'
            WHEN v_score >= 70 THEN 'C'
            WHEN v_score >= 60 THEN 'D'
            ELSE 'F'
        END;

    DBMS_OUTPUT.PUT_LINE('Score: ' || NVL(TO_CHAR(v_score), 'NULL'));
    DBMS_OUTPUT.PUT_LINE('Stored Grade: ' || NVL(v_stored_grade, 'NULL'));
    DBMS_OUTPUT.PUT_LINE('Calculated Grade: ' || v_calculated_grade);

    IF NVL(v_stored_grade, 'Not yet graded') = v_calculated_grade THEN
        DBMS_OUTPUT.PUT_LINE('Grades match.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Grades do not match.');
    END IF;
END;
/

-- D2: Determine department building code and budget status
-- Fetch the Computer Science department and classify its building and budget.

DECLARE
    v_department_name departments.department_name%TYPE;
    v_location departments.location%TYPE;
    v_budget departments.budget%TYPE;
    v_building_code VARCHAR2(10);
    v_budget_status VARCHAR2(30);
BEGIN
    SELECT department_name, location, budget
    INTO v_department_name, v_location, v_budget
    FROM departments
    WHERE department_name = 'Computer Science';

    v_building_code :=
        CASE v_location
            WHEN 'Main Campus' THEN 'MC'
            WHEN 'Kigali Campus' THEN 'KC'
            WHEN 'West Campus' THEN 'WC'
            ELSE 'OTHER'
        END;

    v_budget_status :=
        CASE
            WHEN v_budget > 600000 THEN 'Well Funded'
            WHEN v_budget >= 400000 THEN 'Adequately Funded'
            ELSE 'Underfunded'
        END;

    DBMS_OUTPUT.PUT_LINE(
        'Department: ' || v_department_name
    );

    DBMS_OUTPUT.PUT_LINE(
        'Location: ' || v_location
    );

    DBMS_OUTPUT.PUT_LINE(
        'Building Code: ' || v_building_code
    );

    DBMS_OUTPUT.PUT_LINE(
        'Budget: RWF ' || TO_CHAR(v_budget, '999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Budget Status: ' || v_budget_status
    );
END;
/

-- D3: Determine employee rank and promotion eligibility
-- Fetch employee_id 14, assign a rank based on job title, and check promotion eligibility.

DECLARE
    v_job_title employees.job_title%TYPE;
    v_salary employees.salary%TYPE;
    v_rank NUMBER;
    v_rank_title VARCHAR2(30);
BEGIN
    SELECT job_title, salary
    INTO v_job_title, v_salary
    FROM employees
    WHERE employee_id = 14;

    CASE
        WHEN v_job_title = 'Professor' THEN
            v_rank := 1;
            v_rank_title := 'Professor';

        WHEN v_job_title = 'Assistant Professor' THEN
            v_rank := 2;
            v_rank_title := 'Assistant Professor';

        WHEN v_job_title = 'Associate Professor' THEN
            v_rank := 3;
            v_rank_title := 'Associate Professor';

        ELSE
            v_rank := 4;
            v_rank_title := v_job_title;
    END CASE;

    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_job_title);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_salary, '999,999'));
    DBMS_OUTPUT.PUT_LINE('Rank: ' || v_rank);
    DBMS_OUTPUT.PUT_LINE('Rank Title: ' || v_rank_title);

    IF v_rank <= 2 AND v_salary < 100000 THEN
        DBMS_OUTPUT.PUT_LINE('Promotion Eligible: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Promotion Eligible: NO');
    END IF;
END;
/

--SECTION E:

-- E1: Calculate tuition using a Basic LOOP
-- Add courses in ascending course_id order until the total reaches at least 15 credits.

DECLARE
    v_course_id courses.course_id%TYPE := 101;
    v_course_name courses.course_name%TYPE;
    v_credits courses.credits%TYPE;
    v_total_credits NUMBER := 0;
    v_total_tuition NUMBER := 0;
    v_tuition_per_credit CONSTANT NUMBER := 150000;
BEGIN
    LOOP
        SELECT course_name, credits
        INTO v_course_name, v_credits
        FROM courses
        WHERE course_id = v_course_id;

        v_total_credits := v_total_credits + v_credits;
        v_total_tuition := v_total_tuition +
                           (v_credits * v_tuition_per_credit);

        DBMS_OUTPUT.PUT_LINE(
            'Added: ' || v_course_id || ' - ' ||
            v_course_name || ' (' || v_credits || ' credits)'
        );

        EXIT WHEN v_total_credits >= 15;

        v_course_id := v_course_id + 1;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        'Total Credits: ' || v_total_credits
    );

    DBMS_OUTPUT.PUT_LINE(
        'Total Tuition: RWF ' ||
        TO_CHAR(v_total_tuition, '999,999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Average Cost per Credit: RWF ' ||
        TO_CHAR(
            v_total_tuition / v_total_credits,
            '999,999.99'
        )
    );
END;
/

-- E2: Analyze Computer Science employee salaries using a WHILE loop
-- Process every Computer Science employee and calculate salary statistics.

DECLARE
    CURSOR c_employees IS
        SELECT employee_id, first_name, last_name, salary
        FROM employees
        WHERE department = 'Computer Science'
        ORDER BY employee_id;

    v_employee_id employees.employee_id%TYPE;
    v_first_name employees.first_name%TYPE;
    v_last_name employees.last_name%TYPE;
    v_salary employees.salary%TYPE;

    v_total_salary NUMBER := 0;
    v_high_earners NUMBER := 0;
    v_low_earners NUMBER := 0;
    v_highest_salary NUMBER := 0;
    v_highest_name VARCHAR2(100);

    v_has_employee BOOLEAN := FALSE;
BEGIN
    OPEN c_employees;

    FETCH c_employees
    INTO v_employee_id, v_first_name, v_last_name, v_salary;

    WHILE c_employees%FOUND LOOP

        v_has_employee := TRUE;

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

        FETCH c_employees
        INTO v_employee_id, v_first_name, v_last_name, v_salary;

    END LOOP;

    CLOSE c_employees;

    DBMS_OUTPUT.PUT_LINE('Department: Computer Science');
    DBMS_OUTPUT.PUT_LINE('Total Salary: RWF ' ||
                         TO_CHAR(v_total_salary, '999,999,999'));
    DBMS_OUTPUT.PUT_LINE('High Earners (> RWF 75,000): ' ||
                         v_high_earners);
    DBMS_OUTPUT.PUT_LINE('Low Earners (< RWF 65,000): ' ||
                         v_low_earners);
    DBMS_OUTPUT.PUT_LINE('Highest Paid Employee: ' ||
                         v_highest_name);
    DBMS_OUTPUT.PUT_LINE('Highest Salary: RWF ' ||
                         TO_CHAR(v_highest_salary, '999,999'));
END;
/

-- E3: Analyze student performance and course load
-- Process student IDs 1001 to 1010 using a numeric FOR loop.

DECLARE
    v_first_name students.first_name%TYPE;
    v_last_name students.last_name%TYPE;
    v_gpa students.gpa%TYPE;
    v_course_count NUMBER;

    v_performance VARCHAR2(30);
    v_course_load VARCHAR2(30);

    v_summa NUMBER := 0;
    v_magna NUMBER := 0;
    v_cum_laude NUMBER := 0;
    v_satisfactory NUMBER := 0;
    v_probation NUMBER := 0;
BEGIN
    FOR v_student_id IN 1001..1010 LOOP

        SELECT first_name, last_name, gpa
        INTO v_first_name, v_last_name, v_gpa
        FROM students
        WHERE student_id = v_student_id;

        SELECT COUNT(*)
        INTO v_course_count
        FROM enrollments
        WHERE student_id = v_student_id;

        v_performance :=
            CASE
                WHEN v_gpa >= 3.9 THEN 'Summa'
                WHEN v_gpa >= 3.7 THEN 'Magna'
                WHEN v_gpa >= 3.5 THEN 'Cum Laude'
                WHEN v_gpa >= 3.0 THEN 'Satisfactory'
                ELSE 'Probation'
            END;

        v_course_load :=
            CASE
                WHEN v_course_count <= 1 THEN 'Under-enrolled'
                WHEN v_course_count <= 3 THEN 'Normal Load'
                ELSE 'Full Load'
            END;

        CASE v_performance
            WHEN 'Summa' THEN
                v_summa := v_summa + 1;
            WHEN 'Magna' THEN
                v_magna := v_magna + 1;
            WHEN 'Cum Laude' THEN
                v_cum_laude := v_cum_laude + 1;
            WHEN 'Satisfactory' THEN
                v_satisfactory := v_satisfactory + 1;
            WHEN 'Probation' THEN
                v_probation := v_probation + 1;
        END CASE;

        DBMS_OUTPUT.PUT_LINE(
            v_student_id || ' - ' ||
            v_first_name || ' ' || v_last_name ||
            ' | GPA: ' || v_gpa ||
            ' | Courses: ' || v_course_count ||
            ' | Performance: ' || v_performance ||
            ' | Course Load: ' || v_course_load
        );

    END LOOP;

    DBMS_OUTPUT.PUT_LINE('--- Performance Counts ---');
    DBMS_OUTPUT.PUT_LINE('Summa: ' || v_summa);
    DBMS_OUTPUT.PUT_LINE('Magna: ' || v_magna);
    DBMS_OUTPUT.PUT_LINE('Cum Laude: ' || v_cum_laude);
    DBMS_OUTPUT.PUT_LINE('Satisfactory: ' || v_satisfactory);
    DBMS_OUTPUT.PUT_LINE('Probation: ' || v_probation);
END;
/

--SECTION F:

-- F1: Integrated employee report
-- Fetch employee_id 5, calculate years of service, determine pay grade,
-- check raise eligibility, and analyze department colleagues.

DECLARE
    v_employee employees%ROWTYPE;

    v_years_service NUMBER;
    v_pay_grade VARCHAR2(20);
    v_raise_recommendation VARCHAR2(50);

    v_highest_salary NUMBER := 0;
    v_highest_name VARCHAR2(100);

    v_colleague_count NUMBER := 0;
    v_higher_salary_count NUMBER := 0;
BEGIN
    -- Fetch Tom's complete employee record
    SELECT *
    INTO v_employee
    FROM employees
    WHERE employee_id = 5;

    -- Calculate complete years of service
    v_years_service := TRUNC(
        MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12
    );

    -- Classify years of service
    IF v_years_service < 3 THEN
        DBMS_OUTPUT.PUT_LINE('Service Classification: New Employee');
    ELSIF v_years_service <= 7 THEN
        DBMS_OUTPUT.PUT_LINE('Service Classification: Experienced Employee');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Service Classification: Long-Service Employee');
    END IF;

    -- Determine pay grade based on salary
    v_pay_grade :=
        CASE
            WHEN v_employee.salary < 60000 THEN 'Grade C'
            WHEN v_employee.salary < 85000 THEN 'Grade B'
            ELSE 'Grade A'
        END;

    -- Check raise recommendation
    IF v_years_service > 3 AND v_employee.salary < 85000 THEN
        v_raise_recommendation := 'Raise Recommended';
    ELSE
        v_raise_recommendation := 'No Raise Recommended';
    END IF;

    DBMS_OUTPUT.PUT_LINE('--- Employee Report ---');
    DBMS_OUTPUT.PUT_LINE(
        'Employee: ' ||
        v_employee.first_name || ' ' ||
        v_employee.last_name
    );

    DBMS_OUTPUT.PUT_LINE(
        'Department: ' || v_employee.department
    );

    DBMS_OUTPUT.PUT_LINE(
        'Job Title: ' || v_employee.job_title
    );

    DBMS_OUTPUT.PUT_LINE(
        'Salary: RWF ' ||
        TO_CHAR(v_employee.salary, '999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Hire Year: ' ||
        EXTRACT(YEAR FROM v_employee.hire_date)
    );

    DBMS_OUTPUT.PUT_LINE(
        'Years of Service: ' || v_years_service
    );

    DBMS_OUTPUT.PUT_LINE(
        'Pay Grade: ' || v_pay_grade
    );

    DBMS_OUTPUT.PUT_LINE(
        'Recommendation: ' || v_raise_recommendation
    );

    -- Process Tom's department colleagues
    FOR colleague IN (
        SELECT employee_id,
               first_name,
               last_name,
               salary
        FROM employees
        WHERE department = v_employee.department
          AND employee_id <> v_employee.employee_id
    ) LOOP

        v_colleague_count := v_colleague_count + 1;

        IF colleague.salary > v_employee.salary THEN
            v_higher_salary_count := v_higher_salary_count + 1;
        END IF;

        IF colleague.salary > v_highest_salary THEN
            v_highest_salary := colleague.salary;
            v_highest_name :=
                colleague.first_name || ' ' || colleague.last_name;
        END IF;

    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        'Department Colleagues: ' || v_colleague_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'Highest Paid Colleague: ' || v_highest_name
    );

    DBMS_OUTPUT.PUT_LINE(
        'Highest Colleague Salary: RWF ' ||
        TO_CHAR(v_highest_salary, '999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Colleagues Earning More Than Tom: ' ||
        v_higher_salary_count
    );
END;
/

--SECTION G:
-- G1: Compare SQL results with the E2 employee report
-- Calculate salary statistics for Computer Science employees.

SELECT
    COUNT(*) AS total_employees,
    SUM(salary) AS total_salary,
    COUNT(CASE WHEN salary > 75000 THEN 1 END) AS high_earners,
    COUNT(CASE WHEN salary < 65000 THEN 1 END) AS low_earners,
    MAX(salary) AS highest_salary
FROM employees
WHERE department = 'Computer Science';




