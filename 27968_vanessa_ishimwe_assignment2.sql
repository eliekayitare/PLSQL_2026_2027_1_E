set serveroutput on
set verify off

-- ===========================================
-- TASK A1(a): Department overview (plain SQL)
-- Student: Vanessa Ishimwe | ID: 27968
-- ===========================================
-- I start from DEPARTMENTS so every department shows up, even one with no employees.
-- LEFT JOIN to EMPLOYEES (matching on the department name) gives the employee figures.
-- COUNT(e.employee_id) counts only real employees, so a department with none shows 0.
-- NVL turns the NULL sums/averages into 0.
-- The number of courses comes from a correlated subquery, so it is counted separately
-- and does not get multiplied by the employee rows.
select d.department_name,
       d.location,
       count(e.employee_id)              as num_employees,
       nvl(sum(e.salary), 0)             as total_salary_bill,
       nvl(round(avg(e.salary), 2), 0)   as average_salary,
       (select count(*)
          from courses c
         where c.department = d.department_name) as num_courses
from departments d
left join employees e
       on e.department = d.department_name
group by d.department_id, d.department_name, d.location
order by total_salary_bill desc;


-- ===========================================
-- TASK A1(b): Departments over budget (plain SQL)
-- Student: Vanessa Ishimwe | ID: 27968
-- ===========================================
-- GROUP BY gives one row per department with its salary bill.
-- HAVING filters the groups (WHERE cannot filter on SUM), keeping only the
-- departments whose salary bill is greater than their budget.
select d.department_name,
       d.budget,
       sum(e.salary)            as total_salary_bill,
       sum(e.salary) - d.budget as amount_over_budget
from departments d
join employees e
  on e.department = d.department_name
group by d.department_name, d.budget
having sum(e.salary) > d.budget;


-- ===========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: Vanessa Ishimwe | ID: 27968
-- ===========================================
declare
  v_course_name  varchar2(100);
  v_credits      number(1);
  v_semester     date := date '2024-09-01';
  v_heavy        boolean;
  v_heavy_text   varchar2(5);
begin
  -- take the name and credits of one course from the COURSES table
  select course_name, credits
    into v_course_name, v_credits
    from courses
   where course_id = 102;

  -- the course is heavy if it has 3 or more credits
  if v_credits >= 3 then
    v_heavy := true;
  else
    v_heavy := false;
  end if;

  -- DBMS_OUTPUT cannot print a BOOLEAN, so I convert it to text first
  if v_heavy then
    v_heavy_text := 'TRUE';
  else
    v_heavy_text := 'FALSE';
  end if;

  dbms_output.put_line('Course: ' || v_course_name);
  dbms_output.put_line('Credits: ' || v_credits);
  dbms_output.put_line('Semester Start: ' || to_char(v_semester, 'DD-MON-YY'));
  dbms_output.put_line('Heavy Course: ' || v_heavy_text);
end;
/


-- ===========================================
-- TASK B2: SELECT INTO with %TYPE
-- Student: Vanessa Ishimwe | ID: 27968
-- ===========================================
declare
  -- %TYPE so each variable copies the data type of its column
  v_course_name  courses.course_name%type;
  v_instructor   courses.instructor%type;
  v_credits      courses.credits%type;
  v_max_students courses.max_students%type;
begin
  select course_name, instructor, credits, max_students
    into v_course_name, v_instructor, v_credits, v_max_students
    from courses
   where course_id = 110;

  dbms_output.put_line('Course: ' || v_course_name);
  dbms_output.put_line('Instructor: ' || v_instructor);
  dbms_output.put_line('Credits: ' || v_credits);
  dbms_output.put_line('Max Students: ' || v_max_students);

  -- 25 seats or fewer means the seats are limited
  if v_max_students <= 25 then
    dbms_output.put_line('Limited seats available!');
  end if;
end;
/


-- ===========================================
-- TASK B3: %ROWTYPE
-- Student: Vanessa Ishimwe | ID: 27968
-- ===========================================
declare
  -- one variable that can hold a whole row of EMPLOYEES
  v_emp    employees%rowtype;
  v_years  number;
begin
  select *
    into v_emp
    from employees
   where employee_id = 22;

  -- complete years worked = months between hire date and today divided by 12, cut off
  v_years := trunc(months_between(sysdate, v_emp.hire_date) / 12);

  dbms_output.put_line('Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
  dbms_output.put_line('Department: ' || v_emp.department);
  dbms_output.put_line('Salary: ' || v_emp.salary);
  dbms_output.put_line('Hire Year: ' || extract(year from v_emp.hire_date));
  dbms_output.put_line('Complete years of service: ' || v_years);
end;
/


-- ===========================================
-- TASK C1: Employee Commission Checker (IF/ELSIF/ELSE)
-- Student: Vanessa Ishimwe | ID: 27968
-- ===========================================
declare
  v_emp       employees%rowtype;
  v_message   varchar2(100);
  v_earnings  number;
begin
  select *
    into v_emp
    from employees
   where employee_id = 1;

  -- only one branch runs, so only one message is printed
  if v_emp.commission_pct is not null and v_emp.salary > 80000 then
    v_message := 'High-value manager with commission';
  elsif v_emp.commission_pct is not null and v_emp.salary <= 80000 then
    v_message := 'Manager with commission, standard tier';
  elsif v_emp.commission_pct is null and v_emp.salary > 90000 then
    v_message := 'Senior employee, consider adding a commission incentive';
  else
    v_message := 'Standard employee profile';
  end if;

  -- NVL gives 0 when there is no commission so the calculation still works
  v_earnings := v_emp.salary + (v_emp.salary * nvl(v_emp.commission_pct, 0));

  dbms_output.put_line('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name);
  dbms_output.put_line(v_message);
  dbms_output.put_line('Total potential earnings: RWF ' || to_char(v_earnings, 'FM999,999,990'));
end;
/


-- ===========================================
-- TASK C2: Course Availability Check (IF/ELSIF)
-- Student: Vanessa Ishimwe | ID: 27968
-- ===========================================
declare
  v_course_name  courses.course_name%type;
  v_max_students courses.max_students%type;
  v_enrolled     number;
  v_status       varchar2(50);
begin
  select course_name, max_students
    into v_course_name, v_max_students
    from courses
   where course_id = 103;

  -- count the students enrolled in this course
  select count(*)
    into v_enrolled
    from enrollments
   where course_id = 103;

  -- the conditions are checked from the emptiest to the fullest
  if v_enrolled < v_max_students * 0.5 then
    v_status := 'Open, plenty of seats available';
  elsif v_enrolled <= v_max_students * 0.8 then
    v_status := 'Filling up, limited seats';
  elsif v_enrolled < v_max_students then
    v_status := 'Almost full, enroll soon';
  else
    v_status := 'FULL, enrollment closed';
  end if;

  dbms_output.put_line('Course: ' || v_course_name);
  dbms_output.put_line('Maximum capacity: ' || v_max_students);
  dbms_output.put_line('Current enrollment: ' || v_enrolled);
  dbms_output.put_line('Availability: ' || v_status);
end;
/


-- ===========================================
-- TASK C3: Student Age Check (IF/ELSIF/ELSE)
-- Student: Vanessa Ishimwe | ID: 27968
-- ===========================================
declare
  v_stud  students%rowtype;
  v_age   number;
begin
  select *
    into v_stud
    from students
   where student_id = 1020;

  -- age in whole years
  v_age := trunc(months_between(sysdate, v_stud.date_of_birth) / 12);

  dbms_output.put_line('Student: ' || v_stud.first_name || ' ' || v_stud.last_name);
  dbms_output.put_line('Age: ' || v_age);

  if v_age < 18 then
    dbms_output.put_line('Minor student, parental consent required');
  elsif v_age <= 25 then
    dbms_output.put_line('Traditional student age');
  else
    dbms_output.put_line('Mature student, eligible for the evening program');
  end if;

  -- a separate IF for the enrollment year
  if extract(year from v_stud.enrollment_date) = 2023 then
    dbms_output.put_line('First-year cohort (2023)');
  else
    dbms_output.put_line('Joined in ' || extract(year from v_stud.enrollment_date));
  end if;
end;
/


-- ===========================================
-- TASK D1: Score to Grade Conversion (searched CASE statement)
-- Student: Vanessa Ishimwe | ID: 27968
-- ===========================================
declare
  v_score     enrollments.score%type;
  v_stored    enrollments.grade%type;
  v_computed  varchar2(20);
begin
  select score, grade
    into v_score, v_stored
    from enrollments
   where enrollment_id = 5;

  -- searched CASE: each WHEN has its own condition
  -- the NULL check goes first because comparing NULL with numbers is never true
  case
    when v_score is null then
      v_computed := 'Not yet graded';
    when v_score >= 90 then
      v_computed := 'A';
    when v_score >= 80 then
      v_computed := 'B';
    when v_score >= 70 then
      v_computed := 'C';
    when v_score >= 60 then
      v_computed := 'D';
    else
      v_computed := 'F';
  end case;

  dbms_output.put_line('Score: ' || v_score);
  dbms_output.put_line('Stored grade: ' || v_stored);
  dbms_output.put_line('Computed grade: ' || v_computed);

  -- compare the stored grade with the computed one
  -- NVL guards against a NULL stored grade so the comparison is never unknown
  if nvl(v_stored, 'X') = v_computed then
    dbms_output.put_line('Grade match: YES');
  else
    dbms_output.put_line('Grade match: NO (stored ' || v_stored || ', computed ' || v_computed || ')');
  end if;
end;
/


-- ===========================================
-- TASK D2: Department Building Codes (simple CASE + CASE expression)
-- Student: Vanessa Ishimwe | ID: 27968
-- ===========================================
declare
  v_dept          departments%rowtype;
  v_building      varchar2(50);
  v_budget_status varchar2(30);
begin
  select *
    into v_dept
    from departments
   where department_name = 'Computer Science';

  -- simple CASE: one value (department_name) compared against many options
  case v_dept.department_name
    when 'Computer Science' then v_building := 'BLD-CS | ICT Wing';
    when 'Mathematics'      then v_building := 'BLD-MT | Science Wing';
    when 'Business'         then v_building := 'BLD-BS | Commerce Wing';
    when 'Engineering'      then v_building := 'BLD-EN | Technical Wing';
    when 'Psychology'       then v_building := 'BLD-PS | Humanities Wing';
    else                         v_building := 'BLD-GN | General Wing';
  end case;

  -- CASE expression: it returns a value, so I can use it in an assignment
  v_budget_status := case
                       when v_dept.budget > 600000 then 'Well Funded'
                       when v_dept.budget >= 400000 then 'Adequately Funded'
                       else 'Underfunded'
                     end;

  dbms_output.put_line('Department: ' || v_dept.department_name);
  dbms_output.put_line('Building code: ' || v_building);
  dbms_output.put_line('Budget: RWF ' || to_char(v_dept.budget, 'FM999,999,990'));
  dbms_output.put_line('Budget status: ' || v_budget_status);
end;
/


-- ===========================================
-- TASK D3: Job Title Rank (searched CASE + IF)
-- Student: Vanessa Ishimwe | ID: 27968
-- ===========================================
declare
  v_emp         employees%rowtype;
  v_rank        number;
  v_rank_title  varchar2(30);
begin
  select *
    into v_emp
    from employees
   where employee_id = 14;

  -- searched CASE, the exact titles come first, then the titles that contain a word
  case
    when v_emp.job_title = 'Full Professor' then
      v_rank := 1;
      v_rank_title := 'Senior Academic';
    when v_emp.job_title = 'Associate Professor' then
      v_rank := 2;
      v_rank_title := 'Mid Academic';
    when v_emp.job_title = 'Assistant Professor' then
      v_rank := 3;
      v_rank_title := 'Junior Academic';
    when v_emp.job_title like '%Developer%' or v_emp.job_title like '%Engineer%' then
      v_rank := 4;
      v_rank_title := 'Technical Staff';
    when v_emp.job_title like '%Admin%' or v_emp.job_title like '%Coordinator%' then
      v_rank := 5;
      v_rank_title := 'Administrative Staff';
    else
      v_rank := 6;
      v_rank_title := 'General Staff';
  end case;

  dbms_output.put_line('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name);
  dbms_output.put_line('Job title: ' || v_emp.job_title);
  dbms_output.put_line('Rank number: ' || v_rank);
  dbms_output.put_line('Rank title: ' || v_rank_title);
  dbms_output.put_line('Salary: RWF ' || to_char(v_emp.salary, 'FM999,999,990'));

  -- rank 2 or better means rank 1 or 2
  if v_rank <= 2 and v_emp.salary < 100000 then
    dbms_output.put_line('Promotion eligible');
  else
    dbms_output.put_line('Not eligible for promotion yet');
  end if;
end;
/


-- ===========================================
-- TASK E1: Tuition Fee Calculator (basic LOOP)
-- Student: Vanessa Ishimwe | ID: 27968
-- ===========================================
-- NOTE: the loop exits on the first iteration where the running total is >= 15.
-- With the seeded data the totals go 3, 7, 10, 14, then 17, so the loop stops
-- after the 5th course at 17 credits. This is the earliest point at which the
-- total reaches or exceeds 15, which is what the task asks for.
declare
  c_fee_per_credit constant number := 150000;      -- RWF per credit
  v_course_id      courses.course_id%type := 101;  -- start from course 101
  v_course_name    courses.course_name%type;
  v_credits        courses.credits%type;
  v_total_credits  number := 0;
  v_total_tuition  number := 0;
begin
  loop
    -- stop before fetching a course we will not use
    exit when v_total_credits >= 15;

    -- get the next course in course_id order
    select course_name, credits
      into v_course_name, v_credits
      from courses
     where course_id = v_course_id;

    -- update the running totals
    v_total_credits := v_total_credits + v_credits;
    v_total_tuition := v_total_credits * c_fee_per_credit;

    dbms_output.put_line('Added: ' || v_course_name || ' (' || v_credits || ') | Total: '
                         || v_total_credits || ' credits | RWF '
                         || to_char(v_total_tuition, 'FM999,999,990'));

    -- move to the next course
    v_course_id := v_course_id + 1;
  end loop;

  dbms_output.put_line('-----------------------------------');
  dbms_output.put_line('Final total: ' || v_total_credits || ' credits | RWF '
                       || to_char(v_total_tuition, 'FM999,999,990'));
  dbms_output.put_line('Average cost per credit: RWF '
                       || to_char(v_total_tuition / v_total_credits, 'FM999,999,990'));
exception
  when no_data_found then
    dbms_output.put_line('Ran out of courses before reaching 15 credits');
end;
/


-- ===========================================
-- TASK E2: Department Salary Report (WHILE loop with explicit cursor)
-- Student: Vanessa Ishimwe | ID: 27968
-- ===========================================
declare
  -- cursor with all Computer Science employees
  cursor c_cs is
    select first_name, last_name, salary
      from employees
     where department = 'Computer Science';

  v_row        c_cs%rowtype;
  v_count      number := 0;
  v_total      number := 0;
  v_high       number := 0;     -- earners above 75,000
  v_low        number := 0;     -- earners below 65,000
  v_top_salary number := 0;
  v_top_name   varchar2(100);
begin
  open c_cs;
  fetch c_cs into v_row;

  -- keep looping while the last fetch found a row
  while c_cs%found loop
    v_count := v_count + 1;
    v_total := v_total + v_row.salary;

    if v_row.salary > 75000 then
      v_high := v_high + 1;
    end if;

    if v_row.salary < 65000 then
      v_low := v_low + 1;
    end if;

    -- track the highest paid employee
    if v_row.salary > v_top_salary then
      v_top_salary := v_row.salary;
      v_top_name := v_row.first_name || ' ' || v_row.last_name;
    end if;

    -- fetch the next row, otherwise the loop never ends
    fetch c_cs into v_row;
  end loop;
  close c_cs;

  dbms_output.put_line('===== Computer Science Salary Report =====');
  dbms_output.put_line('Total Employees: ' || v_count);
  dbms_output.put_line('Total Salary Bill: RWF ' || to_char(v_total, 'FM999,999,990'));
  dbms_output.put_line('Average Salary: RWF ' || to_char(round(v_total / v_count, 2), 'FM999,999,990.00'));
  dbms_output.put_line('High Earners (>75k): ' || v_high);
  dbms_output.put_line('Low Earners (<65k): ' || v_low);
  dbms_output.put_line('Highest Paid: ' || v_top_name || ' - RWF ' || to_char(v_top_salary, 'FM999,999,990'));
  dbms_output.put_line('==========================================');
end;
/


-- ===========================================
-- TASK E3: Academic Performance Table (numeric FOR loop)
-- Student: Vanessa Ishimwe | ID: 27968
-- ===========================================
declare
  v_first     students.first_name%type;
  v_last      students.last_name%type;
  v_gpa       students.gpa%type;
  v_enrolled  number;
  v_label     varchar2(30);
  v_load      varchar2(20);
  v_printed   number := 0;
  -- one counter for each performance label
  v_summa     number := 0;
  v_magna     number := 0;
  v_cum       number := 0;
  v_satis     number := 0;
  v_prob      number := 0;
begin
  for i in 1001..1010 loop
    select first_name, last_name, gpa
      into v_first, v_last, v_gpa
      from students
     where student_id = i;

    -- number of enrollments of this student
    select count(*)
      into v_enrolled
      from enrollments
     where student_id = i;

    -- first CASE: performance label (also counts each label)
    case
      when v_gpa >= 3.9 then
        v_label := 'Summa Cum Laude';
        v_summa := v_summa + 1;
      when v_gpa >= 3.7 then
        v_label := 'Magna Cum Laude';
        v_magna := v_magna + 1;
      when v_gpa >= 3.5 then
        v_label := 'Cum Laude';
        v_cum := v_cum + 1;
      when v_gpa >= 3.0 then
        v_label := 'Satisfactory';
        v_satis := v_satis + 1;
      else
        v_label := 'Probation';
        v_prob := v_prob + 1;
    end case;

    -- second CASE: course load
    case
      when v_enrolled <= 1 then
        v_load := 'Under-enrolled';
      when v_enrolled <= 3 then
        v_load := 'Normal Load';
      else
        v_load := 'Full Load';
    end case;

    dbms_output.put_line('ID:' || i || ' | ' || v_first || ' ' || v_last
                         || ' | GPA:' || v_gpa || ' | ' || v_label || ' | ' || v_load);
    v_printed := v_printed + 1;
  end loop;

  dbms_output.put_line('-----------------------------------');
  dbms_output.put_line('Students printed: ' || v_printed);
  dbms_output.put_line('Summa Cum Laude: ' || v_summa);
  dbms_output.put_line('Magna Cum Laude: ' || v_magna);
  dbms_output.put_line('Cum Laude: ' || v_cum);
  dbms_output.put_line('Satisfactory: ' || v_satis);
  dbms_output.put_line('Probation: ' || v_prob);
end;
/


-- ===========================================
-- TASK F1: Employee Profile Report (combined challenge)
-- Student: Vanessa Ishimwe | ID: 27968
-- ===========================================
declare
  v_emp              employees%rowtype;
  v_years            number;
  v_service_status   varchar2(20);
  v_pay_grade        number;
  v_raise_status     varchar2(30);
  v_proposed         varchar2(20);
  v_colleagues       number := 0;
  v_highest_salary   number := 0;
  v_earn_more        number := 0;
begin
  -- STEP 1: Profile
  select *
    into v_emp
    from employees
   where employee_id = 5;

  v_years := months_between(sysdate, v_emp.hire_date) / 12;

  if v_years < 2 then
    v_service_status := 'Probationary';
  elsif v_years <= 5 then
    v_service_status := 'Confirmed';
  else
    v_service_status := 'Senior Staff';
  end if;

  -- STEP 2: Salary analysis
  -- Pay grade ranges (my own design):
  --   Grade 1: below 50,000
  --   Grade 2: 50,000 to 64,999
  --   Grade 3: 65,000 to 79,999
  --   Grade 4: 80,000 to 94,999
  --   Grade 5: 95,000 and above
  case
    when v_emp.salary < 50000 then v_pay_grade := 1;
    when v_emp.salary < 65000 then v_pay_grade := 2;
    when v_emp.salary < 80000 then v_pay_grade := 3;
    when v_emp.salary < 95000 then v_pay_grade := 4;
    else v_pay_grade := 5;
  end case;

  if v_years > 3 and v_emp.salary < 85000 then
    v_raise_status := 'Raise recommended';
    v_proposed := to_char(v_emp.salary * 1.10, 'FM999,999,990');
  else
    v_raise_status := 'No raise due';
    v_proposed := to_char(v_emp.salary, 'FM999,999,990');
  end if;

  -- STEP 3: Department summary with a FOR loop over Tom's department
  for r in (select employee_id, salary
              from employees
             where department = v_emp.department) loop

    -- the highest salary of the whole department
    if r.salary > v_highest_salary then
      v_highest_salary := r.salary;
    end if;

    -- colleagues = everybody except Tom
    if r.employee_id <> v_emp.employee_id then
      v_colleagues := v_colleagues + 1;

      if r.salary > v_emp.salary then
        v_earn_more := v_earn_more + 1;
      end if;
    end if;
  end loop;

  -- STEP 4: Report
  dbms_output.put_line('========================================');
  dbms_output.put_line(' EMPLOYEE PROFILE REPORT');
  dbms_output.put_line(' AUCA Staff Records System');
  dbms_output.put_line('========================================');
  dbms_output.put_line('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name
                       || ' (ID: ' || v_emp.employee_id || ')');
  dbms_output.put_line('Department: ' || v_emp.department);
  dbms_output.put_line('Job Title: ' || v_emp.job_title);
  dbms_output.put_line('Hire Date: ' || to_char(v_emp.hire_date, 'DD-MON-YY')
                       || ' | Years of Service: ' || to_char(v_years, 'FM990.0'));
  dbms_output.put_line('Service Status: ' || v_service_status);
  dbms_output.put_line('----------------------------------------');
  dbms_output.put_line('Salary: RWF ' || to_char(v_emp.salary, 'FM999,999')
                       || ' | Pay Grade: ' || v_pay_grade);
  dbms_output.put_line('Raise Status: ' || v_raise_status);
  dbms_output.put_line('Proposed Salary: RWF ' || v_proposed);
  dbms_output.put_line('----------------------------------------');
  dbms_output.put_line('Dept. Colleagues: ' || v_colleagues);
  dbms_output.put_line('Dept. Highest Salary: RWF ' || to_char(v_highest_salary, 'FM999,999'));
  dbms_output.put_line('Colleagues Earning More: ' || v_earn_more);
  dbms_output.put_line('========================================');
end;
/


-- ===========================================
-- TASK G1: One SQL query for the E2 figures (plain SQL)
-- Student: Vanessa Ishimwe | ID: 27968
-- ===========================================
-- COUNT, SUM and AVG give the totals in one pass over the Computer Science rows.
-- COUNT(CASE ...) counts only the rows where the condition is true
-- (CASE returns NULL otherwise and COUNT ignores NULL).
-- The highest paid employee name is taken with KEEP (DENSE_RANK FIRST ...),
-- which picks the name belonging to the top salary and also handles ties safely
-- (a plain scalar subquery could return more than one row if two people tie).
select count(*)                                   as total_employees,
       sum(salary)                                as total_salary_bill,
       round(avg(salary), 2)                      as average_salary,
       count(case when salary > 75000 then 1 end) as high_earners,
       count(case when salary < 65000 then 1 end) as low_earners,
       max(first_name || ' ' || last_name)
         keep (dense_rank first order by salary desc) as highest_paid_name,
       max(salary)                                as highest_paid_salary
from employees
where department = 'Computer Science';