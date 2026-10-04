--==========================================
--SECTION A:SQL Recap
--Student: IRADUKUNDA Pacifique 29752
--==========================================
--A1.(a) For every department in DEPARTMENTS, show the department name, location,
--number of employees, total salary bill, average salary (rounded to 2 decimal places) and the
--number of courses the department offers. Match EMPLOYEES.department and
--COURSES.department to DEPARTMENTS.department_name. Departments with no
--employees or no courses must still appear, showing 0. Use a LEFT JOIN for the employees
--and a correlated subquery for the course count, and order the result by total salary bill, highest first.

select d.department_name, d.location, count(e.employee_id) as total_employees,
nvl(sum(e.salary), 0) as total_salary_bill, round(avg(e.salary), 2) as average_salary,
(select count(*) from courses c where c.department = d.department_name) as 
number_of_courses from departments d left join employees e on e.department = d.department_name
group by d.department_name, d.location order by total_salary_bill desc;

--A1.(b) Using GROUP BY and HAVING, list only the departments whose total salary bill
--is greater than their budget, showing department name, budget, total salary bill and the amount
--over budget.

select d.department_name, d.budget, sum(e.salary) as total_salary_bill,
sum(e.salary) - d.budget as amount_over_budget from DEPARTMENTS d join employees e
on e.department = d.department_name group by department_name,d.budget having sum(e.salary)> d.budget;

--========================================================
--Section B: Variables, %TYPE, %ROWTYPE and DBMS_OUTPUT
--Student: IRADUKUNDA Pacifique ID: 29752
--========================================================

--B1.Write an anonymous block that declares and initializes the following variables, then
--prints all four values in a formatted way:
--• a VARCHAR2(100) variable holding the name of any course from the COURSES table;
--• a NUMBER(1) variable holding a number of credits between 1 and 5;
--• a DATE variable initialized to DATE '2024-09-01';
--• a BOOLEAN variable that is TRUE if the credits are 3 or more and FALSE otherwise.
--DBMS_OUTPUT cannot print a BOOLEAN directly, so convert it to text before printing.

SET SERVEROUTPUT ON;

declare
    v_course_name VARCHAR2(100) :='Data Structures';
    v_credits NUMBER(1) := 4;
    v_semester_start DATE := DATE '2024-09-01';
    v_heavy_course BOOLEAN;

begin
    -- Determine whether the course is a heavy course
    if v_credits >= 3 then
        v_heavy_course := TRUE;
   else
        v_heavy_course := FALSE;
    end if;

    -- Print the values
    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE(
        'Semester Start: ' || TO_CHAR(v_semester_start, 'DD-MON-YY')
    );

    -- BOOLEAN must be converted to text
    if v_heavy_course then
        DBMS_OUTPUT.PUT_LINE('Heavy Course: TRUE');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Heavy Course: FALSE');
   end if;
end;
/

--B2. Using SELECT INTO and variables declared with %TYPE, fetch the course name,
--instructor, credits and max_students of course_id 110 (Machine Learning) and print them. If the
--course has 25 or fewer seats (max_students), also print 'Limited seats available!'.

set serveroutput on;

declare
    v_course_name   courses.course_name%TYPE;
    v_instructor    courses.instructor%TYPE;
    v_credits       courses.credits%TYPE;
    v_max_students  courses.max_students%TYPE;

begin
    select course_name, instructor, credits, max_students
    into   v_course_name, v_instructor, v_credits, v_max_students
    from courses where course_id = 110;
    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max_students);

   if v_max_students <= 25 then
        DBMS_OUTPUT.PUT_LINE('Limited seats available!');
    end if;
end;
/

--B3. Declare a variable of type employees%ROWTYPE and fetch the full row for
--employee_id 22 (Amy, Full Professor) into it. Print her full name, department, salary and hire year
--(use EXTRACT(YEAR FROM hire_date)). Then calculate and print how many complete years
--she has worked at the university.

SET SERVEROUTPUT ON;

DECLARE
    v_employee employees%ROWTYPE;
    v_years_worked NUMBER;

begin
    select * INTO v_employee from employees where employee_id = 22;

   dbms_output.put_line('Full Name: ' || v_employee.first_name || ' ' || v_employee.last_name);

    dbms_output.put_line('Department: ' || v_employee.department);

    dbms_output.put_line('Salary: ' || v_employee.salary);

    dbms_output.put_line('Hire Year: ' ||EXTRACT(YEAR FROM v_employee.hire_date));
    -- Calculate complete years worked
    v_years_worked := trunc(MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12);

    dbms_output.put_line('Complete Years Worked: ' || v_years_worked);
end;
/
--========================================================
--Section C: IF / ELSIF / ELSE Conditions
--Student: IRADUKUNDA Pacifique ID: 29752
--========================================================

--C1. Employee Commission Checker Fetch employee_id 1 (John Manager). Using
--IF/ELSIF/ELSE, print exactly one of the  messages:

set serveroutput on;

declare
    v_employee_id employees.employee_id%TYPE;
    v_first_name employees.first_name%TYPE;
    v_last_name employees.last_name%TYPE;
    v_salary employees.salary%TYPE;
    v_commission employees.commission_pct%TYPE;
    v_total_earnings NUMBER;

begin
    select employee_id, first_name, last_name, salary, commission_pct
    into v_employee_id, v_first_name, v_last_name, v_salary, v_commission
    from employees where employee_id = 1;

    v_total_earnings := v_salary + (v_salary * NVL(v_commission, 0));

    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_first_name || ' ' || v_last_name );

    if v_commission IS NOT NULL AND v_salary > 80000 then
        DBMS_OUTPUT.PUT_LINE( 'High-value manager with commission' );
   elsif v_commission IS NOT NULL AND v_salary <= 80000 then
        DBMS_OUTPUT.PUT_LINE( 'Manager with commission, standard tier' );
    elsif v_commission IS NULL AND v_salary > 90000 then
        DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive' );
    else
        DBMS_OUTPUT.PUT_LINE('Standard employee profile' );
    end if;
    DBMS_OUTPUT.PUT_LINE( 'Total potential earnings: ' || v_total_earnings );
end;
/

--C2. Course Availability Check. Fetch course_id 103 (PL/SQL Programming) and count
--the students enrolled in it using the ENROLLMENTS table. Then use IF/ELSIF to decide its
--availability.

SET SERVEROUTPUT ON;

declare
    v_course_id courses.course_id%TYPE;
    v_course_name courses.course_name%TYPE;
    v_max_students courses.max_students%TYPE;
    v_enrolled NUMBER;

begin
    -- Fetch course information
    select course_id, course_name, max_students into v_course_id, v_course_name, v_max_students
   from courses where course_id = 103;

    -- Count enrolled students
    select COUNT(*) into v_enrolled from enrollments where course_id = 103;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Maximum Capacity: ' || v_max_students);
    DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);

   if v_enrolled < v_max_students * 0.5 then

        DBMS_OUTPUT.PUT_LINE('Open, plenty of seats available' );

    elsif v_enrolled <= v_max_students * 0.8 then

        DBMS_OUTPUT.PUT_LINE( 'Filling up, limited seats' );

    elsif v_enrolled < v_max_students then

        DBMS_OUTPUT.PUT_LINE('Almost full, enroll soon');

    else

        DBMS_OUTPUT.PUT_LINE('FULL, enrollment closed');

    end if;
end;
/

--C3. Student Age Check. Fetch student_id 1020 (Tom Clark) and calculate his age in whole
--years with TRUNC(MONTHS_BETWEEN(SYSDATE, date_of_birth) / 12)

SET SERVEROUTPUT ON;

DECLARE
    v_student_id students.student_id%TYPE;
    v_first_name students.first_name%TYPE;
    v_last_name students.last_name%TYPE;
    v_date_of_birth students.date_of_birth%TYPE;
    v_enrollment_date students.enrollment_date%TYPE;
    v_age NUMBER;
    v_year NUMBER;

BEGIN
    SELECT student_id, first_name,last_name, date_of_birth, enrollment_date
    INTO v_student_id, v_first_name, v_last_name,v_date_of_birth, v_enrollment_date
    FROM students
    WHERE student_id = 1020;

    -- Calculate age in complete years
    v_age :=
        TRUNC( MONTHS_BETWEEN(SYSDATE, v_date_of_birth) / 12);

    DBMS_OUTPUT.PUT_LINE('Student: ' || v_first_name || ' ' || v_last_name );

    DBMS_OUTPUT.PUT_LINE( 'Age: ' || v_age);

    -- Age classification
    IF v_age < 18 THEN
DBMS_OUTPUT.PUT_LINE( 'Minor student, parental consent required');

   elsif v_age <= 25 then
DBMS_OUTPUT.PUT_LINE( 'Traditional student age' );

    else
        DBMS_OUTPUT.PUT_LINE('Mature student, eligible for the evening program'  );

    end if;

    -- Check enrollment year separately
    v_year := EXTRACT(YEAR FROM v_enrollment_date);

    if v_year = 2023 then
DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)' );
   else
 DBMS_OUTPUT.PUT_LINE('Joined in ' || v_year );
    end if;
end;
/
--============================================
--Section D: CASE Statements and Expressions
--Student: IRADUKUNDA Pacifique 29752
--============================================

--D1.D1 (5 pts). Score to Grade Conversion. Fetch the score and stored grade of enrollment_id 5. Use
--a searched CASE statement to convert the score to a letter grade.

SET SERVEROUTPUT ON;

DECLARE
    v_score enrollments.score%TYPE;
    v_stored_grade enrollments.grade%TYPE;
    v_computed_grade VARCHAR2(20);

BEGIN
    SELECT score, grade INTO v_score, v_stored_grade
    FROM enrollments WHERE enrollment_id = 5;

    -- Convert score to a letter grade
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
    DBMS_OUTPUT.PUT_LINE('Stored Grade: ' || NVL(v_stored_grade, 'NULL'));
    DBMS_OUTPUT.PUT_LINE('Computed Grade: ' || v_computed_grade);
    IF NVL(v_stored_grade, 'Not yet graded') = v_computed_grade THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Grade match: NO (stored ' ||
            NVL(v_stored_grade, 'NULL') ||
            ', computed ' ||
            v_computed_grade || ')'
        );
    END IF;
END;
/

--D2. Department Building Codes. Fetch the Computer Science row from
--DEPARTMENTS

SET SERVEROUTPUT ON;
DECLARE
    v_department_name departments.department_name%TYPE;
    v_budget departments.budget%TYPE;
    v_building_code VARCHAR2(50);
    v_budget_status VARCHAR2(30);

BEGIN
    SELECT department_name, budget
    INTO v_department_name, v_budget
    FROM departments
    WHERE department_name = 'Computer Science'
      AND ROWNUM = 1;
    -- Simple CASE
    v_building_code :=
        CASE v_department_name
            WHEN 'Computer Science' THEN 'BLD-CS | ICT Wing'
            WHEN 'Mathematics' THEN 'BLD-MT | Science Wing'
            WHEN 'Business' THEN 'BLD-BS | Commerce Wing'
            WHEN 'Engineering' THEN 'BLD-EN | Technical Wing'
            WHEN 'Psychology' THEN 'BLD-PS | Humanities Wing'
            ELSE 'BLD-GN | General Wing'
        END;
    -- CASE expression for budget status
    v_budget_status :=
        CASE
            WHEN v_budget > 600000 THEN 'Well Funded'
            WHEN v_budget >= 400000 THEN 'Adequately Funded'
            ELSE 'Underfunded'
        END;
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_department_name);
    DBMS_OUTPUT.PUT_LINE('Building: ' || v_building_code);
    DBMS_OUTPUT.PUT_LINE('Budget: RWF ' || v_budget);
    DBMS_OUTPUT.PUT_LINE('Budget Status: ' || v_budget_status);
END;
/

--D3 (5 pts). Job Title Rank. Fetch employee_id 14 (Nina, Assistant Professor). Use a searched
--CASE on job_title to assign a rank number and rank title.

SET SERVEROUTPUT ON;
DECLARE
    v_employee_id employees.employee_id%TYPE;
    v_first_name employees.first_name%TYPE;
    v_last_name employees.last_name%TYPE;
    v_job_title employees.job_title%TYPE;
    v_salary employees.salary%TYPE;
    v_rank_number NUMBER;
    v_rank_title VARCHAR2(50);

BEGIN
    SELECT employee_id, first_name, last_name, job_title, salary
    INTO v_employee_id, v_first_name, v_last_name, v_job_title, v_salary
    FROM employees WHERE employee_id = 14;
    CASE
        WHEN v_job_title = 'Full Professor' THEN
            v_rank_number := 1;
            v_rank_title := 'Senior Academic';
        WHEN v_job_title = 'Associate Professor' THEN
            v_rank_number := 2;
            v_rank_title := 'Mid Academic';
        WHEN v_job_title = 'Assistant Professor' THEN
            v_rank_number := 3;
            v_rank_title := 'Junior Academic';
        WHEN v_job_title LIKE '%Developer%'
          OR v_job_title LIKE '%Engineer%' THEN
            v_rank_number := 4;
            v_rank_title := 'Technical Staff';
        WHEN v_job_title LIKE '%Admin%'
          OR v_job_title LIKE '%Coordinator%' THEN
            v_rank_number := 5;
            v_rank_title := 'Administrative Staff';
        ELSE
            v_rank_number := 6;
            v_rank_title := 'General Staff';
    END CASE;
    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_first_name || ' ' || v_last_name);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_job_title);
    DBMS_OUTPUT.PUT_LINE('Rank Number: ' || v_rank_number);
    DBMS_OUTPUT.PUT_LINE('Rank Title: ' || v_rank_title);
    DBMS_OUTPUT.PUT_LINE('Salary: ' || v_salary);
    IF v_rank_number <= 2 AND v_salary < 100000 THEN
        DBMS_OUTPUT.PUT_LINE('Promotion eligible');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
    END IF;
END;
/

--==========================================
--SECTION E:Loops
--Student: IRADUKUNDA Pacifique 29752
--==========================================

--E1 (8 pts). Basic LOOP: Tuition Fee Calculator. Assume tuition of RWF 150,000 per credit.
--Using a basic LOOP (LOOP ... EXIT WHEN ... END LOOP)

SET SERVEROUTPUT ON;

DECLARE
    v_course_id courses.course_id%TYPE := 101;
    v_course_name courses.course_name%TYPE;
    v_credits courses.credits%TYPE;
    v_total_credits NUMBER := 0;
    v_total_tuition NUMBER := 0;

BEGIN
    LOOP
     SELECT course_name, credits INTO v_course_name, v_credits FROM courses  WHERE course_id = v_course_id;

    v_total_credits := v_total_credits + v_credits;
    v_total_tuition := v_total_tuition + (v_credits * 150000);
 DBMS_OUTPUT.PUT_LINE(  'Added: ' || v_course_name || ' (' || v_credits || ')' || ' | Total: ' || v_total_credits || ' credits | RWF ' || v_total_tuition );

        EXIT WHEN v_total_credits >= 15;
     v_course_id := v_course_id + 1;
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE( 'Final Total Credits: ' || v_total_credits );

    DBMS_OUTPUT.PUT_LINE('Final Tuition: RWF ' || v_total_tuition);

    DBMS_OUTPUT.PUT_LINE('Average Cost per Credit: RWF ' || ROUND(v_total_tuition / v_total_credits, 2));
END;
/
--E2 (8 pts). WHILE Loop: Department Salary Report. Using a WHILE loop, process every
--employee in the Computer Science department (you may load them into a collection first, or use
--an explicit cursor and loop while rows are found).

SET SERVEROUTPUT ON;

DECLARE
    CURSOR emp_cursor IS
        SELECT first_name, last_name, salary
        FROM employees WHERE department = 'Computer Science'
        ORDER BY employee_id;

    v_first_name employees.first_name%TYPE;
    v_last_name employees.last_name%TYPE;
    v_salary employees.salary%TYPE;

    v_total_salary NUMBER := 0;
    v_employee_count NUMBER := 0;
    v_high_earners NUMBER := 0;
    v_low_earners NUMBER := 0;

    v_highest_salary NUMBER := 0;
    v_highest_name VARCHAR2(100);

BEGIN
    OPEN emp_cursor;

    FETCH emp_cursor
    INTO v_first_name, v_last_name, v_salary;
    WHILE emp_cursor%FOUND LOOP
        v_employee_count := v_employee_count + 1;
        v_total_salary :=  v_total_salary + v_salary;
        IF v_salary > 75000 THEN
            v_high_earners := v_high_earners + 1;
        END IF;
        IF v_salary < 65000 THEN
            v_low_earners := v_low_earners + 1;
        END IF;
        IF v_salary > v_highest_salary THEN
            v_highest_salary := v_salary;
            v_highest_name :=  v_first_name || ' ' || v_last_name;
        END IF;
        FETCH emp_cursor
        INTO v_first_name, v_last_name, v_salary;
    END LOOP;
    CLOSE emp_cursor;
    DBMS_OUTPUT.PUT_LINE(  '----- Computer Science Salary Report ------'  );
    DBMS_OUTPUT.PUT_LINE(  'Total Employees: ' || v_employee_count );
    DBMS_OUTPUT.PUT_LINE( 'Total Salary Bill: RWF ' || v_total_salary );
    DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' ||ROUND(v_total_salary / v_employee_count, 2) );
    DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high_earners  );
    DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low_earners );
    DBMS_OUTPUT.PUT_LINE( 'Highest Paid: ' || v_highest_name || ' - RWF ' || v_highest_salary);
    DBMS_OUTPUT.PUT_LINE( '----------------------------------------' );
END;
/

--E3 (9 pts). FOR Loop: Academic Performance Table. Using a numeric FOR loop over student
--IDs 1001 to 1010, fetch each student's name and GPA and count their enrollments.

SET SERVEROUTPUT ON;

DECLARE
    v_first_name students.first_name%TYPE;
    v_last_name students.last_name%TYPE;
    v_gpa students.gpa%TYPE;
    v_enrollments NUMBER;

    v_performance VARCHAR2(30);
    v_course_load VARCHAR2(20);

    v_student_count NUMBER := 0;
    v_summa NUMBER := 0;
    v_magna NUMBER := 0;
    v_cum_laude NUMBER := 0;
    v_satisfactory NUMBER := 0;
    v_probation NUMBER := 0;

BEGIN
    FOR i IN 1001..1010 LOOP

        SELECT first_name, last_name, gpa INTO v_first_name, v_last_name, v_gpa
        FROM students WHERE student_id = i;

        SELECT COUNT(*)INTO v_enrollments
        FROM enrollments WHERE student_id = i;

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
        v_student_count := v_student_count + 1;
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
        DBMS_OUTPUT.PUT_LINE(
            'ID:' || i ||' | ' || v_first_name || ' ' || v_last_name ||' | GPA:' || v_gpa || ' | ' || v_performance || ' | ' || v_course_load
        );
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('---------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Students Printed: ' || v_student_count);
    DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa);
    DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_magna);
    DBMS_OUTPUT.PUT_LINE('Cum Laude: ' || v_cum_laude);
    DBMS_OUTPUT.PUT_LINE('Satisfactory: ' || v_satisfactory);
    DBMS_OUTPUT.PUT_LINE('Probation: ' || v_probation);
END;
/

--==========================================
--Section F: Combined Challenge
--Student: IRADUKUNDA Pacifique 29752
--==========================================
--F1.Write a single anonymous block that produces an employee profile report for
--employee_id 5 (Tom Engineer). The block must combine the concepts from Sections B to E.


SET SERVEROUTPUT ON;

DECLARE
    -- STEP 1: Profile

    v_emp employees%ROWTYPE;

    v_years_service NUMBER;
    v_service_status VARCHAR2(30);

    -- STEP 2: Salary Analysis

    v_pay_grade NUMBER;
    v_raise_status VARCHAR2(50);
    v_proposed_salary NUMBER;

    -- STEP 3: Department Summary

    v_colleagues NUMBER := 0;
    v_highest_salary NUMBER := 0;
    v_more_than_tom NUMBER := 0;

BEGIN

    -- STEP 1: PROFILE

    -- Fetch the complete employee row
    SELECT *
    INTO v_emp
    FROM employees
    WHERE employee_id = 5;

    -- Calculate years of service
    v_years_service :=
        MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12;

    -- Classify service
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
            WHEN v_emp.salary < 60000 THEN 1
            WHEN v_emp.salary < 75000 THEN 2
            WHEN v_emp.salary < 90000 THEN 3
            WHEN v_emp.salary < 110000 THEN 4
            ELSE 5
        END;


    -- Check whether a raise is recommended
    IF v_years_service > 3
       AND v_emp.salary < 85000 THEN

        v_raise_status := 'Raise recommended';
        v_proposed_salary := v_emp.salary * 1.10;

    ELSE

        v_raise_status := 'No raise due';
        v_proposed_salary := v_emp.salary;

    END IF;

    -- STEP 3: DEPARTMENT SUMMARY

    FOR emp_rec IN (
        SELECT employee_id,
               first_name,
               last_name,
               salary
        FROM employees
        WHERE department = v_emp.department
    )
    LOOP

        -- Count colleagues, excluding Tom
        IF emp_rec.employee_id <> v_emp.employee_id THEN

            v_colleagues := v_colleagues + 1;

        END IF;


        -- Find highest salary in the department
        IF emp_rec.salary > v_highest_salary THEN

            v_highest_salary := emp_rec.salary;

        END IF;


        -- Count colleagues earning more than Tom
        IF emp_rec.employee_id <> v_emp.employee_id
           AND emp_rec.salary > v_emp.salary THEN

            v_more_than_tom := v_more_than_tom + 1;

        END IF;

    END LOOP;

    -- STEP 4: REPORT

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
        'Employee: ' ||
        v_emp.first_name || ' ' ||
        v_emp.last_name ||
        ' (ID: ' || v_emp.employee_id || ')'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Department: ' || v_emp.department
    );

    DBMS_OUTPUT.PUT_LINE(
        'Job Title: ' || v_emp.job_title
    );

    DBMS_OUTPUT.PUT_LINE(
        'Hire Date: ' ||
        TO_CHAR(v_emp.hire_date, 'DD-MON-YY') ||
        ' | Years of Service: ' ||
        TO_CHAR(v_years_service, 'FM9990.0')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Service Status: ' || v_service_status
    );

    DBMS_OUTPUT.PUT_LINE(
        '----------------------------------------'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Salary: RWF ' ||
        TO_CHAR(v_emp.salary, '999,999') ||
        ' | Pay Grade: ' ||
        v_pay_grade
    );

    DBMS_OUTPUT.PUT_LINE(
        'Raise Status: ' || v_raise_status
    );

    DBMS_OUTPUT.PUT_LINE(
        'Proposed Salary: RWF ' ||
        TO_CHAR(v_proposed_salary, '999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        '----------------------------------------'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Dept. Colleagues: ' ||
        v_colleagues
    );

    DBMS_OUTPUT.PUT_LINE(
        'Dept. Highest Salary: RWF ' ||
        TO_CHAR(v_highest_salary, '999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Colleagues Earning More: ' ||
        v_more_than_tom
    );

    DBMS_OUTPUT.PUT_LINE(
        '========================================'
    );

END;
/

--==========================================
--Section G: SQL
--Student: IRADUKUNDA Pacifique 29752
--==========================================

--G1. Write one plain SQL query (no PL/SQL) that returns the same figures as your E2
--report: total employees, total salary bill, average salary, number of high earners, number of low
--earners, and the name and salary of the highest-paid employee in Computer Science. Put the SQL
--output and your E2 output side by side in your pdf report and comment on which approach you
--would use in practice, and why.

SELECT 
    COUNT(*) AS total_employees,
    SUM(salary) AS total_salary_bill,
    ROUND(AVG(salary), 2) AS average_salary,
    SUM( CASE WHEN salary > 75000 THEN 1 ELSE 0 END) AS high_earners,
    SUM( CASE WHEN salary < 65000 THEN 1 ELSE 0 END ) AS low_earners,
    MIN(first_name || ' ' || last_name) KEEP (DENSE_RANK LAST ORDER BY salary) AS highest_paid_employee,
    MAX(salary) AS highest_paid_salary
FROM employees
WHERE department = 'Computer Science';

