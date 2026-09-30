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










-- =========================================
-- TASK C1: Employee Commission Checker
-- Student: Regis Ikaze | ID: 28757
-- =========================================
-- Fetches john manager's row, works out which of four commission
-- profiles he fits and prints his total potential earnings
-- (salary plus commission, treated as 0 when he has no commission).

set serveroutput on;

declare
v_employee employees%rowtype;
v_total_potential  number;
begin

-- fetch john's full record
select *
into v_employee
from employees
where employee_id = 1;

-- total potential earnings
v_total_potential := v_employee.salary + (v_employee.salary * nvl(v_employee.commission_pct, 0));

-- print the result
dbms_output.put_line('Employee: ' || v_employee.first_name || ' ' || v_employee.last_name);

-- four-way decision, checked top to bottom; first match wins
if v_employee.commission_pct is not null and v_employee.salary > 80000 then
 dbms_output.put_line('Status: High-value manager with commission');
elsif v_employee.commission_pct is not null and v_employee.salary <= 80000 then
 dbms_output.put_line('Status: Manager with commission, standard tier');
elsif v_employee.commission_pct is null and v_employee.salary > 90000 then
 dbms_output.put_line('Status: Senior employee, consider adding a commission incentive');
else
 dbms_output.put_line('Status: Standard employee profile');
end if;

-- show the earnings line at the end
dbms_output.put_line('Total Potential Earnings: ' || v_total_potential);
end;
/










-- =========================================
-- TASK C2: Course Availability Check
-- Student: Regis Ikaze | ID: 28757
-- =========================================
-- Counts how many students are enrolled in the PL/SQL course, then
-- decides how full it is against its maximum capacity using a
-- short-circuit if/elsif chain. Prints the course name, capacity,
-- current enrollment and availability status.

set serveroutput on;

declare
v_course    courses%rowtype;
v_enrolled  number;
begin

-- fetch the course details
select *
into v_course
from courses
where  course_id = 103;

-- count the enrollments for this course
select count(*)
into   v_enrolled
from   enrollments
where  course_id = 103;

-- print the course basics
dbms_output.put_line('Course: ' || v_course.course_name);
dbms_output.put_line('Max Capacity: ' || v_course.max_students);
dbms_output.put_line('Currently Enrolled: ' || v_enrolled);

if v_enrolled < v_course.max_students * 0.5 then
 dbms_output.put_line('Status: Open, plenty of seats available');
elsif v_enrolled <= v_course.max_students * 0.8 then
 dbms_output.put_line('Status: Filling up, limited seats');
elsif v_enrolled < v_course.max_students then
 dbms_output.put_line('Status: Almost full, enroll soon');
else
 dbms_output.put_line('Status: FULL, enrollment closed');
end if;
end;
/










-- =========================================
-- TASK C3: Student Age Check
-- Student: Regis Ikaze | ID: 28757
-- =========================================
-- Fetches tom clark's date of birth and enrollment date, works out his
-- age in whole years, then prints an age-based classification and an
-- enrollment-year note using two separate IFs.

set serveroutput on;

declare
v_student students%rowtype;
v_age number;
v_year     number;

begin
-- fetch tom clark's record

select *
into v_student
from students
where student_id = 1020;

v_age := trunc(months_between(sysdate, v_student.date_of_birth) / 12);
v_year := extract(year from v_student.enrollment_date);

 -- print his basic details first
dbms_output.put_line('Student: ' || v_student.first_name || ' ' || v_student.last_name);
dbms_output.put_line('Age: ' || v_age);

if v_age < 18 then
 dbms_output.put_line('Age Category: Minor student, parental consent required');
elsif v_age <= 25 then
 dbms_output.put_line('Age Category: Traditional student age');
else
 dbms_output.put_line('Age Category: Mature student, eligible for the evening program');
end if;

if v_year = 2023 then
 dbms_output.put_line('Enrollment Note: First-year cohort (2023)');
else
 dbms_output.put_line('Enrollment Note: Joined in ' || v_year);
end if;
end;
/










-- =========================================
-- TASK D1: Score to Grade Conversion
-- Student: Regis Ikaze | ID: 28757
-- =========================================
-- Fetches enrollment 5's score and stored grade, works out the letter
-- grade from the score with a searched case, then compares the computed
-- grade to the stored one.

set serveroutput on;

declare

v_enrollment enrollments%rowtype;
v_computed_grade  varchar2(20);

begin

select *
into   v_enrollment
from   enrollments
where  enrollment_id = 5;

v_computed_grade :=
case
 when v_enrollment.score is null then 'Not yet graded'
 when v_enrollment.score >= 90 then 'A'
 when v_enrollment.score >= 80 then 'B'
 when v_enrollment.score >= 70 then 'C'
 when v_enrollment.score >= 60 then 'D'
else 'F'
end;

-- print what we found
dbms_output.put_line('Enrollment ID: ' || v_enrollment.enrollment_id);
dbms_output.put_line('Score: ' || nvl(to_char(v_enrollment.score), 'NULL'));
dbms_output.put_line('Stored Grade: ' || nvl(v_enrollment.grade, 'NULL'));
dbms_output.put_line('Computed Grade: ' || v_computed_grade);

-- compare the computed grade against the stored grade
if v_computed_grade = v_enrollment.grade then
 dbms_output.put_line('Grade match: YES');
else
 dbms_output.put_line('Grade match: NO (stored ' || nvl(v_enrollment.grade, 'NULL') ||
                             ', computed ' || v_computed_grade || ')');
end if;
end;
/











-- =========================================
-- TASK D2: Department Building Codes
-- Student: Regis Ikaze | ID: 28757
-- =========================================
-- Fetches the Computer Science department, uses a simple case to pick
-- a building code from the department name, and a searched case to
-- describe the budget status.

set serveroutput on;

declare

v_dept departments%rowtype;
v_building_code  varchar2(50);
v_budget_status  varchar2(30);

begin

select *
into v_dept
from departments
where department_name = 'Computer Science';

-- simple case: match the department name against known options
v_building_code :=
case v_dept.department_name
 when 'Computer Science' then 'BLD-CS | ICT Wing'
 when 'Mathematics' then 'BLD-MT | Science Wing'
 when 'Business' then 'BLD-BS | Commerce Wing'
 when 'Engineering' then 'BLD-EN | Technical Wing'
 when 'Psychology' then 'BLD-PS | Humanities Wing'
else 'BLD-GN | General Wing'
end;

-- searched case: budget bands are ranges
v_budget_status :=
case
 when v_dept.budget > 600000  then 'Well Funded'
 when v_dept.budget >= 400000 then 'Adequately Funded'
 else 'Underfunded'
end;

dbms_output.put_line('Department: ' || v_dept.department_name);
dbms_output.put_line('Building: ' || v_building_code);
dbms_output.put_line('Budget: ' || v_dept.budget);
dbms_output.put_line('Budget Status: ' || v_budget_status);

end;
/











-- =========================================
-- TASK D3: Job Title Rank
-- Student: Regis Ikaze | ID: 28757
-- =========================================
-- Fetches nina's employee row, works out a rank number from her job
-- title with a searched case, then uses a simple case on that number
-- to get the rank title. Finally checks promotion eligibility.

set serveroutput on;

declare

v_employee employees%rowtype;
v_rank number;
v_rank_title  varchar2(30);

begin

select *
into   v_employee
from   employees
where  employee_id = 14;

v_rank :=
case
 when v_employee.job_title = 'Full Professor' then 1
 when v_employee.job_title = 'Associate Professor' then 2
 when v_employee.job_title = 'Assistant Professor' then 3
 when v_employee.job_title like '%Developer%' or v_employee.job_title like '%Engineer%'                      then 4
 when v_employee.job_title like '%Admin%' or v_employee.job_title like '%Coordinator%'                   then 5
else                                                                  6
end;

v_rank_title :=
case v_rank
 when 1 then 'Senior Academic'
 when 2 then 'Mid Academic'
 when 3 then 'Junior Academic'
 when 4 then 'Technical Staff'
 when 5 then 'Administrative Staff'
else 'General Staff'
end;

dbms_output.put_line('Employee: ' || v_employee.first_name || ' ' || v_employee.last_name);
dbms_output.put_line('Job Title: ' || v_employee.job_title);
dbms_output.put_line('Rank: ' || v_rank);
dbms_output.put_line('Rank Title: ' || v_rank_title);
dbms_output.put_line('Salary: ' || v_employee.salary);

-- promotion check: rank 2 or better AND salary under 100,000
if v_rank <= 2 and v_employee.salary < 100000 then
 dbms_output.put_line('Promotion: Promotion eligible');
else
 dbms_output.put_line('Promotion: Not eligible for promotion yet');
end if;
end;
/











-- =========================================
-- TASK E1: Basic LOOP - Tuition Fee Calculator
-- Student: Regis Ikaze | ID: 28757
-- =========================================
-- Adds courses from id 101 upwards, accumulating credits and tuition,
-- and stops once the running credit total reaches 15. Uses a basic
-- loop with an exit when.

set serveroutput on;

declare

v_course_name courses.course_name%type;
v_credits courses.credits%type;
v_course_id number := 101;
v_total_credits number := 0;
v_total_cost number := 0;
v_cost_per_credit constant number := 150000;
v_avg_cost number;

begin

loop
exit when v_total_credits >= 15;

select course_name, credits
into v_course_name, v_credits
from courses
where course_id = v_course_id;

v_total_credits := v_total_credits + v_credits;
v_total_cost := v_total_cost + (v_credits * v_cost_per_credit);

dbms_output.put_line(
 'Added: ' || v_course_name || ' (' || v_credits || ')' || ' | Total: ' || v_total_credits || ' credits' ||
 ' | RWF ' || to_char(v_total_cost, '999,999,999')
);
v_course_id := v_course_id + 1;
end loop;
v_avg_cost := v_total_cost / v_total_credits;

dbms_output.put_line('Final Total Credits: ' || v_total_credits);
dbms_output.put_line('Final Total Cost: RWF ' || to_char(v_total_cost, '999,999,999'));
dbms_output.put_line('Average Cost Per Credit: RWF ' || to_char(v_avg_cost, '999,999,999'));
end;
/











-- =========================================
-- TASK E2: WHILE Loop - Department Salary Report
-- Student: Regis Ikaze | ID: 28757
-- =========================================
-- Processes every Computer Science employee with a while loop over an
-- explicit cursor, accumulating totals, counting high and low earners,
-- and tracking the highest-paid. Totals must match A1(a)'s CS row.

set serveroutput on;

declare

cursor c_emps is
select first_name, last_name, salary
from employees
where department = 'Computer Science';

v_emp c_emps%rowtype;
v_total_salary number := 0;
v_total_emps number := 0;
v_high_count number := 0;
v_low_count number := 0;
v_top_salary number := 0;
v_top_name varchar2(100);
v_avg_salary    number;
begin

-- open the cursor and prime the first fetch
open c_emps;
fetch c_emps into v_emp;
while c_emps%found loop
 -- accumulate totals for this employee
 v_total_emps := v_total_emps + 1;
 v_total_salary := v_total_salary + v_emp.salary;
 -- count earners above and below the thresholds
  if v_emp.salary > 75000 then
   v_high_count := v_high_count + 1;
  end if;

  if v_emp.salary < 65000 then
   v_low_count := v_low_count + 1;
  end if;

  -- update the highest-paid tracker
  if v_emp.salary > v_top_salary then
   v_top_salary := v_emp.salary;
   v_top_name   := v_emp.first_name || ' ' || v_emp.last_name;
  end if;

-- fetch the next row before the while condition re-checks
 fetch c_emps into v_emp;
 end loop;
 close c_emps;

-- work out the average
v_avg_salary := round(v_total_salary / v_total_emps, 2);

dbms_output.put_line('Total Employees: ' || v_total_emps);
dbms_output.put_line('Total Salary Bill: RWF ' || v_total_salary);
dbms_output.put_line('Average Salary: RWF ' || v_avg_salary);
dbms_output.put_line('High Earners (>75k): ' || v_high_count);
dbms_output.put_line('Low Earners (<65k): ' || v_low_count);
dbms_output.put_line('Highest Paid: ' || v_top_name || ' - RWF ' || v_top_salary);
end;
/










-- =========================================
-- TASK E3: FOR Loop - Academic Performance Table
-- Student: Regis Ikaze | ID: 28757
-- =========================================
-- Loops over student ids 1001 to 1010, fetches each student's name and
-- gpa, counts their enrollments, and assigns two labels with case
-- expressions: a performance label from gpa, and a course-load label
-- from the enrollment count. After the loop, prints totals per label.

set serveroutput on;

declare
    
v_first_name students.first_name%type;
v_last_name students.last_name%type;
v_gpa students.gpa%type;
v_enroll_count number;
v_perf_label varchar2(30);
v_load_label varchar2(20);
v_total_printed number := 0;
v_summa number := 0;
v_magna number := 0;
v_cum number := 0;
v_satis number := 0;
v_probat number := 0;

begin
    
for i in 1001 .. 1010 loop
        
select first_name, last_name, gpa
into v_first_name, v_last_name, v_gpa
from students
where student_id = i;

 select count(*)
 into v_enroll_count
 from enrollments
 where student_id = i;

 v_perf_label :=
  case
   when v_gpa >= 3.9 then 'Summa Cum Laude'
   when v_gpa >= 3.7 then 'Magna Cum Laude'
   when v_gpa >= 3.5 then 'Cum Laude'
   when v_gpa >= 3.0 then 'Satisfactory'
  else 'Probation'
 end;

v_load_label :=
 case
  when v_enroll_count >= 4 then 'Full Load'
  when v_enroll_count >= 2 then 'Normal Load'
  else 'Under-enrolled'
end;

dbms_output.put_line(
            'ID:' || i ||
            ' | ' || v_first_name || ' ' || v_last_name ||
            ' | GPA:' || v_gpa ||
            ' | ' || v_perf_label ||
            ' | ' || v_load_label
        );

v_total_printed := v_total_printed + 1;

case v_perf_label
 when 'Summa Cum Laude' then v_summa  := v_summa  + 1;
 when 'Magna Cum Laude' then v_magna  := v_magna  + 1;
 when 'Cum Laude'       then v_cum    := v_cum    + 1;
 when 'Satisfactory'    then v_satis  := v_satis  + 1;
 when 'Probation'       then v_probat := v_probat + 1;
end case;
end loop;

dbms_output.put_line('-----------------------------');
dbms_output.put_line('Total Students Printed: ' || v_total_printed);
dbms_output.put_line('Summa Cum Laude: ' || v_summa);
dbms_output.put_line('Magna Cum Laude: ' || v_magna);
dbms_output.put_line('Cum Laude: ' || v_cum);
dbms_output.put_line('Satisfactory: ' || v_satis);
dbms_output.put_line('Probation: ' || v_probat);
end;
/







-- =========================================
-- TASK F1: Employee Profile Report (combined challenge)
-- Student: Regis Ikaze | ID: 28757
-- =========================================
-- Combines the techniques from sections B to E into one report for
-- Tom Engineer (employee 5). Four steps: profile and service status,
-- salary analysis and raise check, department summary via a for loop,
-- then the final formatted report.

set serveroutput on size unlimited;

declare
-- step 1: profile
v_employee employees%rowtype;
v_years number;             
v_years_disp number;       
v_service varchar2(30);

-- step 2: salary analysis
v_pay_grade number;
v_raise_status varchar2(30);
v_proposed number;

-- step 3: department summary
v_colleagues number := 0;
v_highest number := 0;
v_higher_than number := 0;

begin
-- ------------------------------------------------
-- step 1: fetch tom's row and classify his service
-- ------------------------------------------------
 select *
into v_employee
from employees
where  employee_id = 5;

-- whole years, used for classification
v_years := trunc(months_between(sysdate, v_employee.hire_date) / 12);

-- years with one decimal, for display in the report
v_years_disp := round(months_between(sysdate, v_employee.hire_date) / 12, 1);

-- short-circuit if/elsif for the service classification
if v_years < 2 then
 v_service := 'Probationary';
elsif v_years <= 5 then
 v_service := 'Confirmed';
else
 v_service := 'Senior Staff';
end if;

-- ------------------------------------------------------------
-- step 2: pay grade and raise recommendation
-- ------------------------------------------------------------
v_pay_grade :=
 case
  when v_employee.salary < 50000 then 1
  when v_employee.salary < 70000 then 2
  when v_employee.salary < 90000 then 3
  when v_employee.salary < 110000 then 4
  else                                 5
 end;

if v_years > 3 and v_employee.salary < 85000 then
 v_raise_status := 'Raise recommended';
 v_proposed := v_employee.salary * 1.10;
else
 v_raise_status := 'No raise due';
 v_proposed := v_employee.salary;
end if;

-- ------------------------------------------------------------
-- step 3: department summary
-- cursor for loop over tom's colleagues (excluding tom himself)
-- ------------------------------------------------------------
for emp in (
 select employee_id, first_name, last_name, salary
 from employees
 where department = v_employee.department and employee_id != v_employee.employee_id
) loop
-- count this colleague
v_colleagues := v_colleagues + 1;

-- track the highest salary in the department
if emp.salary > v_highest then
 v_highest := emp.salary;
end if;

-- count how many earn more than tom
if emp.salary > v_employee.salary then
 v_higher_than := v_higher_than + 1;
end if;
end loop;

-- if the highest overall is tom himself, still reflect that
if v_employee.salary > v_highest then
v_highest := v_employee.salary;
end if;

-- ------------------------------------------------------------
-- step 4: print the report
-- ------------------------------------------------------------
dbms_output.put_line(' EMPLOYEE PROFILE REPORT');
dbms_output.put_line(' AUCA Staff Records System');
dbms_output.put_line('Employee: ' || v_employee.first_name || ' ' || v_employee.last_name ||
                         ' (ID: ' || v_employee.employee_id || ')');
dbms_output.put_line('Department: ' || v_employee.department);
dbms_output.put_line('Job Title: ' || v_employee.job_title);
dbms_output.put_line('Hire Date: ' || to_char(v_employee.hire_date, 'DD-MON-YY') ||
                         ' | Years of Service: ' || v_years_disp);
dbms_output.put_line('Service Status: ' || v_service);
dbms_output.put_line('----------------------------------------');
dbms_output.put_line('Salary: RWF ' || to_char(v_employee.salary, '999,999') ||
                         ' | Pay Grade: ' || v_pay_grade);
dbms_output.put_line('Raise Status: ' || v_raise_status);
dbms_output.put_line('Proposed Salary: RWF ' || to_char(v_proposed, '999,999'));
dbms_output.put_line('----------------------------------------');
dbms_output.put_line('Dept. Colleagues: ' || v_colleagues);
dbms_output.put_line('Dept. Highest Salary: RWF ' || to_char(v_highest, '999,999'));
dbms_output.put_line('Colleagues Earning More: ' || v_higher_than);
dbms_output.put_line('========================================');
end;
/




















-- =========================================
-- TASK G1: SQL equivalent of E2 report
-- Student: Regis Ikaze | ID: 28757
-- =========================================
-- Same figures as E2, written as one plain SQL query instead of a loop.

select
  (select count(*)
   from employees
   where department = 'Computer Science') as total_employees,

  (select sum(salary)
   from employees
   where department = 'Computer Science') as total_salary_bill,

  (select round(avg(salary), 2)
   from employees
   where department = 'Computer Science') as avg_salary,

  (select sum(case when salary > 75000 then 1 else 0 end)
   from employees
   where department = 'Computer Science') as high_earners,

  (select sum(case when salary < 65000 then 1 else 0 end)
   from employees
   where department = 'Computer Science') as low_earners,

  (select first_name || ' ' || last_name
   from employees
   where department = 'Computer Science'
   and salary = (select max(salary) from employees where department = 'Computer Science')
   and rownum = 1) as highest_paid_name,

  (select max(salary)
   from employees
   where department = 'Computer Science') as highest_paid_salary
from dual;