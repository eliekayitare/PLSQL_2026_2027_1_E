// A1
SELECT
    d.department_name,
    d.location,
    COUNT(e.employee_id) AS employee_count,
    NVL(SUM(e.salary), 0) AS total_salary,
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
ORDER BY total_salary DESC;




//A2
SELECT
    d.department_name,
    d.budget,
    SUM(e.salary) AS total_salary,
    SUM(e.salary) - d.budget AS over_budget
FROM departments d
JOIN employees e
    ON e.department = d.department_name
GROUP BY
    d.department_name,
    d.budget
HAVING SUM(e.salary) > d.budget
ORDER BY over_budget DESC;

//B1
DECLARE
    v_course VARCHAR2(100) := 'Database Management Systems';
    v_credits NUMBER(1) := 4;
    v_semester_start DATE := DATE '2024-09-01';
    v_heavy_course BOOLEAN;
BEGIN
    v_heavy_course := v_credits >= 3;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE(
        'Semester Start: ' || TO_CHAR(v_semester_start, 'DD-MON-YY')
    );

    IF v_heavy_course THEN
        DBMS_OUTPUT.PUT_LINE('Heavy Course: TRUE');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Heavy Course: FALSE');
    END IF;
END;
/





//B2
DECLARE
    v_course_name courses.course_name%TYPE;
    v_instructor courses.instructor%TYPE;
    v_credits courses.credits%TYPE;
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






//B3
DECLARE
    v_employee employees%ROWTYPE;
    v_years NUMBER;
BEGIN
    SELECT *
    INTO v_employee
    FROM employees
    WHERE employee_id = 22;

    v_years := TRUNC(
        MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12
    );

    DBMS_OUTPUT.PUT_LINE(
        'Name: ' || v_employee.first_name || ' ' || v_employee.last_name
    );
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_employee.department);
    DBMS_OUTPUT.PUT_LINE('Salary: ' || v_employee.salary);
    DBMS_OUTPUT.PUT_LINE(
        'Hire Year: ' || EXTRACT(YEAR FROM v_employee.hire_date)
    );
    DBMS_OUTPUT.PUT_LINE('Years Worked: ' || v_years);
END;
/




//C1
DECLARE
    v_salary employees.salary%TYPE;
    v_commission employees.commission_pct%TYPE;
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
        DBMS_OUTPUT.PUT_LINE(
            'Senior employee, consider adding a commission incentive'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Standard employee profile');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Total potential earnings: ' ||
        (v_salary + (v_salary * NVL(v_commission, 0)))
    );
END;
/






//C2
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
    DBMS_OUTPUT.PUT_LINE('Availability: ' || v_status);
END;
/






//C3
DECLARE
    v_date_of_birth students.date_of_birth%TYPE;
    v_enrollment_date students.enrollment_date%TYPE;
    v_age NUMBER;
BEGIN
    SELECT date_of_birth, enrollment_date
    INTO v_date_of_birth, v_enrollment_date
    FROM students
    WHERE student_id = 1020;

    v_age := TRUNC(
        MONTHS_BETWEEN(SYSDATE, v_date_of_birth) / 12
    );

    DBMS_OUTPUT.PUT_LINE('Age: ' || v_age);

    IF v_age < 18 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Minor student, parental consent required'
        );
    ELSIF v_age <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Traditional student age');
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Mature student, eligible for the evening program'
        );
    END IF;

    IF EXTRACT(YEAR FROM v_enrollment_date) = 2023 THEN
        DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Joined in ' || EXTRACT(YEAR FROM v_enrollment_date)
        );
    END IF;
END;
/






//D1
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

    DBMS_OUTPUT.PUT_LINE('Score: ' || v_score);
    DBMS_OUTPUT.PUT_LINE('Stored Grade: ' || v_stored_grade);
    DBMS_OUTPUT.PUT_LINE('Computed Grade: ' || v_computed_grade);

    IF v_stored_grade = v_computed_grade THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Grade match: NO (stored ' || v_stored_grade ||
            ', computed ' || v_computed_grade || ')'
        );
    END IF;
END;
/




//D2
DECLARE
    v_department departments.department_name%TYPE;
    v_budget departments.budget%TYPE;
    v_building_code VARCHAR2(50);
    v_budget_status VARCHAR2(50);
BEGIN
    SELECT department_name, budget
    INTO v_department, v_budget
    FROM departments
    WHERE department_name = 'Computer Science';

    v_building_code :=
        CASE v_department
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

    DBMS_OUTPUT.PUT_LINE('Department: ' || v_department);
    DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_building_code);
    DBMS_OUTPUT.PUT_LINE('Budget: ' || v_budget);
    DBMS_OUTPUT.PUT_LINE('Budget Status: ' || v_budget_status);
END;
/




//D3
DECLARE
    v_first_name employees.first_name%TYPE;
    v_last_name employees.last_name%TYPE;
    v_job_title employees.job_title%TYPE;
    v_salary employees.salary%TYPE;
    v_rank NUMBER;
    v_rank_title VARCHAR2(50);
BEGIN
    SELECT first_name, last_name, job_title, salary
    INTO v_first_name, v_last_name, v_job_title, v_salary
    FROM employees
    WHERE employee_id = 14;

    CASE
        WHEN v_job_title = 'Full Professor' THEN
            v_rank := 1;
            v_rank_title := 'Senior Academic';
        WHEN v_job_title = 'Associate Professor' THEN
            v_rank := 2;
            v_rank_title := 'Mid Academic';
        WHEN v_job_title = 'Assistant Professor' THEN
            v_rank := 3;
            v_rank_title := 'Junior Academic';
        WHEN v_job_title LIKE '%Developer%'
          OR v_job_title LIKE '%Engineer%' THEN
            v_rank := 4;
            v_rank_title := 'Technical Staff';
        WHEN v_job_title LIKE '%Admin%'
          OR v_job_title LIKE '%Coordinator%' THEN
            v_rank := 5;
            v_rank_title := 'Administrative Staff';
        ELSE
            v_rank := 6;
            v_rank_title := 'General Staff';
    END CASE;

    DBMS_OUTPUT.PUT_LINE(
        'Employee: ' || v_first_name || ' ' || v_last_name
    );
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_job_title);
    DBMS_OUTPUT.PUT_LINE('Rank Number: ' || v_rank);
    DBMS_OUTPUT.PUT_LINE('Rank Title: ' || v_rank_title);
    DBMS_OUTPUT.PUT_LINE('Salary: ' || v_salary);

    IF v_rank <= 2 AND v_salary < 100000 THEN
        DBMS_OUTPUT.PUT_LINE('Promotion eligible');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
    END IF;
END;
/





--E1
DECLARE
    v_course_id courses.course_id%TYPE := 101;
    v_course_name courses.course_name%TYPE;
    v_credits courses.credits%TYPE;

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
        v_total_tuition := v_total_tuition +
                           (v_credits * v_tuition_per_credit);

        DBMS_OUTPUT.PUT_LINE(
            'Added: ' || v_course_name ||
            ' (' || v_credits || ')' ||
            ' | Total: ' || v_total_credits ||
            ' credits | RWF ' ||
            TO_CHAR(v_total_tuition, '999,999,999')
        );

        EXIT WHEN v_total_credits >= 15;

        v_course_id := v_course_id + 1;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        'Final Total: ' || v_total_credits || ' credits'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Total Tuition: RWF ' ||
        TO_CHAR(v_total_tuition, '999,999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Average Cost per Credit: RWF ' ||
        TO_CHAR(
            v_total_tuition / v_total_credits,
            '999,999,999'
        )
    );
END;
/





--E2
DECLARE
    CURSOR c_employees IS
        SELECT employee_id, first_name, last_name, salary
        FROM employees
        WHERE department = 'Computer Science'
        ORDER BY employee_id;

    v_employee c_employees%ROWTYPE;

    v_total_employees NUMBER := 0;
    v_total_salary NUMBER := 0;
    v_high_earners NUMBER := 0;
    v_low_earners NUMBER := 0;

    v_highest_salary NUMBER := 0;
    v_highest_name VARCHAR2(100);
BEGIN
    OPEN c_employees;

    FETCH c_employees INTO v_employee;

    WHILE c_employees%FOUND LOOP

        v_total_employees := v_total_employees + 1;
        v_total_salary := v_total_salary + v_employee.salary;

        IF v_employee.salary > 75000 THEN
            v_high_earners := v_high_earners + 1;
        END IF;

        IF v_employee.salary < 65000 THEN
            v_low_earners := v_low_earners + 1;
        END IF;

        IF v_employee.salary > v_highest_salary THEN
            v_highest_salary := v_employee.salary;
            v_highest_name :=
                v_employee.first_name || ' ' ||
                v_employee.last_name;
        END IF;

        FETCH c_employees INTO v_employee;

    END LOOP;

    CLOSE c_employees;

    DBMS_OUTPUT.PUT_LINE(
        'Computer Science Salary Report'
    );
    DBMS_OUTPUT.PUT_LINE(
        '--------------------------------'
    );
    DBMS_OUTPUT.PUT_LINE(
        'Total Employees: ' || v_total_employees
    );
    DBMS_OUTPUT.PUT_LINE(
        'Total Salary Bill: RWF ' ||
        TO_CHAR(v_total_salary, 'FM999,999,999')
    );
    DBMS_OUTPUT.PUT_LINE(
        'Average Salary: RWF ' ||
        TO_CHAR(
            v_total_salary / v_total_employees,
            'FM999,999.00'
        )
    );
    DBMS_OUTPUT.PUT_LINE(
        'High Earners (>75,000): ' || v_high_earners
    );
    DBMS_OUTPUT.PUT_LINE(
        'Low Earners (<65,000): ' || v_low_earners
    );
    DBMS_OUTPUT.PUT_LINE(
        'Highest Paid Employee: ' ||
        v_highest_name || ' - RWF ' ||
        TO_CHAR(v_highest_salary, 'FM999,999')
    );
END;
/





--E3
DECLARE
    v_student_name students.first_name%TYPE;
    v_gpa students.gpa%TYPE;
    v_enrollment_count NUMBER;

    v_performance VARCHAR2(30);
    v_course_load VARCHAR2(30);

    v_students_printed NUMBER := 0;
    v_summa NUMBER := 0;
    v_magna NUMBER := 0;
    v_cum_laude NUMBER := 0;
    v_satisfactory NUMBER := 0;
    v_probation NUMBER := 0;
BEGIN
    FOR v_id IN 1001..1010 LOOP

        SELECT first_name || ' ' || last_name, gpa
        INTO v_student_name, v_gpa
        FROM students
        WHERE student_id = v_id;

        SELECT COUNT(*)
        INTO v_enrollment_count
        FROM enrollments
        WHERE student_id = v_id;

        CASE
            WHEN v_gpa >= 3.9 THEN
                v_performance := 'Summa Cum Laude';
                v_summa := v_summa + 1;

            WHEN v_gpa >= 3.7 THEN
                v_performance := 'Magna Cum Laude';
                v_magna := v_magna + 1;

            WHEN v_gpa >= 3.5 THEN
                v_performance := 'Cum Laude';
                v_cum_laude := v_cum_laude + 1;

            WHEN v_gpa >= 3.0 THEN
                v_performance := 'Satisfactory';
                v_satisfactory := v_satisfactory + 1;

            ELSE
                v_performance := 'Probation';
                v_probation := v_probation + 1;
        END CASE;

        CASE
            WHEN v_enrollment_count <= 1 THEN
                v_course_load := 'Under-enrolled';

            WHEN v_enrollment_count <= 3 THEN
                v_course_load := 'Normal Load';

            ELSE
                v_course_load := 'Full Load';
        END CASE;

        DBMS_OUTPUT.PUT_LINE(
            v_id || ' | ' ||
            v_student_name || ' | GPA: ' ||
            v_gpa || ' | Courses: ' ||
            v_enrollment_count || ' | ' ||
            v_performance || ' | ' ||
            v_course_load
        );

        v_students_printed := v_students_printed + 1;

    END LOOP;

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE(
        'Students Printed: ' || v_students_printed
    );

    DBMS_OUTPUT.PUT_LINE(
        'Summa Cum Laude: ' || v_summa
    );

    DBMS_OUTPUT.PUT_LINE(
        'Magna Cum Laude: ' || v_magna
    );

    DBMS_OUTPUT.PUT_LINE(
        'Cum Laude: ' || v_cum_laude
    );

    DBMS_OUTPUT.PUT_LINE(
        'Satisfactory: ' || v_satisfactory
    );

    DBMS_OUTPUT.PUT_LINE(
        'Probation: ' || v_probation
    );
END;
/





--F1

DECLARE
    v_employee employees%ROWTYPE;

    v_years_service NUMBER;
    v_pay_grade NUMBER;

    v_colleagues NUMBER := 0;
    v_highest_colleague_salary NUMBER := 0;
    v_higher_than_tom NUMBER := 0;

    v_proposed_salary NUMBER;
BEGIN

    /* Step 1: Fetch employee using %ROWTYPE */

    SELECT *
    INTO v_employee
    FROM employees
    WHERE employee_id = 5;

    v_years_service :=
        TRUNC(
            MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12
        );

    IF v_years_service < 2 THEN
        DBMS_OUTPUT.PUT_LINE('Status: Probationary');

    ELSIF v_years_service <= 5 THEN
        DBMS_OUTPUT.PUT_LINE('Status: Confirmed');

    ELSE
        DBMS_OUTPUT.PUT_LINE('Status: Senior Staff');
    END IF;


    /* Step 2: Determine Pay Grade */

    CASE
        WHEN v_employee.salary < 50000 THEN
            v_pay_grade := 1;

        WHEN v_employee.salary < 65000 THEN
            v_pay_grade := 2;

        WHEN v_employee.salary < 80000 THEN
            v_pay_grade := 3;

        WHEN v_employee.salary < 100000 THEN
            v_pay_grade := 4;

        ELSE
            v_pay_grade := 5;
    END CASE;

    DBMS_OUTPUT.PUT_LINE(
        'Pay Grade: ' || v_pay_grade
    );


    /* Raise eligibility */

    IF v_years_service > 3
       AND v_employee.salary < 85000 THEN

        v_proposed_salary := v_employee.salary * 1.10;

        DBMS_OUTPUT.PUT_LINE(
            'Raise recommended'
        );

        DBMS_OUTPUT.PUT_LINE(
            'Proposed Salary: RWF ' ||
            TO_CHAR(v_proposed_salary, 'FM999,999')
        );

    ELSE

        DBMS_OUTPUT.PUT_LINE(
            'No raise due'
        );

    END IF;


    /* Step 3: Analyze colleagues in Tom's department */

    FOR colleague IN (
        SELECT employee_id, first_name, last_name, salary
        FROM employees
        WHERE department = v_employee.department
          AND employee_id <> v_employee.employee_id
    )
    LOOP

        v_colleagues := v_colleagues + 1;

        IF colleague.salary > v_highest_colleague_salary THEN
            v_highest_colleague_salary := colleague.salary;
        END IF;

        IF colleague.salary > v_employee.salary THEN
            v_higher_than_tom := v_higher_than_tom + 1;
        END IF;

    END LOOP;


    /* Step 4: Final Report */

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE(
        'Employee Career Progression Report'
    );
    DBMS_OUTPUT.PUT_LINE(
        '-----------------------------------'
    );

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
        TO_CHAR(v_employee.salary, 'FM999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Years of Service: ' || v_years_service
    );

    DBMS_OUTPUT.PUT_LINE(
        'Pay Grade: ' || v_pay_grade
    );

    DBMS_OUTPUT.PUT_LINE(
        'Colleagues: ' || v_colleagues
    );

    DBMS_OUTPUT.PUT_LINE(
        'Highest Colleague Salary: RWF ' ||
        TO_CHAR(
            v_highest_colleague_salary,
            'FM999,999'
        )
    );

    DBMS_OUTPUT.PUT_LINE(
        'Colleagues Earning More: ' ||
        v_higher_than_tom
    );

END;
/






--G

SELECT
    COUNT(*) AS total_employees,

    SUM(salary) AS total_salary_bill,

    ROUND(AVG(salary), 2) AS average_salary,

    SUM(
        CASE
            WHEN salary > 75000 THEN 1
            ELSE 0
        END
    ) AS high_earners,

    SUM(
        CASE
            WHEN salary < 65000 THEN 1
            ELSE 0
        END
    ) AS low_earners,

    MAX(
        first_name || ' ' || last_name
    ) KEEP (
        DENSE_RANK FIRST ORDER BY salary DESC
    ) AS highest_paid_employee,

    MAX(salary) AS highest_salary

FROM employees

WHERE department = 'Computer Science';