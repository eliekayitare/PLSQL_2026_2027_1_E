-- =======================
-- PL/SQL ASSIGNMENT2
-- ======================

SET SERVEROUTPUT ON

-- A.1.a: Department Summary
select d.department_name, d.location,
count(e.employee_id) as number_of_employees, nvl(sum(e.salary), 0) as total_salary_bill,
nvl(round(avg(e.salary), 2), 0) as average_salary,(select count(*)from courses c where c.department = d.department_name) as number_of_courses
from departments d left join employees e on e.department = d.department_name
group by d.department_name, d.location order by total_salary_bill;

-- A.1.b: Departments over Budget
select d.department_name, d.budget,
sum(e.salary) as total_salary_bill,
sum(e.salary) - d.budget as amount_over_budget
from departments d join employees e on e.department = d.department_name
group by d.department_name, d.budget having sum(e.salary) > d.budget;

-- B1: Variables and DBMS_OUTPUT
declare
v_course_name varchar2(100) := 'Database Management Systems';
v_credits number(1) := 4;
v_semester_start date := date '2024-09-01';
v_heavy_course boolean;
begin
if v_credits >= 3 then
v_heavy_course := True;
else
v_heavy_course := False;
end if;
dbms_output.put_line('Course: ' || v_course_name);
dbms_output.put_line('Credits: ' || v_credits);
dbms_output.put_line('Semester Start: ' || to_char(v_semester_start, 'dd-mm-yyyy'));
if v_heavy_course then
dbms_output.put_line('Heavy Course: True');
else
dbms_output.put_line('Heavy Course: False');
end if;
end;
/

-- B2: Select into and %Type
declare
v_course_name courses.course_name%type;
v_instructor courses.instructor%type;
v_credits courses.credits%type;
 v_max_students courses.max_students%type;
begin
select course_name, instructor, credits, max_students
into v_course_name, v_instructor, v_credits, v_max_students
from courses
where course_id = 110;
dbms_output.put_line('Course: ' || v_course_name);
dbms_output.put_line('Instructor: ' || v_instructor);
dbms_output.put_line('Credits: ' || v_credits);
dbms_output.put_line('Maximum Students: ' || v_max_students);
if v_max_students <= 25 then
dbms_output.put_line('Limited seats available!');
end if;
end;
/

-- B3: %RowType
declare
v_employee employees%rowtype;
v_years number;
begin
select * into v_employee
from employees
where employee_id = 22;
v_years := trunc(months_between(sysdate, v_employee.hire_date) / 12);
dbms_output.put_line('Full Name: ' || v_employee.first_name || ' ' || v_employee.last_name);
dbms_output.put_line('Department: ' || v_employee.department);
dbms_output.put_line('Salary: RWF ' || to_char(v_employee.salary, '999,999'));
dbms_output.put_line('Hire Year: ' || extract(YEAR FROM v_employee.hire_date));
dbms_output.put_line('Complete Years Worked: ' || v_years);
end;
/

-- C1: Employee Commission Checker
declare
v_salary employees.salary%type;
v_commission employees.commission_pct%type;
v_total_earnings number;
begin
select salary, commission_pct into v_salary, v_commission
from employees
where employee_id = 1;
if v_commission is not null and v_salary > 80000 then
dbms_output.put_line('High-value manager with commission');
elsif v_commission is not null and v_salary <= 80000 then
dbms_output.put_line('Manager with commission, standard tier');
elsif v_commission is not null and v_salary > 90000 then
dbms_output.put_line('Senior employee, consider adding a commission incentive');
else
dbms_output.put_line('Standard employee profile');
end if;
v_total_earnings :=
v_salary + (v_salary * nvl(v_commission, 0));
dbms_output.put_line('Total Potential Earnings: RWF ' || to_char(v_total_earnings, '999,999.99'));
end;
/

--C2: Course Availability
declare
v_course_name courses.course_name%type;
v_max_students courses.max_students%type;
v_enrolled number;
begin
select course_name, max_students into v_course_name, v_max_students
from courses
where course_id = 103;

select count(*) into v_enrolled
from enrollments
where course_id = 103;
dbms_output.put_line('Course: ' || v_course_name);
dbms_output.put_line('Maximum Capacity: ' || v_max_students);
dbms_output.put_line('Current Enrollment: ' || v_enrolled);
if v_enrolled < v_max_students * 0.5 then
dbms_output.put_line('Availability: Open, plenty of seats available');
elsif v_enrolled <= v_max_students * 0.8 then
dbms_output.put_line('Availability: Filling up, limited seats');
elsif v_enrolled < v_max_students then
dbms_output.put_line('Availability: Almost full, enroll soon');
else
dbms_output.put_line('Availability: FULL, enrollment closed');
end if;
end;
/

-- C3: Student Age Check
declare
v_date_of_birth students.date_of_birth%type;
v_enrollment_date students.enrollment_date%type;
v_age number;
v_year number;
begin
select date_of_birth, enrollment_date into v_date_of_birth, v_enrollment_date
from students
where student_id = 1020;
v_age := trunc (months_between(sysdate, v_date_of_birth) / 12);
dbms_output.put_line('Age: ' || v_age);
if v_age < 18 then
dbms_output.put_line('Minor student, parental consent required');
elsif v_age <= 25 then
dbms_output.put_line('Traditional student age');
else
dbms_output.put_line('Mature student, eligible for the evening program');
end if;
if extract(year from v_enrollment_date) = 2023 then
dbms_output.put_line('First-year cohort (2023)');
else
v_year := extract(year from v_enrollment_date);
dbms_output.put_line('Joined in ' || v_year);
end if;
end;
/

-- D1: Score to Grade
declare
v_score enrollments.score%type;
v_stored_grade enrollments.grade%type;
v_computed_grade varchar2(20);
begin
select score, grade
into v_score, v_stored_grade
from enrollments
where enrollment_id = 5;
v_computed_grade :=
case
when v_score is null then 'Not yet graded'
when v_score >= 90 then 'A'
when v_score >= 80 then 'B'
when v_score >= 70 then 'C'
when v_score >= 60 then 'D'
else 'F'
end;
dbms_output.put_line('Score: ' || nvl(to_char(v_score), 'NULL'));
dbms_output.put_line('Stored Grade: ' || v_stored_grade);
dbms_output.put_line('Computed Grade: ' || v_computed_grade);
if v_stored_grade = v_computed_grade then
dbms_output.put_line('Grade match: YES');
else
dbms_output.put_line('Grade match: NO (stored ' || v_stored_grade || ', computed ' || v_computed_grade || ')');
end if;
end;
/

-- D2: Department Building Codes
declare
v_department_name departments.department_name%type;
v_budget departments.budget%type;
v_building_code varchar2(50);
v_budget_status varchar2(30);
begin
select department_name, budget into v_department_name, v_budget
from departments
where department_name = 'Computer Science';
v_building_code := 
case v_department_name
when 'Computer Science' then 'BLD-CS | ICT Wing'
when 'Mathematics' then 'BLD-MT | Science Wing'
when 'Business' then 'BLD-BS | Commerce Wing'
when 'Engineering' then 'BLD-EN | Technical Wing'
when 'Psychology' then 'BLD-PS | Humanities Wing'
else 'BLD-GN | General Wing'
end;
v_budget_status :=
case
when v_budget > 600000 then 'Well Funded'
when v_budget >= 400000 then 'Adequately Funded'
else 'Underfunded'
end;
dbms_output.put_line('Department: ' || v_department_name);
dbms_output.put_line('Building Code: ' || v_building_code);
dbms_output.put_line('Budget: RWF ' || TO_CHAR(v_budget, '999,999'));
dbms_output.put_line('Budget Status: ' || v_budget_status);
end;
/

-- D3: Job Title Rank
declare
v_name varchar2(200);
v_job_title employees.job_title%type;
v_salary employees.salary%type;
v_rank number;
v_rank_title varchar2(50);
begin
select first_name || ' ' || last_name, job_title, salary into v_name, v_job_title, v_salary
from employees
where employee_id = 14;
case
when v_job_title = 'Full Professor' then v_rank := 1; v_rank_title := 'Senior Academic';
when v_job_title = 'Associate Professor' then v_rank := 2; v_rank_title := 'Mid Academic';
when v_job_title = 'Assistant Professor' then v_rank := 3; v_rank_title := 'Junior Academic';
when instr(v_job_title, 'Developer') > 0 or instr(v_job_title, 'Engineer') > 0 then
v_rank := 4; v_rank_title := 'Technical Staff';
when instr(v_job_title, 'Admin') > 0 or instr(v_job_title, 'Coordinator') > 0 then
v_rank := 5; v_rank_title := 'Administrative Staff';
else
v_rank := 6; v_rank_title := 'General Staff';
end case;
dbms_output.put_line('Employee: ' || v_name);
dbms_output.put_line('Job Title: ' || v_job_title);
dbms_output.put_line('Rank Number: ' || v_rank);
dbms_output.put_line('Rank Title: ' || v_rank_title);
dbms_output.put_line('Salary: RWF ' || to_char(v_salary, '999,999'));
if v_rank <= 2 and v_salary < 100000 then
dbms_output.put_line('Promotion eligible');
else
dbms_output.put_line('Not eligible for promotion yet');
end if;
end;
/


-- E1: Basic LOOP - Tuition Fee Calculator
declare
v_course_id courses.course_id%type := 101;
v_course_name courses.course_name%type;
v_credits courses.credits%type;
v_total_credits number := 0;
v_total_tuition number := 0;
c_fee_per_credit constant number := 150000;
begin
loop
select course_name, credits into v_course_name, v_credits
from courses
where course_id = v_course_id; 
v_total_credits := v_total_credits + v_credits;
v_total_tuition := v_total_tuition + (v_credits * c_fee_per_credit);
dbms_output.put_line('Added: ' || v_course_name || ' (' || v_credits || ')' || ' | Total: ' || v_total_credits || ' credits | RWF ' ||
to_char(v_total_tuition, '999,999'));
exit when v_total_credits >= 15;
v_course_id := v_course_id + 1;
end loop;
dbms_output.put_line('Final Total Credits: ' || v_total_credits);
dbms_output.put_line('Final Tuition: RWF ' || to_char(v_total_tuition, '999,999'));
dbms_output.put_line('Average Cost Per Credit: RWF ' || to_char(v_total_tuition / v_total_credits, '999,999'));
end;
/

-- E3: FOR Loop - Academic Performance
declare
v_name students.first_name%type;
v_last_name students.last_name%type;
v_gpa students.gpa%type;
v_enrollment_count number;
v_performance varchar2(30);
v_course_load varchar2(30);
v_printed number := 0;
v_summa number := 0;
v_magna number := 0;
v_cum number := 0;
v_satisfactory number := 0;
v_probation number := 0;
begin
for i in 1001..1010 loop
select first_name, last_name, gpa into v_name, v_last_name, v_gpa
from students
where student_id = i;

select count(*) into v_enrollment_count
from enrollments
where student_id = i;
v_performance :=
case
when v_gpa >= 3.9 then 'Summa Cum Laude'
when v_gpa >= 3.7 then 'Magna Cum Laude'
when v_gpa >= 3.5 then 'Cum Laude'
when v_gpa >= 3.0 then 'Satisfactory'
else 'Probation'
end;
v_course_load :=
case
when v_enrollment_count <= 1 then 'Under-enrolled'
when v_enrollment_count <= 3 then 'Normal Load'
else 'Full Load'
end;
if v_gpa >= 3.9 then v_summa := v_summa + 1;
elsif v_gpa >= 3.7 then v_magna := v_magna + 1;
elsif v_gpa >= 3.5 then v_cum := v_cum + 1;
elsif v_gpa >= 3.0 then v_satisfactory := v_satisfactory + 1;
else v_probation := v_probation + 1;
end if;
v_printed := v_printed + 1;
dbms_output.put_line('ID:' || i || ' | ' || v_name || ' ' || v_last_name || ' | GPA:' || to_char(v_gpa, '0.0') ||
' | ' || v_performance || ' | ' || v_course_load);
end loop;
dbms_output.put_line('Students Printed: ' || v_printed);
dbms_output.put_line('Summa Cum Laude: ' || v_summa);
dbms_output.put_line('Magna Cum Laude: ' || v_magna);
dbms_output.put_line('Cum Laude: ' || v_cum);
dbms_output.put_line('Satisfactory: ' || v_satisfactory);
dbms_output.put_line('Probation: ' || v_probation);
end;
/

-- Section F: Combined Employee Profile Report
declare
v_employee employees%rowtype;
v_years_service number;
v_service_status varchar2(30);
v_pay_grade number;
v_raise_status varchar2(50);
v_proposed_salary number;
v_colleagues number := 0;
v_highest_salary number := 0;
v_earning_more number := 0;
begin
------------------------------------------------
-- STEP 1: PROFILE
------------------------------------------------
select * into v_employee
from employees
where employee_id = 5;
v_years_service :=
months_between(sysdate, v_employee.hire_date) / 12;
if v_years_service < 2 then v_service_status := 'Probationary';
elsif v_years_service <= 5 then v_service_status := 'Confirmed';
else v_service_status := 'Senior Staff';
end if;

------------------------------------------------
-- STEP 2: SALARY ANALYSIS
-- Pay Grade:
-- 1 = below 60,000
-- 2 = 60,000 - 74,999
-- 3 = 75,000 - 89,999
-- 4 = 90,000 - 109,999
-- 5 = 110,000 and above
------------------------------------------------
v_pay_grade :=
case
when v_employee.salary < 60000 then 1
when v_employee.salary < 75000 then 2
when v_employee.salary < 90000 then 3
when v_employee.salary < 110000 then 4
else 5
end;
if v_years_service > 3 and v_employee.salary < 85000 then
v_raise_status := 'Raise recommended';
v_proposed_salary :=
v_employee.salary * 1.10;
else v_raise_status := 'No raise due';
v_proposed_salary := v_employee.salary;
end if;

------------------------------------------------
-- STEP 3: DEPARTMENT SUMMARY
------------------------------------------------
for emp in (select employee_id, salary from employees where department = v_employee.department)
loop
if emp.employee_id <> v_employee.employee_id then
v_colleagues := v_colleagues + 1;
if emp.salary > v_employee.salary then
v_earning_more := v_earning_more + 1;
end if;
end if;
if emp.salary > v_highest_salary then
v_highest_salary := emp.salary;
end if;
end loop;

------------------------------------------------
-- STEP 4: REPORT
------------------------------------------------
dbms_output.put_line('========================================');
dbms_output.put_line(' EMPLOYEE PROFILE REPORT');
dbms_output.put_line(' AUCA Staff Records System');
dbms_output.put_line('========================================');
dbms_output.put_line('Employee: ' || v_employee.first_name || ' ' || v_employee.last_name || ' (ID: ' || v_employee.employee_id || ')');
dbms_output.put_line('Department: ' || v_employee.department);
dbms_output.put_line('Job Title: ' || v_employee.job_title);
dbms_output.put_line('Hire Date: ' || to_char(v_employee.hire_date, 'DD-MON-YY') || ' | Years of Service: ' || to_char(v_years_service, '0.0'));
dbms_output.put_line('Service Status: ' || v_service_status);
dbms_output.put_line('----------------------------------------');
dbms_output.put_line('Salary: RWF ' || to_char(v_employee.salary, '999,999') || ' | Pay Grade: ' || v_pay_grade);
dbms_output.put_line('Raise Status: ' || v_raise_status);
dbms_output.put_line('Proposed Salary: RWF ' || to_char(v_proposed_salary, '999,999'));
dbms_output.put_line('----------------------------------------');
dbms_output.put_line('Dept. Colleagues: ' || v_colleagues);
dbms_output.put_line('Dept. Highest Salary: RWF ' || to_char(v_highest_salary, '999,999'));
dbms_output.put_line('Colleagues Earning More: ' || v_earning_more);
dbms_output.put_line('========================================');
end;
/

