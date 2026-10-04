-- ===========================================
-- SQL ASSIGNMENT 2
-- Student: Manzi Kevin 
-- ID: 28242

SET SERVEROUTPUT ON;
-- ===========================================


-- ===========================================
-- SECTION A: SQL RECAP
-- ===========================================


-- ===========================================
-- TASK A1(a): Department Summary Report
-- Student: Manzi Kevin | ID: 28242
-- ===========================================

select
    d.department_name,
    d.location,
    count(e.employee_id) as number_of_employees,
    nvl(sum(e.salary), 0) as total_salary_bill,
    nvl(round(avg(e.salary), 2), 0) as average_salary,
    (
        select count(*)
        from courses c
        where c.department = d.department_name
    ) as number_of_courses
from departments d
left join employees e
    on e.department = d.department_name
group by
    d.department_name,
    d.location
order by total_salary_bill desc;


-- ===========================================
-- TASK A1(b): Departments Over Budget
-- Student: Manzi Kevin | ID: 28242
-- ===========================================

select
    d.department_name,
    d.budget,
    sum(e.salary) as total_salary_bill,
    sum(e.salary) - d.budget as amount_over_budget
from departments d
join employees e
    on e.department = d.department_name
group by
    d.department_name,
    d.budget
having sum(e.salary) > d.budget
order by amount_over_budget desc;


-- ===========================================
-- SECTION B: VARIABLES AND DBMS_OUTPUT
-- ===========================================


-- ===========================================
-- TASK B1: Variable Declaration and DBMS_OUTPUT
-- Student: Manzi Kevin | ID: 28242
-- ===========================================

declare
    -- Declare and initialize the required variables
    v_course_name varchar2(100) := 'Database Management Systems';
    v_credits number(1) := 4;
    v_semester_start date := date '2024-09-01';
    v_heavy_course boolean;
begin
    -- Determine whether the course is a heavy course
    if v_credits >= 3 then
        v_heavy_course := true;
    else
        v_heavy_course := false;
    end if;

    -- Display the course information
    dbms_output.put_line(
        'Course: ' || v_course_name
    );

    dbms_output.put_line(
        'Credits: ' || v_credits
    );

    dbms_output.put_line(
        'Semester Start: ' ||
        to_char(v_semester_start, 'DD-MON-YY')
    );

    -- BOOLEAN values cannot be printed directly
    if v_heavy_course then
        dbms_output.put_line('Heavy Course: TRUE');
    else
        dbms_output.put_line('Heavy Course: FALSE');
    end if;
end;
/

-- ===========================================
-- TASK B2: Course 110 Details Using SELECT INTO and %TYPE
-- Student: Manzi Kevin | ID: 28242
-- ===========================================


declare
    v_course_name courses.course_name%type;
    v_instructor courses.instructor%type;
    v_credits courses.credits%type;
    v_max_students courses.max_students%type;
begin
    -- Fetch course 110 details into variables
    select course_name,
           instructor,
           credits,
           max_students
    into v_course_name,
         v_instructor,
         v_credits,
         v_max_students
    from courses
    where course_id = 110;

    -- Display the course information
    dbms_output.put_line('Course: ' || v_course_name);
    dbms_output.put_line('Instructor: ' || v_instructor);
    dbms_output.put_line('Credits: ' || v_credits);
    dbms_output.put_line('Maximum Students: ' || v_max_students);

    -- Check whether the course has limited seats
    if v_max_students <= 25 then
        dbms_output.put_line('Limited seats available!');
    end if;
end;
/

-- ===========================================
-- TASK B3: Employee Profile Using %ROWTYPE
-- Student: Manzi Kevin | ID: 28242
-- ===========================================

declare
    v_employee employees%rowtype;
    v_years_worked number;
begin
    -- Fetch the complete employee record
    select *
    into v_employee
    from employees
    where employee_id = 22;

    -- Calculate complete years of service
    v_years_worked := trunc(
        months_between(sysdate, v_employee.hire_date) / 12
    );

    -- Display employee information
    dbms_output.put_line(
        'Employee: ' || v_employee.first_name || ' ' || v_employee.last_name
    );
    dbms_output.put_line(
        'Department: ' || v_employee.department
    );
    dbms_output.put_line(
        'Salary: RWF ' || to_char(v_employee.salary, '999,999.99')
    );
    dbms_output.put_line(
        'Hire Year: ' || extract(year from v_employee.hire_date)
    );
    dbms_output.put_line(
        'Complete Years Worked: ' || v_years_worked
    );
end;
/

-- ===========================================
-- SECTION C: IF / ELSIF / ELSE
-- ===========================================


-- ===========================================
-- TASK C1: Employee Commission and Potential Earnings
-- Student: Manzi Kevin | ID: 28242
-- ===========================================

declare
    v_salary employees.salary%type;
    v_commission_pct employees.commission_pct%type;
    v_total_earnings number;
begin
    -- Fetch salary and commission for employee 1
    select salary, commission_pct
    into v_salary, v_commission_pct
    from employees
    where employee_id = 1;

    -- Determine the employee's commission category
    if v_commission_pct is not null and v_salary > 80000 then
        dbms_output.put_line('High-value manager with commission');

    elsif v_commission_pct is not null and v_salary <= 80000 then
        dbms_output.put_line('Manager with commission, standard tier');

    elsif v_commission_pct is null and v_salary > 90000 then
        dbms_output.put_line('Senior employee, consider adding a commission incentive');

    else
        dbms_output.put_line('Standard employee profile');
    end if;

    -- Calculate total potential earnings
    v_total_earnings := v_salary + (v_salary * nvl(v_commission_pct, 0));

    dbms_output.put_line(
        'Total Potential Earnings: RWF ' ||
        to_char(v_total_earnings, '999,999.99')
    );
end;
/

-- ===========================================
-- TASK C2: Course Availability Classification
-- Student: Manzi Kevin | ID: 28242
-- ===========================================


declare
    v_course_name courses.course_name%type;
    v_max_students courses.max_students%type;
    v_enrolled number;
begin
    -- Fetch the course name and maximum capacity
    select course_name, max_students
    into v_course_name, v_max_students
    from courses
    where course_id = 103;

    -- Count students enrolled in course 103
    select count(*)
    into v_enrolled
    from enrollments
    where course_id = 103;

    -- Determine the course availability
    if v_enrolled < v_max_students * 0.5 then
        dbms_output.put_line('Open, plenty of seats available');

    elsif v_enrolled <= v_max_students * 0.8 then
        dbms_output.put_line('Filling up, limited seats');

    elsif v_enrolled < v_max_students then
        dbms_output.put_line('Almost full, enroll soon');

    else
        dbms_output.put_line('FULL, enrollment closed');
    end if;

    -- Display the course information
    dbms_output.put_line('Course: ' || v_course_name);
    dbms_output.put_line('Maximum Capacity: ' || v_max_students);
    dbms_output.put_line('Current Enrollment: ' || v_enrolled);
end;
/

-- ===========================================
-- TASK C3: Student Age and Enrollment Classification
-- Student: Manzi Kevin | ID: 28242
-- ===========================================


declare
    v_first_name students.first_name%type;
    v_last_name students.last_name%type;
    v_date_of_birth students.date_of_birth%type;
    v_enrollment_date students.enrollment_date%type;
    v_age number;
begin
    -- Fetch Tom Clark's information
    select first_name,
           last_name,
           date_of_birth,
           enrollment_date
    into v_first_name,
         v_last_name,
         v_date_of_birth,
         v_enrollment_date
    from students
    where student_id = 1020;

    -- Calculate age in complete years
    v_age := trunc(
        months_between(sysdate, v_date_of_birth) / 12
    );

    -- Classify the student according to age
    if v_age < 18 then
        dbms_output.put_line('Minor student, parental consent required');

    elsif v_age <= 25 then
        dbms_output.put_line('Traditional student age');

    else
        dbms_output.put_line(
            'Mature student, eligible for the evening program'
        );
    end if;

    -- Check the enrollment year separately
    if extract(year from v_enrollment_date) = 2023 then
        dbms_output.put_line('First-year cohort (2023)');
    else
        dbms_output.put_line(
            'Joined in ' || extract(year from v_enrollment_date)
        );
    end if;

    -- Display student information
    dbms_output.put_line(
        'Student: ' || v_first_name || ' ' || v_last_name
    );
    dbms_output.put_line('Age: ' || v_age);
    dbms_output.put_line(
        'Enrollment Date: ' ||
        to_char(v_enrollment_date, 'DD-MON-YYYY')
    );
end;
/

-- ===========================================
-- SECTION D: CASE STATEMENTS
-- ===========================================


-- ===========================================
-- TASK D1: Stored Grade Verification
-- Student: Manzi Kevin | ID: 28242
-- ===========================================

declare
    v_score enrollments.score%type;
    v_stored_grade enrollments.grade%type;
    v_computed_grade varchar2(20);
begin
    -- Fetch the score and stored grade for enrollment 5
    select score, grade
    into v_score, v_stored_grade
    from enrollments
    where enrollment_id = 5;

    -- Convert the score into a letter grade
    v_computed_grade :=
        case
            when v_score is null then 'Not yet graded'
            when v_score >= 90 then 'A'
            when v_score >= 80 then 'B'
            when v_score >= 70 then 'C'
            when v_score >= 60 then 'D'
            else 'F'
        end;

    -- Display the score and grades
    dbms_output.put_line('Score: ' || nvl(to_char(v_score), 'NULL'));
    dbms_output.put_line('Stored Grade: ' || nvl(v_stored_grade, 'NULL'));
    dbms_output.put_line('Computed Grade: ' || v_computed_grade);

    -- Compare the stored grade with the computed grade
    if nvl(v_stored_grade, 'NULL') = v_computed_grade then
        dbms_output.put_line('Grade match: YES');
    else
        dbms_output.put_line(
            'Grade match: NO (stored ' ||
            nvl(v_stored_grade, 'NULL') ||
            ', computed ' ||
            v_computed_grade ||
            ')'
        );
    end if;
end;
/

-- ===========================================
-- TASK D2: Department Budget Classification
-- Student: Manzi Kevin | ID: 28242
-- ===========================================

declare
    v_department_name departments.department_name%type;
    v_location departments.location%type;
    v_budget departments.budget%type;
    v_building_code varchar2(50);
    v_budget_status varchar2(30);
begin
    -- Fetch the Computer Science department
    select department_name,
           location,
           budget
    into v_department_name,
         v_location,
         v_budget
    from departments
    where department_name = 'Computer Science';

    -- Assign the building code using a simple CASE
    v_building_code :=
        case v_department_name
            when 'Computer Science' then 'BLD-CS | ICT Wing'
            when 'Mathematics' then 'BLD-MT | Science Wing'
            when 'Business' then 'BLD-BS | Commerce Wing'
            when 'Engineering' then 'BLD-EN | Technical Wing'
            when 'Psychology' then 'BLD-PS | Humanities Wing'
            else 'BLD-GN | General Wing'
        end;

    -- Assign the budget status using a CASE expression
    v_budget_status :=
        case
            when v_budget > 600000 then 'Well Funded'
            when v_budget >= 400000 then 'Adequately Funded'
            else 'Underfunded'
        end;

    -- Display the department information
    dbms_output.put_line('Department: ' || v_department_name);
    dbms_output.put_line('Location: ' || v_location);
    dbms_output.put_line('Budget: RWF ' ||
                         to_char(v_budget, '999,999'));
    dbms_output.put_line('Building Code: ' || v_building_code);
    dbms_output.put_line('Budget Status: ' || v_budget_status);
end;
/

-- ===========================================
-- TASK D3: Job Title Rank and Promotion Eligibility
-- Student: Manzi Kevin | ID: 28242
-- ===========================================


declare
    v_first_name employees.first_name%type;
    v_last_name employees.last_name%type;
    v_job_title employees.job_title%type;
    v_salary employees.salary%type;
    v_rank_number number;
    v_rank_title varchar2(50);
begin
    -- Fetch employee 14
    select first_name,
           last_name,
           job_title,
           salary
    into v_first_name,
         v_last_name,
         v_job_title,
         v_salary
    from employees
    where employee_id = 14;

    -- Assign rank number and rank title using a searched CASE
    case
        when v_job_title = 'Full Professor' then
            v_rank_number := 1;
            v_rank_title := 'Senior Academic';

        when v_job_title = 'Associate Professor' then
            v_rank_number := 2;
            v_rank_title := 'Mid Academic';

        when v_job_title = 'Assistant Professor' then
            v_rank_number := 3;
            v_rank_title := 'Junior Academic';

        when upper(v_job_title) like '%DEVELOPER%'
          or upper(v_job_title) like '%ENGINEER%' then
            v_rank_number := 4;
            v_rank_title := 'Technical Staff';

        when upper(v_job_title) like '%ADMIN%'
          or upper(v_job_title) like '%COORDINATOR%' then
            v_rank_number := 5;
            v_rank_title := 'Administrative Staff';

        else
            v_rank_number := 6;
            v_rank_title := 'General Staff';
    end case;

    -- Display employee information
    dbms_output.put_line(
        'Employee: ' || v_first_name || ' ' || v_last_name
    );
    dbms_output.put_line('Job Title: ' || v_job_title);
    dbms_output.put_line('Rank Number: ' || v_rank_number);
    dbms_output.put_line('Rank Title: ' || v_rank_title);
    dbms_output.put_line(
        'Salary: RWF ' || to_char(v_salary, '999,999.00')
    );

    -- Check promotion eligibility
    if v_rank_number <= 2 and v_salary < 100000 then
        dbms_output.put_line('Promotion eligible');
    else
        dbms_output.put_line('Not eligible for promotion yet');
    end if;
end;
/

-- ===========================================
-- SECTION E: LOOPS
-- ===========================================


-- ===========================================
-- TASK E1: Tuition Fee Calculator Using a Basic LOOP
-- Student: Manzi Kevin | ID: 28242
-- ===========================================

declare
    v_course_id courses.course_id%type := 101;
    v_course_name courses.course_name%type;
    v_credits courses.credits%type;
    v_total_credits number := 0;
    v_total_tuition number := 0;
    v_tuition_per_credit constant number := 150000;
begin
    loop
        -- Fetch the next course in course ID order
        select course_name, credits
        into v_course_name, v_credits
        from courses
        where course_id = v_course_id;

        -- Add the course credits and tuition
        v_total_credits := v_total_credits + v_credits;
        v_total_tuition := v_total_tuition +
                           (v_credits * v_tuition_per_credit);

        -- Display the course added
        dbms_output.put_line(
            'Added: ' || v_course_name ||
            ' (' || v_credits || ')' ||
            ' | Total: ' || v_total_credits ||
            ' credits | RWF ' ||
            to_char(v_total_tuition, '999,999,999')
        );

        -- Stop when total credits reach 15 or more
        exit when v_total_credits >= 15;

        -- Move to the next course
        v_course_id := v_course_id + 1;
    end loop;

    -- Display final totals
    dbms_output.put_line('------------------------------------------');
    dbms_output.put_line(
        'Final Total Credits: ' || v_total_credits
    );
    dbms_output.put_line(
        'Final Total Tuition: RWF ' ||
        to_char(v_total_tuition, '999,999,999')
    );
    dbms_output.put_line(
        'Average Cost per Credit: RWF ' ||
        to_char(
            v_total_tuition / v_total_credits,
            '999,999,999.00'
        )
    );
end;
/

-- ===========================================
-- TASK E2: Computer Science Salary Report Using a WHILE Loop
-- Student: Manzi Kevin | ID: 28242
-- ===========================================

declare
    cursor employee_cursor is
        select first_name,
               last_name,
               salary
        from employees
        where department = 'Computer Science'
        order by employee_id;

    v_employee employee_cursor%rowtype;
    v_total_employees number := 0;
    v_total_salary number := 0;
    v_high_earners number := 0;
    v_low_earners number := 0;
    v_highest_salary number := 0;
    v_highest_name varchar2(100);
begin
    -- Open the cursor and fetch the first employee
    open employee_cursor;
    fetch employee_cursor into v_employee;

    -- Process employees using a WHILE loop
    while employee_cursor%found loop

        v_total_employees := v_total_employees + 1;
        v_total_salary := v_total_salary + v_employee.salary;

        -- Count high earners
        if v_employee.salary > 75000 then
            v_high_earners := v_high_earners + 1;
        end if;

        -- Count low earners
        if v_employee.salary < 65000 then
            v_low_earners := v_low_earners + 1;
        end if;

        -- Track the highest-paid employee
        if v_employee.salary > v_highest_salary then
            v_highest_salary := v_employee.salary;
            v_highest_name :=
                v_employee.first_name || ' ' || v_employee.last_name;
        end if;

        -- Fetch the next employee
        fetch employee_cursor into v_employee;
    end loop;

    close employee_cursor;

    -- Display the salary report
    dbms_output.put_line('===== Computer Science Salary Report =====');
    dbms_output.put_line(
        'Total Employees: ' || v_total_employees
    );
    dbms_output.put_line(
        'Total Salary Bill: RWF ' ||
        to_char(v_total_salary, '999,999,999')
    );
    dbms_output.put_line(
        'Average Salary: RWF ' ||
        to_char(
            round(v_total_salary / v_total_employees, 2),
            '999,999.99'
        )
    );
    dbms_output.put_line(
        'High Earners (>75k): ' || v_high_earners
    );
    dbms_output.put_line(
        'Low Earners (<65k): ' || v_low_earners
    );
    dbms_output.put_line(
        'Highest Paid: ' || v_highest_name ||
        ' - RWF ' ||
        to_char(v_highest_salary, '999,999')
    );
    dbms_output.put_line('==========================================');
end;
/

-- ===========================================
-- TASK E3: Academic Performance and Course Load Table
-- Student: Manzi Kevin | ID: 28242
-- ===========================================


declare
    v_first_name students.first_name%type;
    v_last_name students.last_name%type;
    v_gpa students.gpa%type;
    v_enrollments number;
    v_performance varchar2(30);
    v_course_load varchar2(20);

    v_students_printed number := 0;
    v_summa number := 0;
    v_magna number := 0;
    v_cum number := 0;
    v_satisfactory number := 0;
    v_probation number := 0;
begin
    -- Process student IDs from 1001 to 1010
    for v_student_id in 1001..1010 loop

        -- Fetch student information
        select first_name,
               last_name,
               gpa
        into v_first_name,
             v_last_name,
             v_gpa
        from students
        where student_id = v_student_id;

        -- Count the student's enrollments
        select count(*)
        into v_enrollments
        from enrollments
        where student_id = v_student_id;

        -- Assign performance label using CASE
        v_performance :=
            case
                when v_gpa >= 3.9 then 'Summa Cum Laude'
                when v_gpa >= 3.7 then 'Magna Cum Laude'
                when v_gpa >= 3.5 then 'Cum Laude'
                when v_gpa >= 3.0 then 'Satisfactory'
                else 'Probation'
            end;

        -- Assign course load using a second CASE
        v_course_load :=
            case
                when v_enrollments <= 1 then 'Under-enrolled'
                when v_enrollments <= 3 then 'Normal Load'
                else 'Full Load'
            end;

        -- Count students in each performance category
        case v_performance
            when 'Summa Cum Laude' then
                v_summa := v_summa + 1;
            when 'Magna Cum Laude' then
                v_magna := v_magna + 1;
            when 'Cum Laude' then
                v_cum := v_cum + 1;
            when 'Satisfactory' then
                v_satisfactory := v_satisfactory + 1;
            when 'Probation' then
                v_probation := v_probation + 1;
        end case;

        v_students_printed := v_students_printed + 1;

        -- Display one formatted row
        dbms_output.put_line(
            'ID:' || v_student_id ||
            ' | ' || v_first_name || ' ' || v_last_name ||
            ' | GPA:' || to_char(v_gpa, '0.0') ||
            ' | ' || v_performance ||
            ' | ' || v_course_load
        );
    end loop;

    -- Display summary
    dbms_output.put_line('------------------------------------------');
    dbms_output.put_line(
        'Students Printed: ' || v_students_printed
    );
    dbms_output.put_line(
        'Summa Cum Laude: ' || v_summa
    );
    dbms_output.put_line(
        'Magna Cum Laude: ' || v_magna
    );
    dbms_output.put_line(
        'Cum Laude: ' || v_cum
    );
    dbms_output.put_line(
        'Satisfactory: ' || v_satisfactory
    );
    dbms_output.put_line(
        'Probation: ' || v_probation
    );
end;
/

-- ===========================================
-- SECTION F: COMBINED CHALLENGE
-- ===========================================


-- ===========================================
-- TASK F1: Employee Profile and Department Salary Analysis
-- Student: Manzi Kevin | ID: 28242
-- ===========================================


declare
    -- Step 1: Employee profile
    v_employee employees%rowtype;
    v_years_service number;
    v_service_status varchar2(30);

    -- Step 2: Salary analysis
    v_pay_grade number;
    v_raise_status varchar2(30);
    v_proposed_salary number;

    -- Step 3: Department summary
    v_dept_colleagues number := 0;
    v_dept_highest_salary number := 0;
    v_colleagues_earning_more number := 0;

    -- Salary pay-grade ranges:
    -- Grade 1: 120,000 and above
    -- Grade 2: 100,000 to 119,999.99
    -- Grade 3: 85,000 to 99,999.99
    -- Grade 4: 70,000 to 84,999.99
    -- Grade 5: below 70,000
begin
    -- =========================================
    -- Step 1: Fetch Tom's full employee record
    -- =========================================

    select *
    into v_employee
    from employees
    where employee_id = 5;

    -- Calculate years of service
    v_years_service :=
        round(
            months_between(sysdate, v_employee.hire_date) / 12,
            1
        );

    -- Classify service status
    if v_years_service < 2 then
        v_service_status := 'Probationary';

    elsif v_years_service <= 5 then
        v_service_status := 'Confirmed';

    else
        v_service_status := 'Senior Staff';
    end if;


    -- =========================================
    -- Step 2: Salary analysis
    -- =========================================

    -- Assign pay grade using CASE
    v_pay_grade :=
        case
            when v_employee.salary >= 120000 then 1
            when v_employee.salary >= 100000 then 2
            when v_employee.salary >= 85000 then 3
            when v_employee.salary >= 70000 then 4
            else 5
        end;

    -- Check whether a raise is recommended
    if v_years_service > 3
       and v_employee.salary < 85000 then

        v_raise_status := 'Raise recommended';
        v_proposed_salary := v_employee.salary * 1.10;

    else
        v_raise_status := 'No raise due';
        v_proposed_salary := null;
    end if;


    -- =========================================
    -- Step 3: Department summary using FOR loop
    -- =========================================

    for v_colleague in (
        select employee_id,
               first_name,
               last_name,
               salary
        from employees
        where department = v_employee.department
    )
    loop

        -- Count Tom's colleagues, excluding Tom
        if v_colleague.employee_id <> v_employee.employee_id then
            v_dept_colleagues := v_dept_colleagues + 1;

            -- Count colleagues earning more than Tom
            if v_colleague.salary > v_employee.salary then
                v_colleagues_earning_more :=
                    v_colleagues_earning_more + 1;
            end if;
        end if;

        -- Track the highest salary in the department
        if v_colleague.salary > v_dept_highest_salary then
            v_dept_highest_salary := v_colleague.salary;
        end if;

    end loop;


    -- =========================================
    -- Step 4: Employee Profile Report
    -- =========================================

    dbms_output.put_line('========================================');
    dbms_output.put_line(' EMPLOYEE PROFILE REPORT');
    dbms_output.put_line(' AUCA Staff Records System');
    dbms_output.put_line('========================================');

    dbms_output.put_line(
        'Employee: ' ||
        v_employee.first_name || ' ' ||
        v_employee.last_name ||
        ' (ID: ' || v_employee.employee_id || ')'
    );

    dbms_output.put_line(
        'Department: ' || v_employee.department
    );

    dbms_output.put_line(
        'Job Title: ' || v_employee.job_title
    );

    dbms_output.put_line(
        'Hire Date: ' ||
        to_char(v_employee.hire_date, 'DD-MON-YY') ||
        ' | Years of Service: ' ||
        to_char(v_years_service, '0.0')
    );

    dbms_output.put_line(
        'Service Status: ' || v_service_status
    );

    dbms_output.put_line('----------------------------------------');

    dbms_output.put_line(
        'Salary: RWF ' ||
        to_char(v_employee.salary, '999,999') ||
        ' | Pay Grade: ' ||
        v_pay_grade
    );

    dbms_output.put_line(
        'Raise Status: ' || v_raise_status
    );

    if v_proposed_salary is not null then
        dbms_output.put_line(
            'Proposed Salary: RWF ' ||
            to_char(v_proposed_salary, '999,999')
        );
    else
        dbms_output.put_line(
            'Proposed Salary: N/A'
        );
    end if;

    dbms_output.put_line('----------------------------------------');

    dbms_output.put_line(
        'Dept. Colleagues: ' || v_dept_colleagues
    );

    dbms_output.put_line(
        'Dept. Highest Salary: RWF ' ||
        to_char(v_dept_highest_salary, '999,999')
    );

    dbms_output.put_line(
        'Colleagues Earning More: ' ||
        v_colleagues_earning_more
    );

    dbms_output.put_line('========================================');
end;
/

-- ===========================================
-- SECTION G: SQL VERIFICATION
-- ===========================================


-- ===========================================
-- TASK G1: Computer Science Salary Report Using Plain SQL
-- Student: Manzi Kevin | ID: 28242
-- ===========================================


select
    count(*) as total_employees,

    'RWF ' ||
    to_char(sum(salary), '999,999,999') as total_salary_bill,

    'RWF ' ||
    to_char(round(avg(salary), 2), '999,999,990.00') as average_salary,

    sum(
        case
            when salary > 75000 then 1
            else 0
        end
    ) as high_earners,

    sum(
        case
            when salary < 65000 then 1
            else 0
        end
    ) as low_earners,

    max(
        first_name || ' ' || last_name
    ) keep (dense_rank last order by salary) as highest_paid,

    'RWF ' ||
    to_char(max(salary), '999,999,999') as highest_salary

from employees
where department = 'Computer Science';