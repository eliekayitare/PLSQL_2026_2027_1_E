


-- ===========================================
-- TASK A1: USE LEFT JOIN AND SCORRELATED SUBQUERY
-- Student: Uwimpuhwe Luce Clemence | ID: 20251IMA036
-- ===========================================
--Comment:i used a left join to join the department table to employees table so we can see department with no employees then a subquerry for the course count.
set serveroutput on
select d.department_name, d.location, count(e.employee_id) as employee_count,sum(e.salary) as total_salary_bill, round(avg(e.salary), 2) as average_salary, (select count(*) from courses c where c.department=d.department_name) as course_count
from departments d
left join employees e on e.department=d.department_name
group by d.department_name, d.location
order by total_salary_bill desc;


-- ===========================================
-- TASK A2: GROUP BY AND HAVING
-- Student: Uwimpuhwe Luce Clemence | ID: 20251IMA036
-- ===========================================
--Comment:i used join to join the departments table to employees table, group by to group rows within the departments and having to filter those rows after grouping them to get the one with the total salary bill above average.
set serveroutput on
select d.department_name, d.budget, sum(e.salary) as total_salary_bill,sum(e.salary)-d.budget as amount_over_budget 
from departments d 
join employees e on d.department_name=e.department
group by d.department_name, d.budget
having sum(e.salary)>d.budget;


-- ===========================================
-- TASK B1: declaring 4 variables and prinitng them
-- Student: Uwimpuhwe Luce Clemence | ID: 20251IMA036
-- ===========================================
--Comment: i used an if condition for when the credits are greater or more than 3 to print true else false.
set serveroutput on
declare
v_course varchar2(100):='Database Management Systems';
v_credits number(1):= 4;
v_semester_start date := DATE '2024-09-01';
v_heavy boolean;
v_heavy_course varchar2(10);
begin
v_heavy:= (v_credits>=3);
if v_heavy then
v_heavy_course:='TRUE';
else
v_heavy_course:='FALSE';
end if;
dbms_output.put_line('course: ' ||v_course);
dbms_output.put_line('credits: ' ||v_credits);
dbms_output.put_line('semester start: ' ||to_char(v_semester_start, 'dd-mon-yy'));
dbms_output.put_line('heavy course: ' ||v_heavy_course);
end;
/


-- ===========================================
-- TASK B2: using select into and variables declared eith %type
-- Student: Uwimpuhwe Luce Clemence | ID: 20251IMA036
-- ===========================================
--Comment: i used the %type so that the variables declared are the same type as the one in the database, if function in order to get where the courses are 25 or below and an exception for when the 110 id is not found.
set serveroutput on
declare
v_course_name courses.course_name%type;
v_instructor courses.instructor%type;
v_credits courses.credits%type;
v_max_students courses.max_students%type;

begin
select course_name, instructor, credits, max_students into v_course_name, v_instructor, v_credits, v_max_students
from courses
where course_id=110;
dbms_output.put_line (v_course_name);
dbms_output.put_line (v_instructor);
dbms_output.put_line (v_credits);
dbms_output.put_line (v_max_students);

if v_max_students<=25 then
dbms_output.put_line ('limited seats available!');
end if; 

exception
when no_data_found then
dbms_output.put_line ('no matching id found');

end;
/


-- ===========================================
-- TASK B3: Declare a variable of type employees%ROWTYPE and fetch the full row for employee_id 22.
-- Student: Uwimpuhwe Luce Clemence | ID: 20251IMA036
-- ===========================================
--Comment: i used %rowtype in order to declare one variable that will hold all selected columns we want to fetch to match their data type, extract to get the year in which the employee was hired in, trunc, months_between and sysdate to calculate the number of years she complted or worked in the company.
set serveroutput on
declare
v_employee employees%rowtype;
v_hire_year number;
v_years_worked number ;
begin
select * into v_employee
from employees
where employee_id=22;
v_hire_year :=extract(year from v_employee.hire_date);
v_years_worked := trunc(months_between(sysdate, v_employee.hire_date)/12);
dbms_output.put_line(v_employee.first_name|| ' ' ||v_employee.last_name);
dbms_output.put_line(v_employee.department);
dbms_output.put_line(v_employee.salary);
dbms_output.put_line(v_hire_year);
dbms_output.put_line(v_years_worked);
end;
/


-- ===========================================
-- TASK C1: employee commission checker
-- Student: Uwimpuhwe Luce Clemence | ID: 20251IMA036
-- ===========================================
--Comment: i used if/elsif/else for the conditions given in the question so that they are met when fetching the employee with id=1
set serveroutput on
declare
v_full_name varchar2(50);
v_salary number;
v_commission_pct number;
v_total_potential_earnings number;

begin
select first_name ||' '|| last_name, salary, commission_pct into v_full_name, v_salary, v_commission_pct
from employees
where employee_id=1;

v_total_potential_earnings:=v_salary+(v_salary*nvl(v_commission_pct,0));
dbms_output.put_line('employee: ' || v_full_name);
dbms_output.put_line ('total potential earnings: ' || to_char(v_total_potential_earnings));

if v_commission_pct is not null and v_salary>80000 then
dbms_output.put_line('high-value manager with commission');
elsif v_commission_pct is not null and v_salary<=80000 then
dbms_output.put_line('manager with commission, standard tier');
elsif v_commission_pct is null and v_salary>90000 then
dbms_output.put_line('senior employee, consider adding a commission incentive');
else
dbms_output.put_line('standard employee profile');
end if;

exception
when no_data_found then
dbms_output.put_line ('employee_id 1 not found');
end;
/


-- ===========================================
-- TASK C2: course availability check
-- Student: Uwimpuhwe Luce Clemence | ID: 20251IMA036
-- ===========================================
--Comment: i used a join to join the courses table to enrollments table in order to get the number of those currently enrolled, if/elsif/else for the condition given in the question.
set serveroutput on
declare 
v_course_name courses.course_name%type;
v_max_students courses.max_students%type;
v_availability_status varchar2(50);
v_current_enrolled number;

begin
select c.course_name, c.max_students, count(e.course_id) into v_course_name, v_max_students, v_current_enrolled
from courses c
join enrollments e on c.course_id=e.course_id
where c.course_id=103
group by c.course_name, c.max_students;

if v_current_enrolled<v_max_students * 0.5 then
v_availability_status:='open, plenty of seats available';
elsif  v_current_enrolled between v_max_students*0.5 and v_max_students * 0.8 then
v_availability_status:='filling up, limited seats';
elsif v_current_enrolled>v_max_students*0.8 and v_current_enrolled<v_max_students then
v_availability_status:='almost full, enroll soon';
else
v_availability_status:='full, enrollment closed';
end if;

dbms_output.put_line(v_course_name);
dbms_output.put_line('maximum capacity: ' ||v_max_students);
dbms_output.put_line('current enrollment: ' ||v_current_enrolled);
dbms_output.put_line('status: ' ||v_availability_status);
end;
/


-- ===========================================
-- TASK C3: student age check
-- Student: Uwimpuhwe Luce Clemence | ID: 20251IMA036
-- ===========================================
--Comment: i used trunc, months_between and sysdate in order to get the age of the student, if/elsif/else to determine if the student is matrue, traditional or a minor and another if to determine which cohort he is in.
set serveroutput on
declare
v_student students%rowtype;
v_age number;
v_enroll_year number;

begin
select * into v_student 
from students 
where student_id=1020;

v_age:= trunc(months_between(sysdate, v_student.date_of_birth)/12);
dbms_output.put_line(v_student.first_name||' '||v_student.last_name);
dbms_output.put_line('age: ' ||v_age);

if v_age<18 then
dbms_output.put_line('minor student, parent consent required');
elsif v_age between 18 and 25 then
dbms_output.put_line('traditional student age');
else
dbms_output.put_line('mature student, eligible for evening program');
end if;

v_enroll_year:= extract(year from v_student.enrollment_date);

if v_enroll_year=2023 then
dbms_output.put_line('first year cohort (2023)');
else
dbms_output.put_line('joined in ' ||v_enroll_year);
end if;

exception
when no_data_found then
dbms_output.put_line('student id not found');

end;
/


-- ===========================================
-- TASK D1: score to grade conversion
-- Student: Uwimpuhwe Luce Clemence | ID: 20251IMA036
-- ===========================================
--Comment: i used case to convert the score into grades, if to see if the new computed grades matched the stored grades.
set serveroutput on
declare
v_score enrollments.score%type;
v_stored_grade enrollments.grade%type;
v_computed_grade varchar2(30);
begin
select score, grade into v_score, v_stored_grade
from enrollments
where enrollment_id=5;

v_computed_grade:= case 
    when v_score>=90 then 'A'
    when v_score between 80 and 89.99 then 'B'
    when v_score between 70 and 79.99 then 'C'
    when v_score between 60 and 69.99 then 'D'
    when v_score<60 then 'F'
    else 'not yet graded'
    end;

if v_computed_grade=v_stored_grade then
dbms_output.put_line('grade match: yes');
else
dbms_output.put_line('grade match: No (stored' || v_stored_grade || ',computed' || v_computed_grade ||')');
end if;

exception
when no_data_found then
dbms_output.put_line('enrollment_id 5 not found');
end;
/


-- ===========================================
-- TASK D2: department building codes
-- Student: Uwimpuhwe Luce Clemence | ID: 20251IMA036
-- ===========================================
--Comment: i used a simple case in order to give each department abuilding code, a search case in order to classify the bugdet into status.
set serveroutput on
declare
v_department departments%rowtype;
v_building_code varchar2(50);
v_status varchar2(50);
begin
select * into v_department
from departments
where department_name='Computer Science';

v_building_code:= case v_department.department_name
    when 'Computer Science' then 'BLD-CS | ICT Wing'
    when 'Mathematics' then 'BLD-MT | Science Wing'
    when 'Business' then 'BLD-BS | Commerce Wing'
    when 'Engineering' then 'BLD-EN | Technical Wing'
    when 'Psychology' then 'BLD-PS | Humanities Wing'
    else 'BLD-GN | General Wing'
end;
dbms_output.put_line(v_department.department_name);
dbms_output.put_line(v_building_code);
v_status:= case
    when v_department.budget>600000 then 'Well Funded'
    when v_department.budget between 400000 and 600000 then 'Adequately Funded'
    else 'Underfunded'
    end;
dbms_output.put_line('status: ' ||v_status);
end;
/


-- ===========================================
-- TASK D3: job title rank
-- Student: Uwimpuhwe Luce Clemence | ID: 20251IMA036
-- ===========================================
--Comment: i used search case in order to assign ranks and rank titles to employees based on their job title'
set serveroutput on
declare
v_employee employees%rowtype;
v_rank varchar2(30);
v_rank_title varchar2(50);

begin
select * into v_employee
from employees
where employee_id=14;

case
    when v_employee.job_title='Full Professor' then
    v_rank:='Rank 1';
    v_rank_title:='Senior Academic';
    when v_employee.job_title='Associate Professor' then
    v_rank:='Rank 2';
    v_rank_title:='Mid Academic';
    when v_employee.job_title='Assistant Professor' then
    v_rank:='Rank 3';
    v_rank_title:='Junior Academic';
    when v_employee.job_title like '%Developer%' or v_employee.job_title like '%Engineer%' then
    v_rank:='Rank 4';
    v_rank_title:='Technical Staff';
    when v_employee.job_title like '%Admin%' or v_employee.job_title like '%Coordinator%' then
    v_rank:='Rank 5';
    v_rank_title:='Administrative Staff';
    else
    v_rank:='Rank 6';
    v_rank_title:='General Staff';
    end case;
    
dbms_output.put_line(v_employee.first_name||' '||v_employee.last_name);
dbms_output.put_line(v_employee.job_title);
dbms_output.put_line('rank number: ' ||v_rank);
dbms_output.put_line('rank title: ' ||v_rank_title);
dbms_output.put_line('salary: ' ||v_employee.salary);

exception
when no_data_found then
dbms_output.put_line('employee id 14 not found');

end;
/


-- ===========================================
-- TASK E1: basic loop: tuition fee calculator
-- Student: Uwimpuhwe Luce Clemence | ID: 20251IMA036
-- ===========================================
--Comment: used a simple loop to display the required outputs from the question.
set serveroutput on
declare
v_course_id courses.course_id%type :=101;
v_course_name courses.course_name%type;
v_credits courses.credits%type;
v_total_credits number:=0;
v_total_cost number:=0;
c_cost_per_credit constant number:=150000;

begin
loop
exit when v_total_credits>=15;

begin
select course_name, credits into v_course_name, v_credits
from courses
where course_id=v_course_id;
exception
when no_data_found then exit;
end;

v_total_credits:=v_total_credits + v_credits;
v_total_cost:=v_total_cost + v_credits * c_cost_per_credit;
dbms_output.put_line('added: ' ||v_course_name || '(' ||v_credits || ')' ||'| total:' ||v_total_credits|| 'credits' || '|RWF' || (v_credits*c_cost_per_credit));
v_course_id:= v_course_id+1;
end loop;

dbms_output.put_line('----------------------------------');
dbms_output.put_line('total credits: ' || v_total_credits);
dbms_output.put_line('total cost: ' || v_total_cost);
dbms_output.put_line('average cost per credit: RWF '|| v_total_cost/v_total_credits);

end;
/


-- ===========================================
-- TASK E2: while loop: department salary report.
-- Student: Uwimpuhwe Luce Clemence | ID: 20251IMA036
-- ===========================================
--Comment: used a while loop to process every employee in the Computer Science department.add to the total salary, count high earners, low earners and track the highestpaid employee. 
set serveroutput on
declare 
type t_emp_rec is record (
emp_id employees.employee_id%type,
full_name varchar2(100),
salary employees.salary%type);
type t_emp_tab is table of t_emp_rec index by pls_integer;

v_emps         t_emp_tab;
  v_idx          pls_integer:= 1;
  v_count        pls_integer := 0;  
  v_total_emp    number := 0;
  v_total_salary number := 0;
  v_avg_salary   number;
  v_high_earners number := 0;
  v_low_earners  number := 0;
  v_highest_paid varchar2(100);
  v_highest_sal  number := 0;

begin
for r in (select employee_id, first_name|| ' ' || last_name as full_name, salary
from employees
where department='Computer Science')

loop
v_count:=v_count+1;
v_emps(v_count).emp_id    := r.employee_id;
v_emps(v_count).full_name := r.full_name;
v_emps(v_count).salary    := r.salary;
end loop;

while v_idx <= v_count loop
v_total_emp    := v_total_emp + 1;
v_total_salary := v_total_salary + v_emps(v_idx).salary;

if v_emps(v_idx).salary > 75000 then
      v_high_earners := v_high_earners + 1;
    elsif v_emps(v_idx).salary < 65000 then
      v_low_earners := v_low_earners + 1;
    end if;
    
if v_emps(v_idx).salary > v_highest_sal then
      v_highest_sal  := v_emps(v_idx).salary;
      v_highest_paid := v_emps(v_idx).full_name;
    end if;

 v_idx := v_idx + 1;
  end loop;

if v_total_emp > 0 then
    v_avg_salary := v_total_salary / v_total_emp;
  else
    v_avg_salary := 0;
  end if;

dbms_output.put_line('===== Computer Science Salary Report =====');
dbms_output.put_line('Total Employees: ' || v_total_emp);
dbms_output.put_line('Total Salary Bill: RWF ' || v_total_salary);
dbms_output.put_line('Average Salary: RWF ' || ROUND(v_avg_salary, 2));
dbms_output.put_line('High Earners (>75k): ' || v_high_earners);
dbms_output.put_line('Low Earners (<65k): '  || v_low_earners);
dbms_output.put_line('Highest Paid: ' || v_highest_paid|| ' - RWF ' || v_highest_sal);
dbms_output.put_line('==========================================');

end;
/


-- ===========================================
-- TASK E3: FOR Loop: Academic Performance Table.
-- Student: Uwimpuhwe Luce Clemence | ID: 20251IMA036
-- ===========================================
--Comment: used for loop over students id 1001 to 1010, case to assign perfomance titles.
set serveroutput on
declare
  v_gpa     students.gpa%type;
  v_first   students.first_name%type;
  v_last    students.last_name%type;
  v_enrolls number;
  v_perf    varchar2(30);
  v_load    varchar2(20);
  
   v_printed number := 0;
  v_summa  number := 0;
  v_magna number := 0;
  v_cum    number := 0;
  v_satis   number := 0;
  v_prob   number:= 0;
  
  begin 
  for i in 1001 .. 1010 loop
   begin 
   select first_name, last_name, gpa into v_first, v_last, v_gpa
   from students
   where student_id=i;
   
   select count(*) into v_enrolls
   from enrollments
   where student_id=i;
   
   v_perf := case
                 when v_gpa >= 3.9 then 'Summa Cum Laude'
                  when v_gpa >= 3.7 then 'Magna Cum Laude'
                  when v_gpa >= 3.5 then 'Cum Laude'
                  when v_gpa >= 3.0 then 'Satisfactory'
                  else 'Probation'
                end;
v_load := case
            when v_enrolls between 0 and 1 then 'Under-enrolled'
            when v_enrolls between 2 and 3 then 'Normal Load'
            else 'Full Load'
             end;
dbms_output.put_line('id:' || i || ' | ' || v_first || ' ' || v_last || ' | gpa:' || v_gpa || ' | ' || v_perf || ' | ' || v_load);
v_printed := v_printed + 1;
      if    v_perf = 'Summa Cum Laude' then v_summa := v_summa + 1;
      elsif v_perf = 'Magna Cum Laude' then v_magna := v_magna + 1;
      elsif v_perf = 'Mum Laude'       then v_cum   := v_cum + 1;
      elsif v_perf = 'Satisfactory'    then v_satis := v_satis + 1;
      else  
      v_prob  := v_prob + 1;
      end if;

exception
when no_data_found then
dbms_output.put_line('id:' || i || ' not found.');
end;
end loop;

dbms_output.put_line('---------------');
dbms_output.put_line('students printed: ' || v_printed);
dbms_output.put_line('Summa Cum Laude: '  || v_summa);
dbms_output.put_line('Magna Cum Laude: '  || v_magna);
dbms_output.put_line('Cum Laude: '        || v_cum);
dbms_output.put_line('Satisfactory: '     || v_satis);
dbms_output.put_line('Probation: '        || v_prob);
end;
/


-- ===========================================
-- TASK F1: Combined Challenge
-- Student: Uwimpuhwe Luce Clemence | ID: 20251IMA036
-- ===========================================
set serveroutput on
declare
v_emp  employees%rowtype;
v_years_service  number;
v_service_status varchar2(30);
v_pay_grade      number;
v_raise_status   varchar2(40);
v_proposed       number;
v_colleagues     number := 0;
v_dept_highest   number := 0;
v_higher_count   number := 0;
begin
-- step 1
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

-- step 2
v_pay_grade := case
    when v_emp.salary < 50000  then 1
    when v_emp.salary < 70000  then 2
    when v_emp.salary < 90000  then 3
    when v_emp.salary < 120000 then 4
    else 5
    end;

if v_years_service > 3 and v_emp.salary < 85000 then
v_raise_status := 'Raise recommended';
 v_proposed     := v_emp.salary * 1.10;
  else
 v_raise_status := 'No raise due';
 v_proposed     := v_emp.salary;
end if;

-- step 3: 
  for r in (select employee_id, salary
    from employees
    where department = v_emp.department and employee_id <> v_emp.employee_id)
  loop
v_colleagues := v_colleagues + 1;

if r.salary > v_dept_highest then
v_dept_highest := r.salary;
end if;

if r.salary > v_emp.salary then
v_higher_count := v_higher_count + 1;
end if;
end loop;

-- step 4
dbms_output.put_line('EMPLOYEE PROFILE REPORT');
dbms_output.put_line('AUCA STAFF Records System');
dbms_output.put_line('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name || ' (ID: ' || v_emp.employee_id || ')');
dbms_output.put_line('Department: ' || v_emp.department);
dbms_output.put_line('Job Title: ' || v_emp.job_title);
dbms_output.put_line('Hire Date: ' || to_char(v_emp.hire_date, 'DD-MON-YY') || ' | Years of Service: ' || v_years_service);
dbms_output.put_line('Service Status: ' || v_service_status);
dbms_output.put_line('Salary: RWF ' || v_emp.salary || ' | Pay Grade: ' || v_pay_grade);
dbms_output.put_line('Raise Status: '  || v_raise_status);
dbms_output.put_line('Proposed Salary: RWF ' || v_proposed);
dbms_output.put_line('Dept. Colleagues: ' || v_colleagues);
dbms_output.put_line('Dept. Highest Salary: RWF ' || v_dept_highest);
dbms_output.put_line('Colleagues Earning More: ' || v_higher_count);

exception
  when no_data_found then
    dbms_output.put_line('Employee_id 5 not found.');
end;
/


