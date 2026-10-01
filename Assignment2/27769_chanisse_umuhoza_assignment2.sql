Section A: SQL Recap



 TASK A1(a): Department Summary
 Student: Umuhoza Chanisse | ID: 27769


 This query displays every department, including departments
 that do not have any employees.
 The LEFT JOIN keeps all departments in the result.
 COUNT, SUM, and AVG are used to calculate employee statistics.
 NVL changes NULL salary results to 0 for departments without employees.
 The correlated subquery counts the courses offered by each department.
 The results are ordered by total salary bill from highest to lowest.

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





 TASK A1(b): Departments Over Budget
 Student: Umuhoza Chanisse | ID: 27769

 This query calculates the total salary bill for each department.
 GROUP BY groups employees according to their department.
 HAVING keeps only departments where the total salary bill is
 greater than the department's budget.

SELECT d.department_name,
       d.budget,
       SUM(e.salary) AS total_salary_bill,
       SUM(e.salary) - d.budget AS amount_over_budget
FROM departments d
JOIN employees e
     ON e.department = d.department_name
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget;





Section B: Variables, %TYPE, %ROWTYPE and DBMS_OUTPUT



 TASK B1: Variables and DBMS_OUTPUT
 Student: Umuhoza Chanisse | ID: 27769


 The course_name variable stores the name of a course.
 The credits variable stores the number of course credits.
 The semester_start variable stores the semester start date.
 The heavy_course variable is TRUE when credits are 3 or more.
 DBMS_OUTPUT cannot print BOOLEAN directly, so it is converted
 to TRUE or FALSE text before being displayed.

DECLARE
    v_course_name    VARCHAR2(100) := 'Database Management Systems';
    v_credits        NUMBER(1) := 4;
    v_semester_start DATE := DATE '2024-09-01';
    v_heavy_course   BOOLEAN;
BEGIN
    IF v_credits >= 3 THEN
        v_heavy_course := TRUE;
    ELSE
        v_heavy_course := FALSE;
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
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





 TASK B2: SELECT INTO and %TYPE
 Student: Umuhoza Chanisse | ID: 27769


 The variables use %TYPE so their data types match
 the corresponding columns in the COURSES table.
 SELECT INTO fetches the details of course_id 110
 into the declared variables.
 If the maximum number of students is 25 or fewer,
 the block prints a limited-seats message.

DECLARE
    v_course_name  courses.course_name%TYPE;
    v_instructor   courses.instructor%TYPE;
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
    DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max_students);

    IF v_max_students <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Limited seats available!');
    END IF;
END;
/




 TASK B3: %ROWTYPE and Years of Service
 Student: Umuhoza Chanisse | ID: 27769


 The employee record variable uses %ROWTYPE, so it can
 store the complete row from the EMPLOYEES table.
 SELECT INTO fetches employee_id 22 into the record.
 EXTRACT gets the hire year from the hire date.
 MONTHS_BETWEEN is used to calculate the number of
 complete years Amy has worked at the university.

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
        'Full Name: ' || v_employee.first_name || ' ' || v_employee.last_name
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
        'Complete Years of Service: ' || v_years
    );
END;
/




Section C: IF / ELSIF / ELSE Conditions 





 TASK C1: Employee Commission Checker
 Student: Umuhoza Chanisse | ID: 27769


 This block fetches employee_id 1 from the EMPLOYEES table.
 The IF/ELSIF/ELSE statements classify the employee
 according to salary and commission.
 NVL is used so that a NULL commission is treated as 0
 when calculating total potential earnings.

DECLARE
    v_employee employees%ROWTYPE;
    v_total_earnings NUMBER;
BEGIN
    SELECT *
    INTO v_employee
    FROM employees
    WHERE employee_id = 1;

    IF v_employee.commission_pct IS NOT NULL
       AND v_employee.salary > 80000 THEN

        DBMS_OUTPUT.PUT_LINE(
            'High-value manager with commission'
        );

    ELSIF v_employee.commission_pct IS NOT NULL
          AND v_employee.salary <= 80000 THEN

        DBMS_OUTPUT.PUT_LINE(
            'Manager with commission, standard tier'
        );

    ELSIF v_employee.commission_pct IS NULL
          AND v_employee.salary > 90000 THEN

        DBMS_OUTPUT.PUT_LINE(
            'Senior employee, consider adding a commission incentive'
        );

    ELSE

        DBMS_OUTPUT.PUT_LINE(
            'Standard employee profile'
        );

    END IF;

    v_total_earnings :=
        v_employee.salary
        + (v_employee.salary * NVL(v_employee.commission_pct, 0));

    DBMS_OUTPUT.PUT_LINE(
        'Total Potential Earnings: RWF '
        || TO_CHAR(v_total_earnings, '999,999.00')
    );
END;
/




 TASK C2: Course Availability Check
 Student: Umuhoza Chanisse | ID: 27769


 This block fetches the details of course_id 103.
 COUNT(*) is used to find the number of students enrolled
 in the course.
 IF/ELSIF/ELSE is used to determine the availability status
 based on the current enrollment and maximum capacity.

DECLARE
    v_course_name        courses.course_name%TYPE;
    v_max_students       courses.max_students%TYPE;
    v_current_enrollment NUMBER;
BEGIN
    SELECT course_name,
           max_students
    INTO v_course_name,
         v_max_students
    FROM courses
    WHERE course_id = 103;

    SELECT COUNT(*)
    INTO v_current_enrollment
    FROM enrollments
    WHERE course_id = 103;

    DBMS_OUTPUT.PUT_LINE(
        'Course: ' || v_course_name
    );

    DBMS_OUTPUT.PUT_LINE(
        'Maximum Capacity: ' || v_max_students
    );

    DBMS_OUTPUT.PUT_LINE(
        'Current Enrollment: ' || v_current_enrollment
    );

    IF v_current_enrollment < v_max_students * 0.5 THEN

        DBMS_OUTPUT.PUT_LINE(
            'Availability Status: Open, plenty of seats available'
        );

    ELSIF v_current_enrollment <= v_max_students * 0.8 THEN

        DBMS_OUTPUT.PUT_LINE(
            'Availability Status: Filling up, limited seats'
        );

    ELSIF v_current_enrollment < v_max_students THEN

        DBMS_OUTPUT.PUT_LINE(
            'Availability Status: Almost full, enroll soon'
        );

    ELSE

        DBMS_OUTPUT.PUT_LINE(
            'Availability Status: FULL, enrollment closed'
        );

    END IF;
END;
/




 TASK C3: Student Age Check
 Student: Umuhoza Chanisse | ID: 27769

 This block fetches student_id 1020 from the STUDENTS table.
 TRUNC(MONTHS_BETWEEN(SYSDATE, date_of_birth) / 12)
 calculates the student's age in complete years.
 IF/ELSIF/ELSE is used to classify the student by age.
 A separate IF checks whether the enrollment year is 2023.

DECLARE
    v_student students%ROWTYPE;
    v_age     NUMBER;
    v_year    NUMBER;
BEGIN
    SELECT *
    INTO v_student
    FROM students
    WHERE student_id = 1020;

    v_age := TRUNC(
        MONTHS_BETWEEN(SYSDATE, v_student.date_of_birth) / 12
    );

    v_year := EXTRACT(YEAR FROM v_student.enrollment_date);

    DBMS_OUTPUT.PUT_LINE(
        'Student: ' || v_student.first_name || ' ' || v_student.last_name
    );

    DBMS_OUTPUT.PUT_LINE(
        'Age: ' || v_age
    );

    IF v_age < 18 THEN

        DBMS_OUTPUT.PUT_LINE(
            'Minor student, parental consent required'
        );

    ELSIF v_age BETWEEN 18 AND 25 THEN

        DBMS_OUTPUT.PUT_LINE(
            'Traditional student age'
        );

    ELSE

        DBMS_OUTPUT.PUT_LINE(
            'Mature student, eligible for the evening program'
        );

    END IF;

    IF v_year = 2023 THEN

        DBMS_OUTPUT.PUT_LINE(
            'First-year cohort (2023)'
        );

    ELSE

        DBMS_OUTPUT.PUT_LINE(
            'Joined in ' || v_year
        );

    END IF;
END;
/




Section D: CASE Statements and Expressions 




 TASK D1: Score to Grade Conversion
 Student: Umuhoza Chanisse | ID: 27769

 This block fetches the score and stored grade
 for enrollment_id 5.
 A searched CASE statement converts the score
 into the appropriate letter grade.
 The computed grade is then compared with the
 grade stored in the ENROLLMENTS table.

DECLARE
    v_score         enrollments.score%TYPE;
    v_stored_grade  enrollments.grade%TYPE;
    v_computed_grade VARCHAR2(20);
BEGIN
    SELECT score,
           grade
    INTO v_score,
         v_stored_grade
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

    IF v_computed_grade = v_stored_grade THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Grade match: NO (stored '
            || v_stored_grade
            || ', computed '
            || v_computed_grade
            || ')'
        );
    END IF;
END;
/




 TASK D2: Department Building Codes
 Student: Umuhoza Chanisse | ID: 27769

 This block fetches the Computer Science department
 from the DEPARTMENTS table.
 A simple CASE assigns the building code based on
 the department name.
 A CASE expression determines the budget status
 according to the department's budget.

DECLARE
    v_department_name departments.department_name%TYPE;
    v_location        departments.location%TYPE;
    v_budget          departments.budget%TYPE;
    v_building_code   VARCHAR2(50);
BEGIN
    SELECT department_name,
           location,
           budget
    INTO v_department_name,
         v_location,
         v_budget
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
        'Budget Status: ' ||
        CASE
            WHEN v_budget > 600000 THEN 'Well Funded'
            WHEN v_budget BETWEEN 400000 AND 600000 THEN 'Adequately Funded'
            ELSE 'Underfunded'
        END
    );
END;
/




 TASK D3: Job Title Rank
 Student: Umuhoza Chanisse | ID: 27769


 This block fetches employee_id 14 from the EMPLOYEES table.
 A searched CASE assigns a rank number and rank title
 based on the employee's job title.
 An IF statement checks whether the employee is eligible
 for promotion based on rank and salary.

DECLARE
    v_employee employees%ROWTYPE;
    v_rank_number NUMBER;
    v_rank_title  VARCHAR2(50);
BEGIN
    SELECT *
    INTO v_employee
    FROM employees
    WHERE employee_id = 14;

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

    DBMS_OUTPUT.PUT_LINE(
        'Employee: ' || v_employee.first_name || ' ' || v_employee.last_name
    );

    DBMS_OUTPUT.PUT_LINE(
        'Job Title: ' || v_employee.job_title
    );

    DBMS_OUTPUT.PUT_LINE(
        'Rank Number: ' || v_rank_number
    );

    DBMS_OUTPUT.PUT_LINE(
        'Rank Title: ' || v_rank_title
    );

    DBMS_OUTPUT.PUT_LINE(
        'Salary: RWF ' || TO_CHAR(v_employee.salary, '999,999')
    );

    IF v_rank_number <= 2
       AND v_employee.salary < 100000 THEN

        DBMS_OUTPUT.PUT_LINE('Promotion eligible');

    ELSE

        DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');

    END IF;
END;
/




Section E: Loops 






 TASK E1: Basic LOOP - Tuition Fee Calculator
 Student: Umuhoza Chanisse | ID: 27769


 This block calculates tuition at RWF 150,000 per credit.
 A basic LOOP fetches courses in course_id order starting
 from course_id 101.
 The loop adds each course's credits and tuition to the
 running totals.
 The loop stops when the total credits reach 15 or more.

DECLARE
    v_course_id        courses.course_id%TYPE := 101;
    v_course_name      courses.course_name%TYPE;
    v_credits          courses.credits%TYPE;
    v_total_credits    NUMBER := 0;
    v_total_tuition    NUMBER := 0;
    v_tuition_per_credit CONSTANT NUMBER := 150000;
BEGIN
    LOOP
        SELECT course_name,
               credits
        INTO v_course_name,
             v_credits
        FROM courses
        WHERE course_id = v_course_id;

        v_total_credits := v_total_credits + v_credits;

        v_total_tuition := v_total_tuition
                           + (v_credits * v_tuition_per_credit);

        DBMS_OUTPUT.PUT_LINE(
            'Added: ' || v_course_name
            || ' (' || v_credits || ')'
            || ' | Total: ' || v_total_credits || ' credits'
            || ' | RWF '
            || TO_CHAR(
                   v_credits * v_tuition_per_credit,
                   'FM999,999'
               )
        );

        EXIT WHEN v_total_credits >= 15;

        v_course_id := v_course_id + 1;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        '-------------------------------------------'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Final Total Credits: ' || v_total_credits
    );

    DBMS_OUTPUT.PUT_LINE(
        'Final Total Tuition: RWF '
        || TO_CHAR(v_total_tuition, 'FM9,999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Average Cost per Credit: RWF '
        || TO_CHAR(
               v_total_tuition / v_total_credits,
               'FM999,999'
           )
    );
END;
/




 TASK E2: WHILE Loop - Department Salary Report
 Student: Umuhoza Chanisse | ID: 27769

 This block uses an explicit cursor to retrieve every
 employee in the Computer Science department.
 A WHILE loop processes each employee one at a time.
 The loop calculates the total salary, counts high and
 low earners, and tracks the highest-paid employee.

DECLARE
    CURSOR c_cs_employees IS
        SELECT first_name,
               last_name,
               salary
        FROM employees
        WHERE department = 'Computer Science'
        ORDER BY employee_id;

    v_first_name      employees.first_name%TYPE;
    v_last_name       employees.last_name%TYPE;
    v_salary          employees.salary%TYPE;

    v_total_employees NUMBER := 0;
    v_total_salary    NUMBER := 0;
    v_high_earners    NUMBER := 0;
    v_low_earners     NUMBER := 0;

    v_highest_salary  NUMBER := 0;
    v_highest_name    VARCHAR2(100);
BEGIN
    OPEN c_cs_employees;

    FETCH c_cs_employees
    INTO v_first_name, v_last_name, v_salary;

    WHILE c_cs_employees%FOUND LOOP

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

        FETCH c_cs_employees
        INTO v_first_name, v_last_name, v_salary;

    END LOOP;

    CLOSE c_cs_employees;

    DBMS_OUTPUT.PUT_LINE(
        '===== Computer Science Salary Report ====='
    );

    DBMS_OUTPUT.PUT_LINE(
        'Total Employees: ' || v_total_employees
    );

    DBMS_OUTPUT.PUT_LINE(
        'Total Salary Bill: RWF '
        || TO_CHAR(v_total_salary, 'FM999,999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Average Salary: RWF '
        || TO_CHAR(
               v_total_salary / v_total_employees,
               'FM999,999.00'
           )
    );

    DBMS_OUTPUT.PUT_LINE(
        'High Earners (>75k): ' || v_high_earners
    );

    DBMS_OUTPUT.PUT_LINE(
        'Low Earners (<65k): ' || v_low_earners
    );

    DBMS_OUTPUT.PUT_LINE(
        'Highest Paid: '
        || v_highest_name
        || ' - RWF '
        || TO_CHAR(v_highest_salary, 'FM999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        '=========================================='
    );
END;
/




 TASK E3: FOR Loop - Academic Performance Table
 Student: Umuhoza Chanisse | ID: 27769

 This block uses a numeric FOR loop from 1001 to 1010
 as required by the assignment.
 The current database stores the corresponding students
 with IDs 1019 to 1028, so 18 is added to the loop ID
 to access the existing student records.
 For each student, the block fetches the name and GPA
 and counts the student's enrollments.
 CASE statements assign the performance and course-load labels.

DECLARE
    v_first_name       students.first_name%TYPE;
    v_last_name        students.last_name%TYPE;
    v_gpa              students.gpa%TYPE;
    v_enrollment_count NUMBER;

    v_performance      VARCHAR2(30);
    v_course_load      VARCHAR2(20);

    v_students_printed NUMBER := 0;

    v_summa            NUMBER := 0;
    v_magna            NUMBER := 0;
    v_cum_laude        NUMBER := 0;
    v_satisfactory     NUMBER := 0;
    v_probation        NUMBER := 0;

BEGIN
    DBMS_OUTPUT.PUT_LINE(
        '================ Academic Performance Table ================'
    );

    FOR v_id IN 1001..1010 LOOP

        SELECT first_name,
               last_name,
               gpa
        INTO v_first_name,
             v_last_name,
             v_gpa
        FROM students
        WHERE student_id = v_id + 18;

        SELECT COUNT(*)
        INTO v_enrollment_count
        FROM enrollments
        WHERE student_id = v_id + 18;

        v_performance :=
            CASE
                WHEN v_gpa >= 3.9 THEN
                    'Summa Cum Laude'
                WHEN v_gpa >= 3.7 THEN
                    'Magna Cum Laude'
                WHEN v_gpa >= 3.5 THEN
                    'Cum Laude'
                WHEN v_gpa >= 3.0 THEN
                    'Satisfactory'
                ELSE
                    'Probation'
            END;

        v_course_load :=
            CASE
                WHEN v_enrollment_count BETWEEN 0 AND 1 THEN
                    'Under-enrolled'
                WHEN v_enrollment_count BETWEEN 2 AND 3 THEN
                    'Normal Load'
                ELSE
                    'Full Load'
            END;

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

        v_students_printed := v_students_printed + 1;

        DBMS_OUTPUT.PUT_LINE(
            'ID:' || v_id
            || ' | ' || RPAD(
                   v_first_name || ' ' || v_last_name,
                   16
               )
            || ' | GPA:' || TO_CHAR(v_gpa, '0.0')
            || ' | ' || RPAD(v_performance, 17)
            || ' | ' || v_course_load
        );

    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        '------------------------------------------------------------'
    );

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

    DBMS_OUTPUT.PUT_LINE(
        '============================================================'
    );

END;
/




Section F: Combined Challenge
 TASK F1: Combined Challenge - Employee Profile Report
 Student: Umuhoza Chanisse | ID: 27769


 Pay Grade Ranges:
 Grade 1: Salary below RWF 60,000
 Grade 2: RWF 60,000 - 69,999
 Grade 3: RWF 70,000 - 79,999
 Grade 4: RWF 80,000 - 89,999
 Grade 5: Salary RWF 90,000 or above

 This block combines %ROWTYPE, MONTHS_BETWEEN,
 IF/ELSIF/ELSE, CASE, and a FOR loop.
 The employee record is fetched using %ROWTYPE.
 Years of service are calculated from the hire date.
 A FOR loop processes employees in Tom's department
 to calculate the department summary.

DECLARE
    -- Step 1: Employee profile
    v_employee employees%ROWTYPE;
    v_years_service NUMBER;
    v_service_status VARCHAR2(30);

    -- Step 2: Salary analysis
    v_pay_grade NUMBER;
    v_raise_status VARCHAR2(30);
    v_proposed_salary NUMBER;

    -- Step 3: Department summary
    v_colleagues NUMBER := 0;
    v_highest_salary NUMBER := 0;
    v_earning_more NUMBER := 0;

BEGIN

    SELECT *
    INTO v_employee
    FROM employees
    WHERE employee_id = 5;

    v_years_service :=
        MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12;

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

        v_raise_status := 'Raise recommended';
        v_proposed_salary := v_employee.salary * 1.10;

    ELSE

        v_raise_status := 'No raise due';
        v_proposed_salary := v_employee.salary;

    END IF;



    FOR v_colleague IN (
        SELECT employee_id,
               salary
        FROM employees
        WHERE department = v_employee.department
        ORDER BY employee_id
    )
    LOOP

        IF v_colleague.employee_id <> v_employee.employee_id THEN
            v_colleagues := v_colleagues + 1;

            IF v_colleague.salary > v_employee.salary THEN
                v_earning_more := v_earning_more + 1;
            END IF;
        END IF;

        IF v_colleague.salary > v_highest_salary THEN
            v_highest_salary := v_colleague.salary;
        END IF;

    END LOOP;



    DBMS_OUTPUT.PUT_LINE(
        '========================================'
    );

    DBMS_OUTPUT.PUT_LINE(
        'EMPLOYEE PROFILE REPORT'
    );

    DBMS_OUTPUT.PUT_LINE(
        'AUCA Staff Records System'
    );

    DBMS_OUTPUT.PUT_LINE(
        '========================================'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Employee: '
        || v_employee.first_name
        || ' '
        || v_employee.last_name
        || ' (ID: '
        || v_employee.employee_id
        || ')'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Department: ' || v_employee.department
    );

    DBMS_OUTPUT.PUT_LINE(
        'Job Title: ' || v_employee.job_title
    );

    DBMS_OUTPUT.PUT_LINE(
        'Hire Date: '
        || TO_CHAR(v_employee.hire_date, 'DD-MON-YY')
        || ' | Years of Service: '
        || TO_CHAR(v_years_service, 'FM0.0')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Service Status: ' || v_service_status
    );

    DBMS_OUTPUT.PUT_LINE(
        '----------------------------------------'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Salary: RWF '
        || TO_CHAR(v_employee.salary, 'FM999,999')
        || ' | Pay Grade: '
        || v_pay_grade
        || ' Raise Status: '
        || v_raise_status
    );

    DBMS_OUTPUT.PUT_LINE(
        'Proposed Salary: RWF '
        || TO_CHAR(v_proposed_salary, 'FM999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        '----------------------------------------'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Dept. Colleagues: ' || v_colleagues
    );

    DBMS_OUTPUT.PUT_LINE(
        'Dept. Highest Salary: RWF '
        || TO_CHAR(v_highest_salary, 'FM999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Colleagues Earning More: ' || v_earning_more
    );

    DBMS_OUTPUT.PUT_LINE(
        '========================================'
    );

END;
/




Section G: SQL




 TASK G1: Plain SQL - Computer Science Salary Report
 Student: Umuhoza Chanisse | ID: 27769


 This plain SQL query returns the same salary statistics
 calculated by the E2 WHILE loop.
 It calculates the total employees, total salary bill,
 average salary, high earners, low earners, and
 the highest-paid employee in Computer Science.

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

    MAX(salary) AS highest_salary,

    MAX(
        CASE
            WHEN salary = (
                SELECT MAX(salary)
                FROM employees
                WHERE department = 'Computer Science'
            )
            THEN first_name || ' ' || last_name
        END
    ) AS highest_paid_employee

FROM employees
WHERE department = 'Computer Science';



