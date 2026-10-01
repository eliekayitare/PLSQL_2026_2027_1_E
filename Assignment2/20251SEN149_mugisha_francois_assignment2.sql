--A1.a)this query shows departments,number of employees,courses they offer
-- with salaries
SELECT
   d.department_name,d.location, count(e.employee_id) as total_employees,
 nvl(sum(e.salary),0) as total_salary_bill,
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


--  A1(b):This query finds departments where the total salaries
-- are higher than the department's allocated budget.

SELECT d.department_name, d.budget,
    SUM(e.salary) AS total_salary_bill,
    SUM(e.salary) - d.budget AS amount_over_budget
FROM departments d
JOIN employees e
    ON e.department = d.department_name
GROUP BY
    d.department_name,
    d.budget
HAVING SUM(e.salary) > d.budget;




Task B1:-- This block stores simple course information in variables
-- and prints the values in a clear format.

DECLARE
    v_course_name   VARCHAR2(100) := 'Database Management Systems';
    v_credits       NUMBER(1) := 4;
    v_sem_begin DATE := DATE '2024-09-01';
    v_heavy_course  BOOLEAN;

BEGIN
    v_heavy_course := v_credits >= 3;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE(
        'Semester Start: ' || TO_CHAR(v_sem_begin, 'DD-MON-RR')
    );

    IF v_heavy_course THEN
        DBMS_OUTPUT.PUT_LINE('Heavy Course: TRUE');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Heavy Course: FALSE');
    END IF;
END;
/


-- B2: This query fetches course with ID 110 into variables and
-- checks whether the course has limited seats.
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
    DBMS_OUTPUT.PUT_LINE('Maximum Students: ' || v_max_students);

    IF v_max_students <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Limited seats available!');
    END IF;
END;
/


-- B3: This block fetches the complete employee row into
-- one record variable and calculates years of service.
DECLARE
    v_employee employees%ROWTYPE;
    v_years_worked NUMBER;
BEGIN
SELECT *
    INTO v_employee
    FROM employees
    WHERE employee_id = 22;
    v_years_worked := TRUNC(
        MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12
    );

    DBMS_OUTPUT.PUT_LINE('Name: ' ||
        v_employee.first_name || ' ' || v_employee.last_name);

    DBMS_OUTPUT.PUT_LINE('Department: ' || v_employee.department);
    DBMS_OUTPUT.PUT_LINE('Salary: ' || v_employee.salary);
    DBMS_OUTPUT.PUT_LINE('Hire Year: ' ||
        EXTRACT(YEAR FROM v_employee.hire_date));
 DBMS_OUTPUT.PUT_LINE('Complete Years Worked: ' || v_years_worked);
END;
/


--Task C1: This block checks an employee's salary and commission
-- and calculates the employee's total potential earnings.
DECLARE
    v_salary        employees.salary%TYPE;
    v_commission    employees.commission_pct%TYPE;
BEGIN
    SELECT salary, commission_pct
    INTO v_salary, v_commission
    FROM employees
    WHERE employee_id = 1;
    IF v_commission IS NOT NULL AND v_salary > 80000 THEN
        DBMS_OUTPUT.PUT_LINE(
            'High-value manager with commission');
 ELSIF v_commission IS NOT NULL AND v_salary <= 80000 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Manager with commission, standard tier'
        );
    ELSIF v_commission IS NULL AND v_salary > 90000 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Senior employee, consider adding a commission incentive');
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Standard employee profile'
        );
    END IF;
    DBMS_OUTPUT.PUT_LINE('Total Potential Earnings: RWF ' ||
        TO_CHAR( v_salary + (v_salary * NVL(v_commission, 0)),'999,999'));
END;
/



--C2 This block fetches the course capacity, counts current
-- enrollments, and determines the course availability.
DECLARE
    v_course_name  courses.course_name%TYPE;
    v_max_students courses.max_students%TYPE;
    v_enrolled     NUMBER;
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
        DBMS_OUTPUT.PUT_LINE('Open, plenty of seats available');
    ELSIF v_enrolled <= v_max_students * 0.8 THEN
        DBMS_OUTPUT.PUT_LINE('Filling up, limited seats');
    ELSIF v_enrolled < v_max_students THEN
        DBMS_OUTPUT.PUT_LINE('Almost full, enroll soon');
    ELSE
        DBMS_OUTPUT.PUT_LINE('FULL, enrollment closed');
    END IF;
    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Maximum Capacity: ' || v_max_students);
    DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);
END;
/



--C3: This block fetches student 1020, calculates his age,
-- and determines his age category and enrollment year.
DECLARE
    v_first_name       students.first_name%TYPE;
    v_last_name        students.last_name%TYPE;
    v_date_of_birth    students.date_of_birth%TYPE;
    v_enrollment_date  students.enrollment_date%TYPE;
    v_age              NUMBER;
BEGIN
    SELECT first_name, last_name, date_of_birth, enrollment_date
    INTO v_first_name, v_last_name, v_date_of_birth, v_enrollment_date
    FROM students
    WHERE student_id = 1020;
    v_age := TRUNC( MONTHS_BETWEEN(SYSDATE, v_date_of_birth) / 12);
    DBMS_OUTPUT.PUT_LINE('Student: ' || v_first_name || ' ' || v_last_name);
    DBMS_OUTPUT.PUT_LINE('Age: ' || v_age);
    IF v_age < 18 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Minor student, parental consent required');
  ELSIF v_age <= 25 THEN
        DBMS_OUTPUT.PUT_LINE( 'Traditional student age');
 ELSE
        DBMS_OUTPUT.PUT_LINE('Mature student, eligible for the evening program');
    END IF;
    IF EXTRACT(YEAR FROM v_enrollment_date) = 2023 THEN
        DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Joined in ' || EXTRACT(YEAR FROM v_enrollment_date));
    END IF;
END;
/




--Task D1: This block converts the enrollment score into a letter grade
-- and compares the calculated grade with the stored grade.
DECLARE
    v_score         enrollments.score%TYPE;
    v_stored_grade  enrollments.grade%TYPE;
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
        DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' ||v_stored_grade || ', computed ' ||v_computed_grade || ')');
    END IF;
END;
/



--D2 This block fetches the Computer Science department,
-- assigns its building code, and checks its funding status.
DECLARE
    v_department_name departments.department_name%TYPE;
    v_budget          departments.budget%TYPE;
    v_building_code   VARCHAR2(50);
    v_budget_status   VARCHAR2(30);
BEGIN
    SELECT department_name, budget
    INTO v_department_name, v_budget
    FROM departments
    WHERE department_name = 'Computer Science';
    v_building_code :=
        CASE v_department_name
            WHEN 'Computer Science' THEN 'BLD-CS | ICT Wing'
            WHEN 'Mathematics' THEN 'BLD-MT | Science Wing'
            WHEN 'Business' THEN 'BLD-BS | Commerce Wing'
            WHEN 'Engineering' THEN 'BLD-EN | Technical Wing'
            WHEN 'Psychology' THEN 'BLD-PS | Humanities Wing'
            ELSE 'BLD-GN | General Wing'
        END;
    v_budget_status :=
        CASE
            WHEN v_budget > 600000 THEN 'Well Funded'
            WHEN v_budget >= 400000 THEN 'Adequately Funded'
            ELSE 'Underfunded'
        END;
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_department_name);
    DBMS_OUTPUT.PUT_LINE('Budget: RWF ' || TO_CHAR(v_budget, '999,999'));
    DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_building_code);
    DBMS_OUTPUT.PUT_LINE('Budget Status: ' || v_budget_status);
END;
/



--D3 This block ranks an employee according to job title
-- and checks whether the employee is eligible for promotion.
DECLARE
    v_first_name  employees.first_name%TYPE;
    v_last_name   employees.last_name%TYPE;
    v_job_title   employees.job_title%TYPE;
    v_salary      employees.salary%TYPE;
    v_rank_number NUMBER;
    v_rank_title  VARCHAR2(50);
BEGIN
    SELECT first_name, last_name, job_title, salary
    INTO v_first_name, v_last_name, v_job_title, v_salary
    FROM employees
    WHERE employee_id = 14;
    v_rank_number :=
        CASE
            WHEN v_job_title = 'Full Professor' THEN 1
            WHEN v_job_title = 'Associate Professor' THEN 2
            WHEN v_job_title = 'Assistant Professor' THEN 3
            WHEN v_job_title LIKE '%Developer%'
              OR v_job_title LIKE '%Engineer%' THEN 4
            WHEN v_job_title LIKE '%Admin%'
              OR v_job_title LIKE '%Coordinator%' THEN 5
            ELSE 6
        END;
    v_rank_title :=
        CASE
            WHEN v_job_title = 'Full Professor' THEN 'Senior Academic'
            WHEN v_job_title = 'Associate Professor' THEN 'Mid Academic'
            WHEN v_job_title = 'Assistant Professor' THEN 'Junior Academic'
            WHEN v_job_title LIKE '%Developer%'
              OR v_job_title LIKE '%Engineer%' THEN 'Technical Staff'
            WHEN v_job_title LIKE '%Admin%'
              OR v_job_title LIKE '%Coordinator%' THEN 'Administrative Staff'
            ELSE 'General Staff'
        END;
    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_first_name || ' ' || v_last_name);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_job_title);
    DBMS_OUTPUT.PUT_LINE('Rank Number: ' || v_rank_number);
    DBMS_OUTPUT.PUT_LINE('Rank Title: ' || v_rank_title);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_salary, '999,999'));
    IF v_rank_number <= 2 AND v_salary < 100000 THEN
        DBMS_OUTPUT.PUT_LINE('Promotion eligible');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
    END IF;
END;
/



-- TASK E1: This block adds courses in course ID order until
-- the total credits reach at least 15 credits.
DECLARE
    v_course_id       courses.course_id%TYPE := 101;
    v_course_name     courses.course_name%TYPE;
    v_credits         courses.credits%TYPE;
    v_total_credits   NUMBER := 0;
    v_total_tuition   NUMBER := 0;
    v_tuition_per_credit CONSTANT NUMBER := 150000;

BEGIN
    LOOP
        SELECT course_name, credits
        INTO v_course_name, v_credits
        FROM courses
        WHERE course_id = v_course_id;
        v_total_credits := v_total_credits + v_credits;
        v_total_tuition := v_total_tuition + (v_credits * v_tuition_per_credit);
DBMS_OUTPUT.PUT_LINE('Added: ' || v_course_name ||' (' || v_credits || ')' ||
            ' | Total: ' || v_total_credits ||' credits | RWF ' ||
            TO_CHAR(v_credits * v_tuition_per_credit, '999,999'));
        EXIT WHEN v_total_credits >= 15;
        v_course_id := v_course_id + 1;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Final Total Credits: ' || v_total_credits);
    DBMS_OUTPUT.PUT_LINE('Final Total Tuition: RWF ' || TO_CHAR(v_total_tuition, '999,999') );
    DBMS_OUTPUT.PUT_LINE('Average Cost per Credit: RWF ' || TO_CHAR(v_total_tuition / v_total_credits, '999,999'));
END;
/



--E2 This block processes Computer Science employees one by one
-- and calculates the department salary statistics.
DECLARE
    CURSOR c_employees IS
        SELECT first_name, last_name, salary
        FROM employees
        WHERE department = 'Computer Science'
        ORDER BY employee_id;

    v_employee c_employees%ROWTYPE;
    v_employee_count NUMBER := 0;
    v_total_salary   NUMBER := 0;
    v_high_earners   NUMBER := 0;
    v_low_earners    NUMBER := 0;
    v_highest_salary NUMBER := 0;
    v_highest_name   VARCHAR2(100);
BEGIN
    OPEN c_employees;
    FETCH c_employees INTO v_employee;
    WHILE c_employees%FOUND LOOP
        v_employee_count := v_employee_count + 1;
        v_total_salary := v_total_salary + v_employee.salary;
        IF v_employee.salary > 75000 THEN
            v_high_earners := v_high_earners + 1;
        END IF;
        IF v_employee.salary < 65000 THEN
            v_low_earners := v_low_earners + 1;
        END IF;
        IF v_employee.salary > v_highest_salary THEN
            v_highest_salary := v_employee.salary;
            v_highest_name := v_employee.first_name || ' ' || v_employee.last_name;
        END IF;
        FETCH c_employees INTO v_employee;
    END LOOP;
    CLOSE c_employees;
    DBMS_OUTPUT.PUT_LINE('Computer Science Department Salary Report');
    DBMS_OUTPUT.PUT_LINE('------------------------------------------');
    DBMS_OUTPUT.PUT_LINE( 'Total Employees: ' || v_employee_count );
    DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TO_CHAR(v_total_salary, '999,999') );
    DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' ||TO_CHAR(v_total_salary / v_employee_count, '999,999'));
    DBMS_OUTPUT.PUT_LINE('High Earners (>75,000): ' || v_high_earners);
    DBMS_OUTPUT.PUT_LINE('Low Earners (<65,000): ' || v_low_earners );
    DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_highest_name ||' - RWF ' || TO_CHAR(v_highest_salary, '999,999') );
END;
/



-- E3: This block processes students 1001 to 1010,
-- classifies their GPA and enrollment load.

DECLARE
    v_first_name        students.first_name%TYPE;
    v_last_name         students.last_name%TYPE;
    v_gpa               students.gpa%TYPE;
    v_enrollment_count  NUMBER;
    v_performance       VARCHAR2(30);
    v_load              VARCHAR2(30);
    v_students_printed  NUMBER := 0;
    v_summa             NUMBER := 0;
    v_magna              NUMBER := 0;
    v_cum_laude         NUMBER := 0;
    v_satisfactory      NUMBER := 0;
    v_probation         NUMBER := 0;

BEGIN
    FOR v_student_id IN 1001..1010 LOOP
        SELECT first_name, last_name, gpa
        INTO v_first_name, v_last_name, v_gpa
        FROM students
        WHERE student_id = v_student_id;
        SELECT COUNT(*)
        INTO v_enrollment_count
        FROM enrollments
        WHERE student_id = v_student_id;
        v_performance :=
            CASE
                WHEN v_gpa >= 3.9 THEN 'Summa Cum Laude'
                WHEN v_gpa >= 3.7 THEN 'Magna Cum Laude'
                WHEN v_gpa >= 3.5 THEN 'Cum Laude'
                WHEN v_gpa >= 3.0 THEN 'Satisfactory'
                ELSE 'Probation'
            END;
        v_load :=
            CASE
                WHEN v_enrollment_count <= 1 THEN 'Under-enrolled'
                WHEN v_enrollment_count <= 3 THEN 'Normal Load'
                ELSE 'Full Load'
            END;
        CASE v_performance
            WHEN 'Summa Cum Laude' THEN v_summa := v_summa + 1;
            WHEN 'Magna Cum Laude' THEN v_magna := v_magna + 1;
            WHEN 'Cum Laude' THEN v_cum_laude := v_cum_laude + 1;
            WHEN 'Satisfactory' THEN v_satisfactory := v_satisfactory + 1;
            WHEN 'Probation' THEN v_probation := v_probation + 1;
        END CASE;
        v_students_printed := v_students_printed + 1;
        DBMS_OUTPUT.PUT_LINE( v_student_id || ' | ' || v_first_name || ' ' || v_last_name || ' | GPA: ' || v_gpa ||
            ' | Enrollments: ' || v_enrollment_count ||  ' | ' || v_performance ||' | ' || v_load);

    END LOOP;
    DBMS_OUTPUT.PUT_LINE('------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Students Printed: ' || v_students_printed);
    DBMS_OUTPUT.PUT_LINE( 'Summa Cum Laude: ' || v_summa );
    DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_magna);
    DBMS_OUTPUT.PUT_LINE('Cum Laude: ' || v_cum_laude);
    DBMS_OUTPUT.PUT_LINE('Satisfactory: ' || v_satisfactory);
    DBMS_OUTPUT.PUT_LINE('Probation: ' || v_probation);
END;
/



--TASK F1: This block creates a complete profile for employee 5,
-- including service, pay grade, raise recommendation and colleagues.
DECLARE
    v_employee employees%ROWTYPE;
    v_years_service NUMBER;
    v_service_status VARCHAR2(30);
    v_pay_grade NUMBER;
    v_proposed_salary NUMBER;
    v_colleague_count NUMBER := 0;
    v_higher_paid_count NUMBER := 0;
    v_highest_salary NUMBER := 0;
    v_highest_name VARCHAR2(100);

BEGIN
    SELECT *
    INTO v_employee
    FROM employees
    WHERE employee_id = 5;
    v_years_service := TRUNC( MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12);
    IF v_years_service < 2 THEN
        v_service_status := 'Probationary';
    ELSIF v_years_service <= 5 THEN
        v_service_status := 'Confirmed';
    ELSE
        v_service_status := 'Senior Staff';
    END IF;
    v_pay_grade :=
        CASE
            WHEN v_employee.salary < 60000 THEN 1
            WHEN v_employee.salary < 70000 THEN 2
            WHEN v_employee.salary < 80000 THEN 3
            WHEN v_employee.salary < 90000 THEN 4
            ELSE 5
        END;
    IF v_years_service > 3
       AND v_employee.salary < 85000 THEN

        v_proposed_salary := v_employee.salary * 1.10;

        DBMS_OUTPUT.PUT_LINE('Raise recommended');
        DBMS_OUTPUT.PUT_LINE(
            'Proposed Salary: RWF ' ||
            TO_CHAR(v_proposed_salary, 'FM999,999'));
    ELSE
        v_proposed_salary := v_employee.salary;
        DBMS_OUTPUT.PUT_LINE('No raise due');
    END IF;
    FOR v_colleague IN (
        SELECT first_name, last_name, salary
        FROM employees
        WHERE department = v_employee.department
          AND employee_id <> v_employee.employee_id
    ) LOOP

        v_colleague_count := v_colleague_count + 1;

        IF v_colleague.salary > v_highest_salary THEN
            v_highest_salary := v_colleague.salary;
            v_highest_name :=
                v_colleague.first_name || ' ' ||
                v_colleague.last_name;
        END IF;

        IF v_colleague.salary > v_employee.salary THEN
            v_higher_paid_count := v_higher_paid_count + 1;
        END IF;
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('==========================================');
    DBMS_OUTPUT.PUT_LINE('EMPLOYEE PROFILE');
    DBMS_OUTPUT.PUT_LINE('==========================================');

    DBMS_OUTPUT.PUT_LINE('Name: ' || v_employee.first_name || ' ' || v_employee.last_name );
    DBMS_OUTPUT.PUT_LINE('Employee ID: ' || v_employee.employee_id );
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_employee.department );
    DBMS_OUTPUT.PUT_LINE( 'Job Title: ' || v_employee.job_title );

    DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(v_employee.hire_date, 'DD-MON-RR') );
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_employee.salary, 'FM999,999'));
    DBMS_OUTPUT.PUT_LINE('Years of Service: ' || v_years_service );

    DBMS_OUTPUT.PUT_LINE( 'Service Status: ' || v_service_status );
    DBMS_OUTPUT.PUT_LINE( 'Pay Grade: ' || v_pay_grade );
    DBMS_OUTPUT.PUT_LINE('Colleagues: ' || v_colleague_count );
    DBMS_OUTPUT.PUT_LINE('Highest-Paid Colleague: ' || NVL(v_highest_name, 'None') || ' - RWF ' || TO_CHAR(v_highest_salary, 'FM999,999'));
   DBMS_OUTPUT.PUT_LINE( 'Colleagues Earning More: ' || v_higher_paid_count);
 DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/


--TASK G1: This query summarizes Computer Science salaries
-- to compare with the results calculated in E2.
SELECT
    COUNT(*) AS total_employees,
    SUM(salary) AS total_salary_bill,
    ROUND(AVG(salary), 2) AS average_salary,
    SUM(
        CASE
            WHEN salary > 75000 THEN 1
            ELSE 0
        END ) AS high_earners,
    SUM(
        CASE
            WHEN salary < 65000 THEN 1
            ELSE 0
        END  ) AS low_earners,

    MAX(salary) AS highest_salary
FROM employees
WHERE department = 'Computer Science';