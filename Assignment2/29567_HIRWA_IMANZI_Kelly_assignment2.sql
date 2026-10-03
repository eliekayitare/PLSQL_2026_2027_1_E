-- ===========================================
-- TASK A1(a): Department Summary (LEFT JOIN + Correlated Subquery)
-- Student: Hirwa Imanzi  Kelly | ID: 29567
-- ===========================================
select 
    d.department_name,
    d.location,
    count(e.employee_id)                          as num_employees,
    nvl(sum(e.salary), 0)                          as total_salary_bill,
    nvl(round(avg(e.salary), 2), 0)                as avg_salary,
    (select count(*) 
     from courses c 
     where c.department = d.department_name)       as num_courses
from departments d
left join employees e on e.department = d.department_name
group by d.department_name, d.location
order by total_salary_bill desc;

-- ===========================================
-- TASK A1(b): Over-Budget Departments (HAVING)
-- Student: Hirwa Imanzi Kelly | ID: 29567
-- ===========================================
select 
    d.department_name,
    d.budget,
    sum(e.salary)              as total_salary_bill,
    sum(e.salary) - d.budget   as amount_over_budget
from departments d
join employees e on e.department = d.department_name
group by d.department_name, d.budget
having sum(e.salary) > d.budget
order by amount_over_budget desc;

set serveroutput on;
-- ===========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: Hirwa Imanzi Kelly | ID: 29567
-- ===========================================
declare
    v_course_name   varchar2(100) := 'Database Management Systems';
    v_credits       number(1)     := 4;
    v_start_date    date          := date '2024-09-01';
    v_is_heavy      boolean;
    v_heavy_text    varchar2(5);
begin
    v_is_heavy := (v_credits >= 3);
    
    if v_is_heavy then
        v_heavy_text := 'TRUE';
    else
        v_heavy_text := 'FALSE';
    end if;

    dbms_output.put_line('Course: ' || v_course_name);
    dbms_output.put_line('Credits: ' || v_credits);
    dbms_output.put_line('Semester Start: ' || to_char(v_start_date, 'DD-MON-YY'));
    dbms_output.put_line('Heavy Course: ' || v_heavy_text);
end;
/

-- ===========================================
-- TASK B2: SELECT INTO with %TYPE
-- Student: Hirwa Imanzi  Kelly | ID: 29567
-- ===========================================
declare
    v_course_name   courses.course_name%type;
    v_instructor    courses.instructor%type;
    v_credits       courses.credits%type;
    v_max_students  courses.max_students%type;
begin
    select course_name, instructor, credits, max_students
    into   v_course_name, v_instructor, v_credits, v_max_students
    from   courses
    where  course_id = 110;

    dbms_output.put_line('Course: ' || v_course_name);
    dbms_output.put_line('Instructor: ' || v_instructor);
    dbms_output.put_line('Credits: ' || v_credits);
    dbms_output.put_line('Max Students: ' || v_max_students);

    if v_max_students <= 25 then
        dbms_output.put_line('Limited seats available!');
    end if;
end;
/

-- ===========================================
-- TASK B3: %ROWTYPE and Years of Service
-- Student: Hirwa Imanzi Kelly | ID: 29567
-- ===========================================
declare
    v_emp           employees%rowtype;
    v_hire_year     number;
    v_years_worked  number;
begin
    select * into v_emp
    from   employees
    where  employee_id = 22;

    v_hire_year    := extract(year from v_emp.hire_date);
    v_years_worked := trunc(months_between(sysdate, v_emp.hire_date) / 12);

    dbms_output.put_line('Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
    dbms_output.put_line('Department: ' || v_emp.department);
    dbms_output.put_line('Salary: ' || v_emp.salary);
    dbms_output.put_line('Hire Year: ' || v_hire_year);
    dbms_output.put_line('Years Worked: ' || v_years_worked);
end;
/

-- ===========================================
-- TASK C1: Employee Commission Checker
-- Student: Hirwa Imanzi Kelly | ID: 29567
-- ===========================================
declare
    v_emp               employees%rowtype;
    v_total_earnings    number;
begin
    select * into v_emp
    from   employees
    where  employee_id = 1;

    v_total_earnings := v_emp.salary + (v_emp.salary * nvl(v_emp.commission_pct, 0));

    if v_emp.commission_pct is not null and v_emp.salary > 80000 then
        dbms_output.put_line('High-value manager with commission');
    elsif v_emp.commission_pct is not null and v_emp.salary <= 80000 then
        dbms_output.put_line('Manager with commission, standard tier');
    elsif v_emp.commission_pct is null and v_emp.salary > 90000 then
        dbms_output.put_line('Senior employee, consider adding a commission incentive');
    else
        dbms_output.put_line('Standard employee profile');
    end if;

    dbms_output.put_line('Total Potential Earnings: ' || v_total_earnings);
end;
/

-- ===========================================
-- TASK C2: Course Availability Check
-- Student: Hirwa Imanzi  Kelly | ID: 29567
-- ===========================================
declare
    v_course_name    courses.course_name%type;
    v_max_students   courses.max_students%type;
    v_enrolled       number;
begin
    select course_name, max_students
    into   v_course_name, v_max_students
    from   courses
    where  course_id = 103;

    select count(*) into v_enrolled
    from   enrollments
    where  course_id = 103;

    dbms_output.put_line('Course: ' || v_course_name);
    dbms_output.put_line('Max Capacity: ' || v_max_students);
    dbms_output.put_line('Current Enrollment: ' || v_enrolled);

    if v_enrolled < v_max_students * 0.5 then
        dbms_output.put_line('Status: Open, plenty of seats available');
    elsif v_enrolled >= v_max_students * 0.5 and v_enrolled <= v_max_students * 0.8 then
        dbms_output.put_line('Status: Filling up, limited seats');
    elsif v_enrolled > v_max_students * 0.8 and v_enrolled < v_max_students then
        dbms_output.put_line('Status: Almost full, enroll soon');
    else
        dbms_output.put_line('Status: FULL, enrollment closed');
    end if;
end;
/

-- ===========================================
-- TASK C3: Student Age Check
-- Student: Hirwa Imanzi Kelly | ID: 29567
-- ===========================================
declare
    v_student           students%rowtype;
    v_age                number;
begin
    select * into v_student
    from   students
    where  student_id = 1020;

    v_age := trunc(months_between(sysdate, v_student.date_of_birth) / 12);

    dbms_output.put_line('Name: ' || v_student.first_name || ' ' || v_student.last_name);
    dbms_output.put_line('Age: ' || v_age);

    if v_age < 18 then
        dbms_output.put_line('Minor student, parental consent required');
    elsif v_age between 18 and 25 then
        dbms_output.put_line('Traditional student age');
    else
        dbms_output.put_line('Mature student, eligible for the evening program');
    end if;

    if extract(year from v_student.enrollment_date) = 2023 then
        dbms_output.put_line('First-year cohort (2023)');
    else
        dbms_output.put_line('Joined in ' || extract(year from v_student.enrollment_date));
    end if;
end;
/

-- ===========================================
-- TASK D1: Score to Grade Conversion
-- Student: Hirwa  Imanzi Kelly | ID: 29567
-- ===========================================
declare
    v_score           enrollments.score%type;
    v_stored_grade    enrollments.grade%type;
    v_computed_grade  varchar2(20);
begin
    select score, grade
    into   v_score, v_stored_grade
    from   enrollments
    where  enrollment_id = 5;

    case
        when v_score is null then
            v_computed_grade := 'Not yet graded';
        when v_score >= 90 then
            v_computed_grade := 'A';
        when v_score >= 80 then
            v_computed_grade := 'B';
        when v_score >= 70 then
            v_computed_grade := 'C';
        when v_score >= 60 then
            v_computed_grade := 'D';
        else
            v_computed_grade := 'F';
    end case;

    dbms_output.put_line('Score: ' || v_score);
    dbms_output.put_line('Stored Grade: ' || v_stored_grade);
    dbms_output.put_line('Computed Grade: ' || v_computed_grade);

    if v_stored_grade = v_computed_grade then
        dbms_output.put_line('Grade match: YES');
    else
        dbms_output.put_line('Grade match: NO (stored ' || v_stored_grade || ', computed ' || v_computed_grade || ')');
    end if;
end;
/

-- ===========================================
-- TASK D2: Department Building Codes
-- Student: Hirwa Imanzi Kelly | ID: 29567
-- ===========================================
declare
    v_dept            departments%rowtype;
    v_building_code   varchar2(50);
    v_budget_status   varchar2(30);
begin
    select * into v_dept
    from   departments
    where  department_name = 'Computer Science';

    case v_dept.department_name
        when 'Computer Science' then v_building_code := 'BLD-CS | ICT Wing';
        when 'Mathematics'      then v_building_code := 'BLD-MT | Science Wing';
        when 'Business'         then v_building_code := 'BLD-BS | Commerce Wing';
        when 'Engineering'      then v_building_code := 'BLD-EN | Technical Wing';
        when 'Psychology'       then v_building_code := 'BLD-PS | Humanities Wing';
        else v_building_code := 'BLD-GN | General Wing';
    end case;

    v_budget_status := case
        when v_dept.budget > 600000 then 'Well Funded'
        when v_dept.budget between 400000 and 600000 then 'Adequately Funded'
        else 'Underfunded'
    end;

    dbms_output.put_line('Department: ' || v_dept.department_name);
    dbms_output.put_line('Building Code: ' || v_building_code);
    dbms_output.put_line('Budget Status: ' || v_budget_status);
end;
/

-- ===========================================
-- TASK D3: Job Title Rank
-- Student: Hirwa Imanzi Kelly | ID: 29567
-- ===========================================
declare
    v_emp           employees%rowtype;
    v_rank_num      number;
    v_rank_title    varchar2(30);
begin
    select * into v_emp
    from   employees
    where  employee_id = 14;

    case
        when v_emp.job_title = 'Full Professor' then
            v_rank_num := 1; v_rank_title := 'Senior Academic';
        when v_emp.job_title = 'Associate Professor' then
            v_rank_num := 2; v_rank_title := 'Mid Academic';
        when v_emp.job_title = 'Assistant Professor' then
            v_rank_num := 3; v_rank_title := 'Junior Academic';
        when v_emp.job_title like '%Developer%' or v_emp.job_title like '%Engineer%' then
            v_rank_num := 4; v_rank_title := 'Technical Staff';
        when v_emp.job_title like '%Admin%' or v_emp.job_title like '%Coordinator%' then
            v_rank_num := 5; v_rank_title := 'Administrative Staff';
        else
            v_rank_num := 6; v_rank_title := 'General Staff';
    end case;

    dbms_output.put_line('Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
    dbms_output.put_line('Job Title: ' || v_emp.job_title);
    dbms_output.put_line('Rank: ' || v_rank_num || ' - ' || v_rank_title);
    dbms_output.put_line('Salary: ' || v_emp.salary);

    if v_rank_num <= 2 and v_emp.salary < 100000 then
        dbms_output.put_line('Promotion eligible');
    else
        dbms_output.put_line('Not eligible for promotion yet');
    end if;
end;
/

-- ===========================================
-- TASK E1: Basic LOOP - Tuition Fee Calculator
-- Student: Hirwa Imanzi Kelly | ID: 29567
-- ===========================================
declare
    v_course_id       courses.course_id%type := 101;
    v_course_name     courses.course_name%type;
    v_credits         courses.credits%type;
    v_total_credits   number := 0;
    v_total_tuition   number := 0;
    v_tuition_rate    constant number := 150000;
begin
    loop
        select course_name, credits
        into   v_course_name, v_credits
        from   courses
        where  course_id = v_course_id;

        v_total_credits := v_total_credits + v_credits;
        v_total_tuition := v_total_tuition + (v_credits * v_tuition_rate);

        dbms_output.put_line(
            'Added: ' || v_course_name || ' (' || v_credits || ') | Total: ' 
            || v_total_credits || ' credits | RWF ' || v_total_tuition
        );

        exit when v_total_credits >= 15;

        v_course_id := v_course_id + 1;
    end loop;

    dbms_output.put_line('----------------------------------------');
    dbms_output.put_line('Final Total Credits: ' || v_total_credits);
    dbms_output.put_line('Final Total Tuition: RWF ' || v_total_tuition);
    dbms_output.put_line('Average Cost per Credit: RWF ' || round(v_total_tuition / v_total_credits, 2));
end;
/

-- ===========================================
-- TASK E2: WHILE Loop - Department Salary Report
-- Student: Hirwa Imanzi Kelly | ID: 29567
-- ===========================================
declare
    cursor c_emp is
        select employee_id, first_name, last_name, salary
        from   employees
        where  department = 'Computer Science';

    v_emp               c_emp%rowtype;
    v_total_salary       number := 0;
    v_total_employees    number := 0;
    v_high_earners        number := 0;
    v_low_earners         number := 0;
    v_highest_salary      number := 0;
    v_highest_name        varchar2(100);
begin
    open c_emp;
    fetch c_emp into v_emp;

    while c_emp%found loop
        v_total_employees := v_total_employees + 1;
        v_total_salary    := v_total_salary + v_emp.salary;

        if v_emp.salary > 75000 then
            v_high_earners := v_high_earners + 1;
        end if;

        if v_emp.salary < 65000 then
            v_low_earners := v_low_earners + 1;
        end if;

        if v_emp.salary > v_highest_salary then
            v_highest_salary := v_emp.salary;
            v_highest_name   := v_emp.first_name || ' ' || v_emp.last_name;
        end if;

        fetch c_emp into v_emp;
    end loop;
    close c_emp;

    dbms_output.put_line('===== Computer Science Salary Report =====');
    dbms_output.put_line('Total Employees: ' || v_total_employees);
    dbms_output.put_line('Total Salary Bill: RWF ' || v_total_salary);
    dbms_output.put_line('Average Salary: RWF ' || round(v_total_salary / v_total_employees, 2));
    dbms_output.put_line('High Earners (>75k): ' || v_high_earners);
    dbms_output.put_line('Low Earners (<65k): ' || v_low_earners);
    dbms_output.put_line('Highest Paid: ' || v_highest_name || ' - RWF ' || v_highest_salary);
    dbms_output.put_line('==========================================');
end;
/

-- ===========================================
-- TASK E3: FOR Loop - Academic Performance Table
-- Student: Hirwa Imanzi Kelly | ID: 29567
-- ===========================================
declare
    v_name            varchar2(100);
    v_gpa             students.gpa%type;
    v_enrollments     number;
    v_performance     varchar2(30);
    v_load            varchar2(30);

    v_summa           number := 0;
    v_magna           number := 0;
    v_cum             number := 0;
    v_satisfactory    number := 0;
    v_probation       number := 0;
begin
    for v_id in 1001..1010 loop
        select first_name || ' ' || last_name, gpa
        into   v_name, v_gpa
        from   students
        where  student_id = v_id;

        select count(*) into v_enrollments
        from   enrollments
        where  student_id = v_id;

        case
            when v_gpa >= 3.9 then v_performance := 'Summa Cum Laude'; v_summa := v_summa + 1;
            when v_gpa >= 3.7 then v_performance := 'Magna Cum Laude'; v_magna := v_magna + 1;
            when v_gpa >= 3.5 then v_performance := 'Cum Laude'; v_cum := v_cum + 1;
            when v_gpa >= 3.0 then v_performance := 'Satisfactory'; v_satisfactory := v_satisfactory + 1;
            else v_performance := 'Probation'; v_probation := v_probation + 1;
        end case;

        case
            when v_enrollments <= 1 then v_load := 'Under-enrolled';
            when v_enrollments <= 3 then v_load := 'Normal Load';
            else v_load := 'Full Load';
        end case;

        dbms_output.put_line(
            'ID:' || v_id || ' | ' || v_name || ' | GPA:' || v_gpa 
            || ' | ' || v_performance || ' | ' || v_load
        );
    end loop;

    dbms_output.put_line('----------------------------------------');
    dbms_output.put_line('Total Students Printed: 10');
    dbms_output.put_line('Summa Cum Laude: ' || v_summa);
    dbms_output.put_line('Magna Cum Laude: ' || v_magna);
    dbms_output.put_line('Cum Laude: ' || v_cum);
    dbms_output.put_line('Satisfactory: ' || v_satisfactory);
    dbms_output.put_line('Probation: ' || v_probation);
end;
/

-- ===========================================
-- TASK F1: Combined Employee Profile Report
-- Student: Hirwa Imanzi Kelly | ID: 29567
-- ===========================================
declare
    v_emp                employees%rowtype;
    v_years_service      number;
    v_service_status     varchar2(30);
    v_pay_grade           number;
    v_raise_status        varchar2(30);
    v_proposed_salary     number;

    v_colleague_count     number := 0;
    v_highest_in_dept     number := 0;
    v_earning_more        number := 0;
begin
    -- Step 1: Profile
    select * into v_emp
    from   employees
    where  employee_id = 5;

    v_years_service := months_between(sysdate, v_emp.hire_date) / 12;

    if v_years_service < 2 then
        v_service_status := 'Probationary';
    elsif v_years_service <= 5 then
        v_service_status := 'Confirmed';
    else
        v_service_status := 'Senior Staff';
    end if;

    -- Step 2: Salary Analysis
    -- Pay grade bands (my own design):
    -- Grade 1: < 60,000 | Grade 2: 60,000-74,999 | Grade 3: 75,000-89,999
    -- Grade 4: 90,000-104,999 | Grade 5: 105,000+
    v_pay_grade := case
        when v_emp.salary < 60000 then 1
        when v_emp.salary < 75000 then 2
        when v_emp.salary < 90000 then 3
        when v_emp.salary < 105000 then 4
        else 5
    end;

    if v_years_service > 3 and v_emp.salary < 85000 then
        v_raise_status    := 'Raise recommended';
        v_proposed_salary := v_emp.salary * 1.10;
    else
        v_raise_status    := 'No raise due';
        v_proposed_salary := v_emp.salary;
    end if;

    -- Step 3: Department Summary
    for colleague in (
        select salary
        from   employees
        where  department = v_emp.department
        and    employee_id != v_emp.employee_id
    ) loop
        v_colleague_count := v_colleague_count + 1;

        if colleague.salary > v_highest_in_dept then
            v_highest_in_dept := colleague.salary;
        end if;

        if colleague.salary > v_emp.salary then
            v_earning_more := v_earning_more + 1;
        end if;
    end loop;

    -- Step 4: Report
    dbms_output.put_line('========================================');
    dbms_output.put_line(' EMPLOYEE PROFILE REPORT');
    dbms_output.put_line(' AUCA Staff Records System');
    dbms_output.put_line('========================================');
    dbms_output.put_line('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name || ' (ID: ' || v_emp.employee_id || ')');
    dbms_output.put_line('Department: ' || v_emp.department);
    dbms_output.put_line('Job Title: ' || v_emp.job_title);
    dbms_output.put_line('Hire Date: ' || to_char(v_emp.hire_date, 'DD-MON-YY') || ' | Years of Service: ' || round(v_years_service, 1));
    dbms_output.put_line('Service Status: ' || v_service_status);
    dbms_output.put_line('----------------------------------------');
    dbms_output.put_line('Salary: RWF ' || to_char(v_emp.salary, '999,999') || ' | Pay Grade: ' || v_pay_grade);
    dbms_output.put_line('Raise Status: ' || v_raise_status);
    dbms_output.put_line('Proposed Salary: RWF ' || to_char(v_proposed_salary, '999,999'));
    dbms_output.put_line('----------------------------------------');
    dbms_output.put_line('Dept. Colleagues: ' || v_colleague_count);
    dbms_output.put_line('Dept. Highest Salary: RWF ' || to_char(v_highest_in_dept, '999,999'));
    dbms_output.put_line('Colleagues Earning More: ' || v_earning_more);
    dbms_output.put_line('========================================');
end;
/

-- ===========================================
-- TASK G1: Plain SQL - Computer Science Salary Report
-- Student: Hirwa Kelly | ID: 29567
-- ===========================================
with cs_max as (
    select max(salary) as max_sal
    from employees
    where department = 'Computer Science'
)
select
    count(*)                                               as total_employees,
    sum(e.salary)                                          as total_salary_bill,
    round(avg(e.salary), 2)                                as average_salary,
    sum(case when e.salary > 75000 then 1 else 0 end)      as high_earners,
    sum(case when e.salary < 65000 then 1 else 0 end)      as low_earners,
    max(case when e.salary = m.max_sal 
             then e.first_name || ' ' || e.last_name end)  as highest_paid_name,
    m.max_sal                                              as highest_paid_salary
from employees e
cross join cs_max m
where e.department = 'Computer Science'
group by m.max_sal;
