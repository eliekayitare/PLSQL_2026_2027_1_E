-- ===============================================================================
-- A1(a): Department report — employees, salary bill, avg salary and course count
-- ===============================================================================
select 
d.department_name,
d.location,
count(e.employee_id) as employee_count,
nvl(sum(e.salary), 0) as total_salary_bill,
nvl(round(avg(e.salary), 2), 0) as avg_salary,
(select count(*)
from courses c
where c.department = d.department_name) as course_count
from departments d
left join employees e on e.department = d.department_name
group by d.department_id, d.department_name, d.location
order by total_salary_bill desc;















-- ===================================================================
-- A1(b): Departments whose total salary bill goes beyond their budget
-- ===================================================================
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
having
sum(e.salary) > d.budget
order by
amount_over_budget desc;











-- ==================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: Regis Ikaze | ID: 28757
-- ==================================
-- Declares four variables, works out whether the course is "heavy",
-- then prints them in the required format. The boolean is converted
-- to text first because dbms_output can't print a boolean directly.

set serveroutput on;

declare
v_course_name varchar2(100) := 'Database Management Systems';
v_credits number(1) := 4;
v_semester_start date := date '2024-09-01';
v_heavy_course boolean;
v_heavy_text varchar2(5);
begin

-- decide if this counts as a heavy course
if v_credits >= 3 then
 v_heavy_course := true;
else
 v_heavy_course := false;
end if;

-- turn the boolean into readable text before printing
if v_heavy_course then
 v_heavy_text := 'TRUE';
else
 v_heavy_text := 'FALSE';
end if;

-- print all four values in the requested layout
dbms_output.put_line('Course: ' || v_course_name);
dbms_output.put_line('Credits: ' || v_credits);
dbms_output.put_line('Semester Start: ' || to_char(v_semester_start, 'DD-MON-YY'));
dbms_output.put_line('Heavy Course: ' || v_heavy_text);
end;
/










-- =========================================
-- TASK B2: SELECT INTO with %TYPE
-- Student: Regis Ikaze | ID: 28757
-- =========================================
-- Fetches one course using %type variables so the
-- data types track the underlying columns automatically. Then prints
-- the details and warns if the course is nearly full.

set serveroutput on;

declare
--copying the exact column types to the variables
v_course_name courses.course_name%type;
v_instructor courses.instructor%type;
v_credits courses.credits%type;
v_max_students courses.max_students%type;
begin

-- pulling the four columns for machine learning into the variables created above
select course_name, instructor, credits, max_students
into v_course_name, v_instructor, v_credits, v_max_students
from   courses
where  course_id = 110;

-- showing the result
dbms_output.put_line('Course: ' || v_course_name);
dbms_output.put_line('Instructor: ' || v_instructor);
dbms_output.put_line('Credits: ' || v_credits);
dbms_output.put_line('Max Students: ' || v_max_students);

-- warn when there are 25 seats or some remaining
if v_max_students <= 25 then
 dbms_output.put_line('Limited seats available!');
end if;
end;
/










-- ================================
-- TASK B3: %ROWTYPE with employees
-- Student: Regis Ikaze | ID: 28757
-- ===============================
-- Fetches amy's full employee row into a %rowtype variable, prints her
-- profile, works out how many complete years she has been with
-- the university.

set serveroutput on;

declare

-- holding the entire employees row in one variable
v_employee employees%rowtype;
v_years_of_service  number;
begin
-- fetching amy's full record (employee 22) into the rowtype variable
select *
into v_employee
from employees
where employee_id = 22;
v_years_of_service := trunc(months_between(sysdate, v_employee.hire_date) / 12);

-- print her profile
dbms_output.put_line('Name: ' || v_employee.first_name || ' ' || v_employee.last_name);
dbms_output.put_line('Department: ' || v_employee.department);
dbms_output.put_line('Salary: ' || v_employee.salary);
dbms_output.put_line('Hire Year: ' || extract(year from v_employee.hire_date));
dbms_output.put_line('Years of Service: ' || v_years_of_service);
end;
/
