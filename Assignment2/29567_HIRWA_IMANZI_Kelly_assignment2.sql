-- ===========================================
-- TASK A1(a): Department Summary (LEFT JOIN + Correlated Subquery)
-- Student: Hirwa Kelly | ID: 29567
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
-- Student: Hirwa Kelly | ID: 29567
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
-- Student: Hirwa Kelly | ID: 29567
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
-- Student: Hirwa Kelly | ID: 29567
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
-- Student: Hirwa Kelly | ID: 29567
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