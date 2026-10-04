-- Task A1: SQL Recap Queries
-- Student: SINABAJIJE David | ID: 27855
-- ===========================================
-- (a) Queries department stats with a left join and correlated subquery for course count.
-- (b) Lists departments over budget using group by and having.

-- (a): Department summary with employee counts, salary stats, and course counts
select 
    d.department_name,
    d.location,
    count(e.employee_id) as num_employees,
    nvl(sum(e.salary), 0) as total_salary_bill,
    nvl(round(avg(e.salary), 2), 0) as average_salary,
    (select count(*) from courses c where c.department = d.department_name) as num_courses
from departments d
left join employees e on d.department_name = e.department
group by d.department_name, d.location
order by total_salary_bill desc;

-- (b): Departments whose total salary bill exceeds their budget
select 
    d.department_name,
    d.budget,
    sum(e.salary) as total_salary_bill,
    (sum(e.salary) - d.budget) as amount_over_budget
from departments d
join employees e on d.department_name = e.department
group by d.department_name, d.budget
having sum(e.salary) > d.budget;
 
-- Task B1: Variables and DBMS_OUTPUT
-- Student: SINABAJIJE David | ID: 27855
-- ===========================================
-- Declares variables (varchar2, number, date, boolean) and prints them formatted using DBMS_OUTPUT.
set serveroutput on;
declare
    v_start_date  date          := date '2024-09-01';
    v_credits     number(1)     := 4;
    v_heavy_text  varchar2(10);
    v_is_heavy    boolean;
    v_course_name varchar2(100) := 'Database Management Systems';
begin
    if v_credits >= 3 then
        v_is_heavy := true;
    else
        v_is_heavy := false;
    end if;
    if v_is_heavy then
        v_heavy_text := 'true';
    else
        v_heavy_text := 'false';
    end if;
    dbms_output.put_line('Course: ' || v_course_name);
    dbms_output.put_line('Credits: ' || v_credits);
    dbms_output.put_line('Semester Start: ' || to_char(v_start_date, 'DD-MON-YY'));
    dbms_output.put_line('Heavy Course: ' || v_heavy_text);
end; 
 
 -- ===========================================
-- Task B2: Course Data with %type
-- Student: SINABAJIJE David | ID: 27855
-- ===========================================
-- Uses select into and %type variables to fetch and print course 110 details. Checks for limited seats.
set serveroutput on;
declare
    v_credits       courses.credits%type;
    v_max_students  courses.max_students%type;
    v_course_name   courses.course_name%type;
    v_instructor    courses.instructor%type;
begin
    select course_name, instructor, credits, max_students
    into v_course_name, v_instructor, v_credits, v_max_students
    from courses
    where course_id = 110;
    dbms_output.put_line('Course Name: ' || v_course_name);
    dbms_output.put_line('Instructor: ' || v_instructor);
    dbms_output.put_line('Credits: ' || v_credits);
    dbms_output.put_line('Max Students: ' || v_max_students);
    if v_max_students <= 25 then
        dbms_output.put_line('Limited seats available!');
    end if;
end;

-- ===========================================
-- Task B3: Employee Record with %rowtype
-- Student: SINABAJIJE David | ID: 27855
-- ===========================================
-- Uses %rowtype to fetch employee 22, calculates complete years of service, and prints details.
set serveroutput on;
declare
    v_emp       employees%rowtype;
    v_hire_year number(4);
    v_service_years number(5,2);
begin
    select *
    into v_emp
    from employees
    where employee_id = 22;
    v_hire_year := extract(year from v_emp.hire_date);
    v_service_years := trunc(months_between(sysdate, v_emp.hire_date) / 12);
    dbms_output.put_line('Full Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
    dbms_output.put_line('Department: ' || v_emp.department);
    dbms_output.put_line('Salary: RWF ' || v_emp.salary);
    dbms_output.put_line('Hire Year: ' || v_hire_year);
    dbms_output.put_line('Years of Service: ' || v_service_years || ' complete years');
end;

-- Task C1: Employee Commission Checker
-- Student: SINABAJIJE David | ID: 27855
-- ===========================================
-- Uses if/elsif/else to check employee 1 commission and salary to print a specific message and calculate potential earnings.
set serveroutput on;
declare
    v_salary        employees.salary%type;
    v_comm          employees.commission_pct%type;
    v_total_earn    number;
    v_emp_name      varchar2(100);
    v_status_msg    varchar2(200);
begin
    select first_name || ' ' || last_name, salary, nvl(commission_pct, null)
    into v_emp_name, v_salary, v_comm
    from employees
    where employee_id = 1;
    if v_comm is not null and v_salary > 80000 then
        v_status_msg := 'High-value manager with commission';
    elsif v_comm is not null and v_salary <= 80000 then
        v_status_msg := 'Manager with commission, standard tier';
    elsif v_comm is null and v_salary > 90000 then
        v_status_msg := 'Senior employee, consider adding a commission incentive';
    else
        v_status_msg := 'Standard employee profile';
    end if;
    v_total_earn := v_salary + (v_salary * nvl(v_comm, 0));
    dbms_output.put_line('Employee: ' || v_emp_name);
    dbms_output.put_line('Status: ' || v_status_msg);
    dbms_output.put_line('Total Potential Earnings: RWF ' || to_char(v_total_earn, '999,999'));
end;

-- Task C2: Course Availability Check
-- Student: SINABAJIJE David | ID: 27855
-- ===========================================
-- Uses if/elsif to determine course 103 availability based on enrolled students vs max_students.
set serveroutput on;

declare
    v_course_name   courses.course_name%type;
    v_enrolled      number;
    v_max_seats     courses.max_students%type;
    v_status        varchar2(100);
begin
    select course_name, max_students
    into v_course_name, v_max_seats
    from courses
    where course_id = 103;
    select count(*)
    into v_enrolled
    from enrollments
    where course_id = 103;
    if v_enrolled < (v_max_seats * 0.5) then
        v_status := 'Open, plenty of seats available';
    elsif v_enrolled BETWEEN (v_max_seats * 0.5) and (v_max_seats * 0.8) then
        v_status := 'Filling up, limited seats';
    elsif v_enrolled > (v_max_seats * 0.8) and v_enrolled < v_max_seats then
        v_status := 'Almost full, enroll soon';
    else
        v_status := 'FULL, enrollment closed';
    end if;
    dbms_output.put_line('Course Name: ' || v_course_name);
    dbms_output.put_line('Maximum Capacity: ' || v_max_seats);
    dbms_output.put_line('Current Enrollment: ' || v_enrolled);
    dbms_output.put_line('Availability Status: ' || v_status);
end;

-- Task C3: Student Age Check
-- Student: SINABAJIJE David | ID: 27855
-- ===========================================
-- Calculates student 1020 age and uses if/elsif/else to print age category. A separate if checks the cohort year.
set serveroutput on;
declare
    v_last_name       students.last_name%type;
    v_enroll_date     students.enrollment_date%type;
    v_age             number;
    v_dob             students.date_of_birth%type;
    v_first_name      students.first_name%type;
    v_cohort_msg      varchar2(100);
    v_enroll_year     number(4);
    v_age_category    varchar2(100);
begin
    select first_name, last_name, date_of_birth, enrollment_date
    into v_first_name, v_last_name, v_dob, v_enroll_date
    from students
    where student_id = 1020;
    v_age := trunc(months_between(sysdate, v_dob) / 12);
    v_enroll_year := extract(year from v_enroll_date);
    if v_age < 18 then
        v_age_category := 'Minor student, parental consent required';
    elsif v_age BETWEEN 18 and 25 then
        v_age_category := 'Traditional student age';
    else
        v_age_category := 'Mature student, eligible for the evening program';
    end if;
    if v_enroll_year = 2023 then
        v_cohort_msg := 'First-year cohort (2023)';
    else
        v_cohort_msg := 'Joined in ' || v_enroll_year;
    end if;
    dbms_output.put_line('Student: ' || v_first_name || ' ' || v_last_name);
    dbms_output.put_line('Calculated Age: ' || v_age || ' years old');
    dbms_output.put_line('Age Classification: ' || v_age_category);
    dbms_output.put_line('Enrollment Cohort: ' || v_cohort_msg);
end;

-- Task D1: Score to Grade Conversion
-- Student: SINABAJIJE David | ID: 27855
-- ===========================================
-- Uses a searched case statement to convert enrollment 5 score to a letter grade and compares it to stored grade.
set serveroutput on;

declare
    v_computed_grade varchar2(20);
    v_stored_grade  enrollments.grade%type;
    v_score         enrollments.score%type;
begin
    -- Fetch score and grade for enrollment record 5
    select score, grade
    into v_score, v_stored_grade
    from enrollments
    where enrollment_id = 5;
    -- Convert numerical score to letter grade using a searched case statement
    v_computed_grade := case 
        when v_score >= 90 then 'A'
        when v_score >= 80 then 'B'
        when v_score >= 70 then 'C'
        when v_score >= 60 then 'D'
        when v_score < 60 then 'F'
        else 'Not yet graded'
    end;
    -- Print grade comparison analysis
    dbms_output.put_line('Enrollment ID: 5');
    dbms_output.put_line('Score: ' || v_score);
    dbms_output.put_line('Stored Grade: ' || nvl(v_stored_grade, 'null'));
    dbms_output.put_line('Computed Grade: ' || v_computed_grade);

    if nvl(v_stored_grade, 'X') = nvl(v_computed_grade, 'Y') then
        dbms_output.put_line('Grade match: YES');
    else
        dbms_output.put_line('Grade match: NO');
    end if;
end;

-- Task D2: Department Building Codes
-- Student: SINABAJIJE David | ID: 27855
-- ===========================================
-- Uses a simple case on department_name for building code, and a searched case for budget status.
set serveroutput on;
declare
    v_bldg_code varchar2(100);
    v_budget_status varchar2(50);
    v_dept      departments%rowtype;
begin
    -- Fetch complete department record for Computer Science
    select *
    into v_dept
    from departments
    where department_name = 'Computer Science';
    -- Assign building code using a simple case expression on department name
    v_bldg_code := case v_dept.department_name
        when 'Computer Science' then 'BLD-CS | ICT Wing'
        when 'Mathematics' then 'BLD-MT | Science Wing'
        when 'Business' then 'BLD-BS | Commerce Wing'
        when 'Engineering' then 'BLD-EN | Technical Wing'
        else 'BLD-GN | General Wing'
    end;
    -- Evaluate budget funding status using a searched case expression
    v_budget_status := case 
        when v_dept.budget > 600000 then 'Well Funded'
        when v_dept.budget BETWEEN 400000 and 600000 then 'Adequately Funded'
        else 'Underfunded'
    end;
    -- Output department facility report
    dbms_output.put_line('Department: ' || v_dept.department_name);
    dbms_output.put_line('Location: ' || v_dept.location);
    dbms_output.put_line('Building Code: ' || v_bldg_code);
    dbms_output.put_line('Budget: RWF ' || to_char(v_dept.budget, '999,999'));
    dbms_output.put_line('Budget Status: ' || v_budget_status);
end;

-- Task D3: Job Title Rank
-- Student: SINABAJIJE David | ID: 27855
-- ===========================================
-- Uses a searched case on job_title to assign rank and title. Uses if to print promotion eligibility based on rank and salary.
set serveroutput on;
declare
    v_promo_status varchar2(50);
    v_rank_title varchar2(50);
    v_emp       employees%rowtype;
    v_rank_num  number(1);
begin
    -- Fetch complete record for employee ID 14
    select *
    into v_emp
    from employees
    where employee_id = 14;
    -- Assign employee rank levels based on job title
    if v_emp.job_title = 'Full Professor' then
        v_rank_num := 1; v_rank_title := 'Senior Academic';
    elsif v_emp.job_title = 'Associate Professor' then
        v_rank_num := 2; v_rank_title := 'Mid Academic';
    elsif v_emp.job_title = 'Assistant Professor' then
        v_rank_num := 3; v_rank_title := 'Junior Academic';
    else
        v_rank_num := 6; v_rank_title := 'General Staff';
    end if;
    -- Determine promotion eligibility based on rank and salary criteria
    if v_rank_num <= 2 and v_emp.salary < 100000 then
        v_promo_status := 'Promotion eligible';
    else
        v_promo_status := 'Not eligible for promotion yet';
    end if;
    -- Print employee professional ranking profile
    dbms_output.put_line('Employee Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
    dbms_output.put_line('Job Title: ' || v_emp.job_title);
    dbms_output.put_line('Rank Number: ' || v_rank_num);
    dbms_output.put_line('Rank Title: ' || v_rank_title);
    dbms_output.put_line('Salary: RWF ' || to_char(v_emp.salary, '999,999'));
    dbms_output.put_line('Promotion Status: ' || v_promo_status);
end;

-- Section E1: Basic loop - Tuition Fee Calculator
-- Student: SINABAJIJE David | ID: 27855
-- ===========================================
-- Uses a basic loop to calculate tuition fees starting from course 101, exiting at 15 credits.
set serveroutput on;
declare
    v_total_credits number := 0;
    v_credits       courses.credits%type;
    v_course_id     courses.course_id%type := 101;
    v_course_name   courses.course_name%type;
    v_cost_per_cred number := 150000;
    v_total_tuition number := 0;
begin
    loop
        begin
            select course_name, credits
            into v_course_name, v_credits
            from courses
            where course_id = v_course_id;
        exception
            when no_data_found then
                v_course_id := v_course_id + 1;
                if v_course_id > 120 then
                    exit;
                end if;
                continue;
        end;
        v_total_credits := v_total_credits + v_credits;
        v_total_tuition := v_total_credits * v_cost_per_cred;
        dbms_output.put_line('Added: ' || v_course_name || ' (' || v_credits || ') | Total: ' || v_total_credits || ' credits | RWF ' || to_char(v_total_tuition, '999,999'));
        exit when v_total_credits >= 15;
        v_course_id := v_course_id + 1;
    end loop;
    dbms_output.put_line('Final Total Credits: ' || v_total_credits);
    dbms_output.put_line('Final Total Tuition: RWF ' || to_char(v_total_tuition, '999,999'));
    dbms_output.put_line('Average Cost Per Credit: RWF ' || to_char(v_cost_per_cred, '999,999'));
end;

-- ===========================================
-- Section E2: while Loop - Department Salary Report
-- Student: SINABAJIJE David | ID: 27855
-- ===========================================
-- Uses a while loop on a cursor to process Computer Science employees and print a salary report.
set serveroutput on;
declare
    v_high_count   number := 0;
    v_avg_sal      number := 0;
    v_count        number := 0;
    v_max_sal      number := -1;
    v_emp_name     varchar2(100);
    v_salary       employees.salary%type;
    v_total_sal    number := 0;
    v_highest_name varchar2(100) := 'N/A';
    cursor c_emp is
        select first_name || ' ' || last_name as emp_name, salary
        from employees
        where department = 'Computer Science';
    v_low_count    number := 0;
begin
    open c_emp;
    loop
        fetch c_emp into v_emp_name, v_salary;
        exit when c_emp%notfound;
        
        v_count := v_count + 1;
        v_total_sal := v_total_sal + v_salary;
        
        if v_salary > 75000 then
            v_high_count := v_high_count + 1;
        elsif v_salary < 65000 then
            v_low_count := v_low_count + 1;
        end if;

        if v_salary > v_max_sal then
            v_max_sal := v_salary;
            v_highest_name := v_emp_name;
        end if;
    end loop;
    close c_emp;
    if v_count > 0 then
        v_avg_sal := v_total_sal / v_count;
    end if;
    dbms_output.put_line('===== Computer Science Salary Report =====');
    dbms_output.put_line('Total Employees: ' || v_count);
    dbms_output.put_line('Total Salary Bill: RWF ' || to_char(v_total_sal, '999,999'));
    dbms_output.put_line('Average Salary: RWF ' || to_char(v_avg_sal, '999,999'));
    dbms_output.put_line('High Earners (>75k): ' || v_high_count);
    dbms_output.put_line('Low Earners (<65k): ' || v_low_count);
    dbms_output.put_line('Highest Paid: ' || v_highest_name || ' - RWF ' || to_char(v_max_sal, '999,999'));
    dbms_output.put_line('==========================================');
end;

-- Section E3: for Loop - Academic Performance Table
-- Student: SINABAJIJE David | ID: 27855
-- ===========================================
-- Uses a for loop over student IDs 1001-1010 with case statements for performance and course load labels.
set serveroutput on;
declare
    v_total_printed   number := 0;
    v_last_name       students.last_name%type;
    v_magna_count     number := 0;
    v_enroll_count    number;
    v_prob_count      number := 0;
    v_perf_label      varchar2(30);
    v_sat_count       number := 0;
    v_first_name      students.first_name%type;
    v_gpa             students.gpa%type;
    v_summa_count     number := 0;
    v_load_label      varchar2(30);
    v_cum_count       number := 0;
begin
    dbms_output.put_line('ID    | Student Name        | GPA  | Performance Label  | Course Load');
    dbms_output.put_line('--------------------------------------------------------------------');

    for i in 1001..1010 loop
        begin
            select first_name, last_name, nvl(gpa, 0.0)
            into v_first_name, v_last_name, v_gpa
            from students
            where student_id = i;

            select count(*)
            into v_enroll_count
            from enrollments
            where student_id = i;

            if v_gpa >= 3.9 then
                v_perf_label := 'Summa Cum Laude'; v_summa_count := v_summa_count + 1;
            elsif v_gpa >= 3.7 then
                v_perf_label := 'Magna Cum Laude'; v_magna_count := v_magna_count + 1;
            elsif v_gpa >= 3.5 then
                v_perf_label := 'Cum Laude'; v_cum_count := v_cum_count + 1;
            elsif v_gpa >= 3.0 then
                v_perf_label := 'Satisfactory'; v_sat_count := v_sat_count + 1;
            else
                v_perf_label := 'Probation'; v_prob_count := v_prob_count + 1;
            end if;

            if v_enroll_count <= 1 then
                v_load_label := 'Under-enrolled';
            elsif v_enroll_count <= 3 then
                v_load_label := 'Normal Load';
            else
                v_load_label := 'Full Load';
            end if;

            v_total_printed := v_total_printed + 1;
            dbms_output.put_line('ID:' || i || ' | ' || rpad(v_first_name || ' ' || v_last_name, 17) || ' | GPA:' || to_char(v_gpa, '9.9') || ' | ' || rpad(v_perf_label, 18) || ' | ' || v_load_label);
        exception
            when no_data_found then null;
        end;
    end loop;

    dbms_output.put_line('--------------------------------------------------------------------');
    dbms_output.put_line('Total Students Printed: ' || v_total_printed);
    dbms_output.put_line('Summa Cum Laude: ' || v_summa_count);
    dbms_output.put_line('Magna Cum Laude: ' || v_magna_count);
    dbms_output.put_line('Cum Laude: ' || v_cum_count);
    dbms_output.put_line('Satisfactory: ' || v_sat_count);
    dbms_output.put_line('Probation: ' || v_prob_count);
end;


-- Section F1: Combined Challenge - Employee Profile Report (Tom Engineer)
-- Student: SINABAJIJE David | ID: 27855
-- ===========================================
-- Combines %rowtype, if/elsif/else, case, and a for loop to generate a complete employee profile report.
set serveroutput on;
declare
    v_pay_grade      number;
    v_years_service  number;
    v_raise_status   varchar2(50);
    v_service_status varchar2(30);
    v_dept_max_sal   number := 0;
    v_prop_salary    number;
    v_colleagues     number := 0;
    v_earn_more      number := 0;
    v_emp            employees%rowtype;
begin
    
    select *
    into v_emp
    from employees
    where employee_id = 5;

    v_years_service := round(months_between(sysdate, v_emp.hire_date) / 12, 1);

    if v_years_service < 2 then 
        v_service_status := 'Probationary';
    elsif v_years_service <= 5 then 
        v_service_status := 'Confirmed';
    else 
        v_service_status := 'Senior Staff';
    end if;

    v_pay_grade := case 
        when v_emp.salary < 50000 then 1
        when v_emp.salary BETWEEN 50000 and 69999 then 2
        when v_emp.salary BETWEEN 70000 and 89999 then 3
        when v_emp.salary BETWEEN 90000 and 119999 then 4
        else 5
    end;

    if v_years_service > 3 and v_emp.salary < 85000 then
        v_raise_status := 'Raise recommended';
        v_prop_salary := v_emp.salary * 1.10;
    else
        v_raise_status := 'No raise due';
        v_prop_salary := v_emp.salary;
    end if;
    
    for rec in (select employee_id, salary from employees where department = v_emp.department) loop
        if rec.employee_id != v_emp.employee_id then
            v_colleagues := v_colleagues + 1;
            if rec.salary > v_emp.salary then 
                v_earn_more := v_earn_more + 1; 
            end if;
        end if;

        if rec.salary > v_dept_max_sal then 
            v_dept_max_sal := rec.salary; 
        end if;
    end loop;
    dbms_output.put_line('========================================');
    dbms_output.put_line('EMPLOYEE PROFILE REPORT');
    dbms_output.put_line('AUCA Staff Records System');
    dbms_output.put_line('========================================');
    dbms_output.put_line('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name || ' (ID: ' || v_emp.employee_id || ')');
    dbms_output.put_line('Department: ' || v_emp.department);
    dbms_output.put_line('Job Title: ' || v_emp.job_title);
    dbms_output.put_line('Hire Date: ' || to_char(v_emp.hire_date, 'DD-MON-YY') || ' | Years of Service: ' || v_years_service);
    dbms_output.put_line('Service Status: ' || v_service_status);
    dbms_output.put_line('----------------------------------------');
    dbms_output.put_line('Salary: RWF ' || to_char(v_emp.salary, '999,999') || ' | Pay Grade: ' || v_pay_grade);
    dbms_output.put_line('Raise Status: ' || v_raise_status);
    dbms_output.put_line('Proposed Salary: RWF ' || to_char(v_prop_salary, '999,999'));
    dbms_output.put_line('----------------------------------------');
    dbms_output.put_line('Dept. Colleagues: ' || v_colleagues);
    dbms_output.put_line('Dept. Highest Salary: RWF ' || to_char(v_dept_max_sal, '999,999'));
    dbms_output.put_line('Colleagues Earning More: ' || v_earn_more);
    dbms_output.put_line('========================================');
end;


-- Section G1: Plain SQL Query (E2 Equivalence)
-- Student: SINABAJIJE David | ID: 27855
-- ===========================================
-- A plain SQL query to output the same figures as the E2 report.
select 
    count(*) as total_employees,
    sum(salary) as total_salary_bill,
    round(avg(salary), 2) as average_salary,
    sum(case when salary > 75000 then 1 else 0 end) as high_earners,
    sum(case when salary < 65000 then 1 else 0 end) as low_earners,
    max(salary) as highest_paid_salary
from employees
where department = 'Computer Science';
