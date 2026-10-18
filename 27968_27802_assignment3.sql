-- Assignment 3: Cursors and Advanced Data Processing
-- Student IDs: 27802 and 27968
-- UPDATED WORKING DRAFT: includes all four E1 tests; must be verified on your XEPDB1 schema.
-- Save output screenshots and document your actual observations.
set serveroutput on size unlimited;

-- ===========================================
-- TASK A1: Student performance ranking (plain SQL)
-- Students: 27802 and 27968
-- ===========================================
-- Aggregate graded enrollments per student, filter on unrounded average,
-- and rank qualifying students by average score.
select s.student_id, s.first_name || ' ' || s.last_name as full_name,
       count(*) as graded_courses, round(avg(e.score),1) as average_score,
       max(e.score) as highest_score,
       rank() over (order by avg(e.score) desc) as student_rank
from students s join enrollments e on e.student_id=s.student_id
where e.score is not null
group by s.student_id,s.first_name,s.last_name
having avg(e.score)>=85
order by student_rank;

-- ===========================================
-- TASK A2: Numeric FOR loop, SELECT INTO, CASE and IF
-- Students: 27802 and 27968
-- ===========================================
declare
  v_code courses.course_code%type;
  v_credits courses.credits%type;
  v_max courses.max_students%type;
  v_enrolled number;
  v_rate number;
  v_label varchar2(30);
  v_low number:=0;
  v_moderate number:=0;
  v_high number:=0;
begin
  for v_id in 101..115 loop
    -- Aggregate always yields one row for each existing course.
    select c.course_code,c.credits,c.max_students,count(e.student_id)
    into v_code,v_credits,v_max,v_enrolled
    from courses c left join enrollments e on e.course_id=c.course_id
    where c.course_id=v_id
    group by c.course_code,c.credits,c.max_students;
    v_rate:=case when nvl(v_max,0)>0 then round(v_enrolled/v_max*100,1) else 0 end;
    v_label:=case when v_rate<20 then 'Low Demand'
                  when v_rate<50 then 'Moderate Demand' else 'High Demand' end;
    if v_label='Low Demand' then v_low:=v_low+1;
    elsif v_label='Moderate Demand' then v_moderate:=v_moderate+1;
    else v_high:=v_high+1; end if;
    dbms_output.put_line(v_code||' | credits '||v_credits||' | enrolled '||v_enrolled||
      ' | fill '||to_char(v_rate,'FM990D0')||'% | '||v_label);
  end loop;
  dbms_output.put_line('Low: '||v_low||' | Moderate: '||v_moderate||' | High: '||v_high);
end;
/

-- ===========================================
-- TASK B1: Implicit cursor SQL%FOUND and SQL%ROWCOUNT
-- Students: 27802 and 27968
-- ===========================================
begin
  update enrollments
     set status='Completed'
   where score is not null
     and course_id in (select course_id from courses where department='Mathematics');
  if sql%found then
    dbms_output.put_line(sql%rowcount||' enrollment(s) marked as Completed');
  else
    dbms_output.put_line('No enrollments updated');
  end if;
  rollback; -- COMMIT would make the changes permanent.
  dbms_output.put_line('Changes rolled back');
exception
  when others then
    rollback;
    raise;
end;
/

-- ===========================================
-- TASK B2: SQL%NOTFOUND, run 1 (1050,999)
-- Students: 27802 and 27968
-- ===========================================
declare
  v_student_id students.student_id%type:=1050;
  v_course_id courses.course_id%type:=999;
begin
  delete from enrollments where student_id=v_student_id and course_id=v_course_id;
  if sql%notfound then
    dbms_output.put_line('No enrollment found for student '||v_student_id||' in course '||v_course_id);
  else dbms_output.put_line('Enrollment removed'); end if;
  rollback; -- COMMIT would permanently delete the enrollment.
  dbms_output.put_line('Changes rolled back');
  -- SQL%ISOPEN is always FALSE because Oracle automatically closes implicit cursors.
exception when others then rollback; raise;
end;
/

-- ===========================================
-- TASK B2: SQL%NOTFOUND, run 2 (1050,105)
-- Students: 27802 and 27968
-- ===========================================
declare
  v_student_id students.student_id%type:=1050;
  v_course_id courses.course_id%type:=105;
begin
  delete from enrollments where student_id=v_student_id and course_id=v_course_id;
  if sql%notfound then
    dbms_output.put_line('No enrollment found for student '||v_student_id||' in course '||v_course_id);
  else dbms_output.put_line('Enrollment removed'); end if;
  rollback; -- COMMIT would permanently delete the enrollment.
  dbms_output.put_line('Changes rolled back');
  -- SQL%ISOPEN is always FALSE because implicit cursors close automatically.
exception when others then rollback; raise;
end;
/

-- ===========================================
-- TASK C1: Explicit cursor OPEN FETCH CLOSE with %ROWTYPE
-- Students: 27802 and 27968
-- ===========================================
declare
  cursor c_cohort is
    select student_id,first_name||' '||last_name full_name,email,gpa
    from students where enrollment_date=date '2024-09-01'
    order by gpa desc;
  v_row c_cohort%rowtype;
  v_count number:=0;
  v_sum number:=0;
  v_gpa_count number:=0;
begin
  open c_cohort;
  loop
    fetch c_cohort into v_row;
    exit when c_cohort%notfound;
    v_count:=v_count+1;
    if v_row.gpa is not null then
      v_sum:=v_sum+v_row.gpa;
      v_gpa_count:=v_gpa_count+1;
    end if;
    dbms_output.put_line(v_count||'. '||v_row.full_name||' ('||v_row.student_id||') | '||
      v_row.email||' | GPA '||to_char(v_row.gpa,'FM990D0'));
  end loop;
  close c_cohort;
  dbms_output.put_line('Total students: '||v_count);
  dbms_output.put_line('Average GPA: '||case when v_gpa_count>0 then to_char(round(v_sum/v_gpa_count,2)) else 'N/A' end);
exception when others then
  if c_cohort%isopen then close c_cohort; end if;
  raise;
end;
/

-- ===========================================
-- TASK C2: Explicit cursor attributes and top five salaries
-- Students: 27802 and 27968
-- ===========================================
declare
  cursor c_earners is
    select first_name,last_name,salary from employees order by salary desc;
  v_row c_earners%rowtype;
begin
  dbms_output.put_line('Before OPEN: '||case when c_earners%isopen then 'OPEN' else 'CLOSED' end);
  open c_earners;
  dbms_output.put_line('After OPEN: '||case when c_earners%isopen then 'OPEN' else 'CLOSED' end);
  loop
    fetch c_earners into v_row;
    exit when c_earners%notfound;
    dbms_output.put_line(c_earners%rowcount||'. '||v_row.first_name||' '||v_row.last_name||' | '||v_row.salary);
    exit when c_earners%rowcount>=5;
  end loop;
  dbms_output.put_line('Rows fetched: '||c_earners%rowcount);
  -- ROWCOUNT reflects fetched rows, not the total EMPLOYEES table rows.
  close c_earners;
  dbms_output.put_line('After CLOSE: '||case when c_earners%isopen then 'OPEN' else 'CLOSED' end);
exception when others then
  if c_earners%isopen then close c_earners; end if;
  raise;
end;
/

-- ===========================================
-- TASK D1: Parameterized cursor FOR loop course rosters
-- Students: 27802 and 27968
-- ===========================================
declare
  cursor c_roster(p_course_id courses.course_id%type) is
    select s.first_name||' '||s.last_name full_name,e.score,e.grade
    from enrollments e join students s on s.student_id=e.student_id
    where e.course_id=p_course_id
    order by e.score desc nulls last;
  v_course_name courses.course_name%type;
  v_count number;
  v_graded number;
  v_sum number;
begin
  for x in 1..3 loop
    declare
      v_id courses.course_id%type;
    begin
      v_id:=case x when 1 then 101 when 2 then 103 else 110 end;
      select course_name into v_course_name from courses where course_id=v_id;
      dbms_output.put_line('=== '||v_course_name||' ('||v_id||') ===');
      v_count:=0; v_graded:=0; v_sum:=0;
      for r in c_roster(v_id) loop
        v_count:=v_count+1;
        if r.score is not null then
          v_graded:=v_graded+1; v_sum:=v_sum+r.score;
        end if;
        dbms_output.put_line(r.full_name||' | '||
          case when r.score is null then 'Not graded' else to_char(r.score) end||
          ' | '||nvl(r.grade,'N/A'));
      end loop;
      if v_count=0 then dbms_output.put_line('No students enrolled'); end if;
      dbms_output.put_line('Students: '||v_count||' | Graded: '||v_graded||
        ' | Average graded score: '||case when v_graded>0 then to_char(round(v_sum/v_graded,1)) else 'N/A' end);
    end;
  end loop;
end;
/

-- ===========================================
-- TASK D2: Outer departments cursor and parameterized staff cursor
-- Students: 27802 and 27968
-- ===========================================
-- CHECK SCHEMA: this draft assumes EMPLOYEES.department and DEPARTMENTS.department_name.
declare
  cursor c_staff(p_department employees.department%type,p_min_salary employees.salary%type) is
    select first_name,last_name,salary from employees
    where department=p_department and salary>p_min_salary order by salary desc;
  v_avg employees.salary%type;
  v_staff_count number;
  v_total number:=0;
begin
  for d in (select department_name from departments order by department_name) loop
    select avg(salary),count(*) into v_avg,v_staff_count
    from employees where department=d.department_name;
    dbms_output.put_line('=== '||d.department_name||' ===');
    if v_staff_count=0 then
      dbms_output.put_line('No staff in this department');
    else
      for e in c_staff(d.department_name,v_avg) loop
        v_total:=v_total+1;
        dbms_output.put_line(e.first_name||' '||e.last_name||' | Salary '||e.salary||
          ' | Above average '||round(e.salary-v_avg,2));
      end loop;
    end if;
  end loop;
  dbms_output.put_line('Total employees listed: '||v_total);
end;
/

-- ===========================================
-- TASK E1: SYS_REFCURSOR report HONOURS
-- Students: 27802 and 27968
-- ===========================================
-- Each test opens the same cursor variable for the selected report.
-- Invalid report types do not open the cursor.
declare
  v_cursor sys_refcursor;
  v_report varchar2(30) := 'HONOURS';
  v_id students.student_id%type;
  v_name varchar2(300);
  v_gpa students.gpa%type;
  v_date students.enrollment_date%type;
  v_cursor_open boolean := false;
begin
  dbms_output.put_line('==========================');
  dbms_output.put_line('Report: ' || v_report);
  dbms_output.put_line('==========================');

  if v_report = 'HONOURS' then
    open v_cursor for
      select student_id, first_name || ' ' || last_name, gpa, enrollment_date
      from students where gpa >= 3.7 order by gpa desc;
    v_cursor_open := true;
  elsif v_report = 'PROBATION' then
    open v_cursor for
      select student_id, first_name || ' ' || last_name, gpa, enrollment_date
      from students where gpa < 3.0 order by gpa asc;
    v_cursor_open := true;
  elsif v_report = 'NEW_INTAKE' then
    open v_cursor for
      select student_id, first_name || ' ' || last_name, gpa, enrollment_date
      from students where enrollment_date >= date '2024-09-01'
      order by enrollment_date desc;
    v_cursor_open := true;
  else
    dbms_output.put_line('Unknown report type');
  end if;

  if v_cursor_open then
    loop
      fetch v_cursor into v_id, v_name, v_gpa, v_date;
      exit when v_cursor%notfound;
      dbms_output.put_line(v_id || ' | ' || v_name || ' | GPA ' ||
        nvl(to_char(v_gpa), 'N/A') || ' | ' || to_char(v_date, 'YYYY-MM-DD'));
    end loop;
    dbms_output.put_line('Rows: ' || v_cursor%rowcount);
    close v_cursor;
    v_cursor_open := false;
  end if;
exception
  when others then
    if v_cursor_open then
      if v_cursor%isopen then close v_cursor; end if;
    end if;
    raise;
end;
/

-- ===========================================
-- TASK E1: SYS_REFCURSOR report PROBATION
-- Students: 27802 and 27968
-- ===========================================
-- Each test opens the same cursor variable for the selected report.
-- Invalid report types do not open the cursor.
declare
  v_cursor sys_refcursor;
  v_report varchar2(30) := 'PROBATION';
  v_id students.student_id%type;
  v_name varchar2(300);
  v_gpa students.gpa%type;
  v_date students.enrollment_date%type;
  v_cursor_open boolean := false;
begin
  dbms_output.put_line('==========================');
  dbms_output.put_line('Report: ' || v_report);
  dbms_output.put_line('==========================');

  if v_report = 'HONOURS' then
    open v_cursor for
      select student_id, first_name || ' ' || last_name, gpa, enrollment_date
      from students where gpa >= 3.7 order by gpa desc;
    v_cursor_open := true;
  elsif v_report = 'PROBATION' then
    open v_cursor for
      select student_id, first_name || ' ' || last_name, gpa, enrollment_date
      from students where gpa < 3.0 order by gpa asc;
    v_cursor_open := true;
  elsif v_report = 'NEW_INTAKE' then
    open v_cursor for
      select student_id, first_name || ' ' || last_name, gpa, enrollment_date
      from students where enrollment_date >= date '2024-09-01'
      order by enrollment_date desc;
    v_cursor_open := true;
  else
    dbms_output.put_line('Unknown report type');
  end if;

  if v_cursor_open then
    loop
      fetch v_cursor into v_id, v_name, v_gpa, v_date;
      exit when v_cursor%notfound;
      dbms_output.put_line(v_id || ' | ' || v_name || ' | GPA ' ||
        nvl(to_char(v_gpa), 'N/A') || ' | ' || to_char(v_date, 'YYYY-MM-DD'));
    end loop;
    dbms_output.put_line('Rows: ' || v_cursor%rowcount);
    close v_cursor;
    v_cursor_open := false;
  end if;
exception
  when others then
    if v_cursor_open then
      if v_cursor%isopen then close v_cursor; end if;
    end if;
    raise;
end;
/

-- ===========================================
-- TASK E1: SYS_REFCURSOR report NEW_INTAKE
-- Students: 27802 and 27968
-- ===========================================
-- Each test opens the same cursor variable for the selected report.
-- Invalid report types do not open the cursor.
declare
  v_cursor sys_refcursor;
  v_report varchar2(30) := 'NEW_INTAKE';
  v_id students.student_id%type;
  v_name varchar2(300);
  v_gpa students.gpa%type;
  v_date students.enrollment_date%type;
  v_cursor_open boolean := false;
begin
  dbms_output.put_line('==========================');
  dbms_output.put_line('Report: ' || v_report);
  dbms_output.put_line('==========================');

  if v_report = 'HONOURS' then
    open v_cursor for
      select student_id, first_name || ' ' || last_name, gpa, enrollment_date
      from students where gpa >= 3.7 order by gpa desc;
    v_cursor_open := true;
  elsif v_report = 'PROBATION' then
    open v_cursor for
      select student_id, first_name || ' ' || last_name, gpa, enrollment_date
      from students where gpa < 3.0 order by gpa asc;
    v_cursor_open := true;
  elsif v_report = 'NEW_INTAKE' then
    open v_cursor for
      select student_id, first_name || ' ' || last_name, gpa, enrollment_date
      from students where enrollment_date >= date '2024-09-01'
      order by enrollment_date desc;
    v_cursor_open := true;
  else
    dbms_output.put_line('Unknown report type');
  end if;

  if v_cursor_open then
    loop
      fetch v_cursor into v_id, v_name, v_gpa, v_date;
      exit when v_cursor%notfound;
      dbms_output.put_line(v_id || ' | ' || v_name || ' | GPA ' ||
        nvl(to_char(v_gpa), 'N/A') || ' | ' || to_char(v_date, 'YYYY-MM-DD'));
    end loop;
    dbms_output.put_line('Rows: ' || v_cursor%rowcount);
    close v_cursor;
    v_cursor_open := false;
  end if;
exception
  when others then
    if v_cursor_open then
      if v_cursor%isopen then close v_cursor; end if;
    end if;
    raise;
end;
/

-- ===========================================
-- TASK E1: SYS_REFCURSOR report INVALID
-- Students: 27802 and 27968
-- ===========================================
-- Each test opens the same cursor variable for the selected report.
-- Invalid report types do not open the cursor.
declare
  v_cursor sys_refcursor;
  v_report varchar2(30) := 'INVALID';
  v_id students.student_id%type;
  v_name varchar2(300);
  v_gpa students.gpa%type;
  v_date students.enrollment_date%type;
  v_cursor_open boolean := false;
begin
  dbms_output.put_line('==========================');
  dbms_output.put_line('Report: ' || v_report);
  dbms_output.put_line('==========================');

  if v_report = 'HONOURS' then
    open v_cursor for
      select student_id, first_name || ' ' || last_name, gpa, enrollment_date
      from students where gpa >= 3.7 order by gpa desc;
    v_cursor_open := true;
  elsif v_report = 'PROBATION' then
    open v_cursor for
      select student_id, first_name || ' ' || last_name, gpa, enrollment_date
      from students where gpa < 3.0 order by gpa asc;
    v_cursor_open := true;
  elsif v_report = 'NEW_INTAKE' then
    open v_cursor for
      select student_id, first_name || ' ' || last_name, gpa, enrollment_date
      from students where enrollment_date >= date '2024-09-01'
      order by enrollment_date desc;
    v_cursor_open := true;
  else
    dbms_output.put_line('Unknown report type');
  end if;

  if v_cursor_open then
    loop
      fetch v_cursor into v_id, v_name, v_gpa, v_date;
      exit when v_cursor%notfound;
      dbms_output.put_line(v_id || ' | ' || v_name || ' | GPA ' ||
        nvl(to_char(v_gpa), 'N/A') || ' | ' || to_char(v_date, 'YYYY-MM-DD'));
    end loop;
    dbms_output.put_line('Rows: ' || v_cursor%rowcount);
    close v_cursor;
    v_cursor_open := false;
  end if;
exception
  when others then
    if v_cursor_open then
      if v_cursor%isopen then close v_cursor; end if;
    end if;
    raise;
end;
/

-- ===========================================
-- TASK F1: FOR UPDATE and WHERE CURRENT OF
-- Students: 27802 and 27968
-- ===========================================
declare
  cursor c_curve is
    select student_id,score,grade from enrollments
    where course_id=101 and score is not null and score<80
    for update of score,grade;
  v_new_score enrollments.score%type;
  v_new_grade enrollments.grade%type;
  v_count number:=0;
begin
  for r in c_curve loop
    v_new_score:=least(r.score+3,100);
    v_new_grade:=case when v_new_score>=90 then 'A'
                      when v_new_score>=80 then 'B'
                      when v_new_score>=70 then 'C'
                      when v_new_score>=60 then 'D' else 'F' end;
    update enrollments set score=v_new_score,grade=v_new_grade
      where current of c_curve;
    v_count:=v_count+1;
    dbms_output.put_line('Student '||r.student_id||': '||r.score||' ('||r.grade||
      ') -> '||v_new_score||' ('||v_new_grade||')');
  end loop;
  dbms_output.put_line('Enrollments curved: '||v_count);
  -- FOR UPDATE locks selected rows against conflicting changes until transaction end.
  rollback; -- Releases locks; COMMIT would preserve the score changes instead.
  dbms_output.put_line('Changes rolled back');
exception when others then rollback; raise;
end;
/

-- ===========================================
-- TASK G1: Computer Science performance report
-- Students: 27802 and 27968
-- ===========================================
-- CHECK SCHEMA: this draft assumes COURSES.instructor and COURSES.course_name.
declare
  cursor c_courses is
    select course_id,course_code,course_name,instructor,max_students
    from courses where department='Computer Science' order by course_code;
  cursor c_enroll(p_course_id courses.course_id%type) is
    select s.first_name||' '||s.last_name full_name,e.score
    from enrollments e join students s on s.student_id=e.student_id
    where e.course_id=p_course_id;
  v_course c_courses%rowtype;
  v_courses number:=0;
  v_enrolled number;
  v_graded number;
  v_sum number;
  v_min number;
  v_max number;
  v_avg number;
  v_best_avg number:=null;
  v_best_course varchar2(300):='N/A';
  v_below_total number:=0;
  v_label varchar2(30);
begin
  open c_courses;
  loop
    fetch c_courses into v_course;
    exit when c_courses%notfound;
    v_courses:=v_courses+1;
    v_enrolled:=0;v_graded:=0;v_sum:=0;v_min:=null;v_max:=null;
    -- First pass calculates course statistics from individual enrollment rows.
    for r in c_enroll(v_course.course_id) loop
      v_enrolled:=v_enrolled+1;
      if r.score is not null then
        v_graded:=v_graded+1;
        v_sum:=v_sum+r.score;
        if v_min is null or r.score<v_min then v_min:=r.score; end if;
        if v_max is null or r.score>v_max then v_max:=r.score; end if;
      end if;
    end loop;
    if v_graded>0 then v_avg:=v_sum/v_graded; else v_avg:=null; end if;
    v_label:=case when v_avg is null then 'No results yet'
                  when v_avg>=85 then 'Strong'
                  when v_avg>=75 then 'Satisfactory'
                  else 'Needs Attention' end;
    dbms_output.put_line('=== '||v_course.course_code||' - '||v_course.course_name||' ===');
    dbms_output.put_line('Instructor: '||v_course.instructor||' | Enrolled: '||v_enrolled||
      '/'||v_course.max_students||' | Graded: '||v_graded);
    dbms_output.put_line('Min: '||nvl(to_char(v_min),'N/A')||' | Max: '||
      nvl(to_char(v_max),'N/A')||' | Avg: '||
      nvl(to_char(round(v_avg,1)),'N/A')||' | '||v_label);
    dbms_output.put_line('Below-average students:');
    -- Second pass identifies individual students below the computed average.
    for r in c_enroll(v_course.course_id) loop
      if r.score<v_avg then
        v_below_total:=v_below_total+1;
        dbms_output.put_line('  '||r.full_name||' ('||r.score||')');
      end if;
    end loop;
    if v_avg is not null and (v_best_avg is null or v_avg>v_best_avg) then
      v_best_avg:=v_avg;
      v_best_course:=v_course.course_code||' - '||v_course.course_name;
    end if;
  end loop;
  close c_courses;
  dbms_output.put_line('=== SUMMARY ===');
  dbms_output.put_line('Courses processed: '||v_courses);
  dbms_output.put_line('Highest average course: '||v_best_course||
    ' ('||nvl(to_char(round(v_best_avg,1)),'N/A')||')');
  dbms_output.put_line('Total below-average students: '||v_below_total);
exception when others then
  if c_courses%isopen then close c_courses; end if;
  raise;
end;
/
