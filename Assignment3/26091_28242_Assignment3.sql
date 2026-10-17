--====================================================
--PL/SQL GROUP ASSIGNMENT
--Names: Kajibwami Baraka Joel and Manzi Kevin
--ID: 26091 and 28242
--===================================================
set serveroutput on;

-- Task a1: student performance ranking
-- calculate performance for students with graded enrollments
with student_performance as (
select s.student_id, s.first_name || ' ' || s.last_name as full_name, count(e.score) as graded_courses,
round(avg(e.score), 1) as average_score, max(e.score) as highest_score
from students s join enrollments e on s.student_id = e.student_id
where e.score is not null
group by s.student_id, s.first_name, s.last_name
having avg(e.score) >= 85)
-- rank students according to their average scores
select full_name, graded_courses, average_score, highest_score, rank() over (order by average_score) as student_rank
from student_performance
order by student_rank;

-- Task a2: course enrollment and demand analysis
declare
-- variables based on existing table columns
v_course_code courses.course_code%type;
v_credits courses.credits%type;
v_max_students courses.max_students%type;
 -- variables for enrollment calculations
v_enrolled number := 0;
v_fill_rate number := 0;
-- variable for course demand classification
v_demand varchar2(30);
-- counters for each demand category
v_low_count number := 0;
v_moderate_count number := 0;
v_high_count number := 0;
begin
dbms_output.put_line('Course enrollment and demand report');
dbms_output.put_line('-----------------------------------');
-- process courses from id 101 to 115
for i in 101..115 loop
-- retrieve course information and enrollment count
select c.course_code, c.credits, c.max_students, count(e.student_id)
into v_course_code, v_credits, v_max_students, v_enrolled
from courses c left join enrollments e on c.course_id = e.course_id
where c.course_id = i
group by c.course_code, c.credits, c.max_students;
-- calculate fill rate safely
if v_max_students > 0 then
v_fill_rate := round((v_enrolled / v_max_students) * 100, 1);
else
v_fill_rate := 0;
end if;
-- classify course demand
v_demand := case
when v_fill_rate < 20 then 'low demand'
when v_fill_rate < 50 then 'moderate demand'
else 'high demand'
end;
-- count each demand category
if v_demand = 'low demand' then
v_low_count := v_low_count + 1;
elsif v_demand = 'moderate demand' then
v_moderate_count := v_moderate_count + 1;
else
v_high_count := v_high_count + 1;
end if;
-- display course information
dbms_output.put_line('course: ' || v_course_code ||' | credits: ' || v_credits ||' | enrolled: ' || v_enrolled ||' 
| fill rate: ' || v_fill_rate || '%' ||
' | demand: ' || v_demand);
end loop;
-- display final demand summary
dbms_output.put_line('-----------------------------------');
dbms_output.put_line('low demand courses: ' || v_low_count);
dbms_output.put_line('moderate demand courses: ' || v_moderate_count);
dbms_output.put_line('high demand courses: ' || v_high_count);
end;
/

-- Task b1: implicit cursor using sql%found
begin
-- update graded mathematics enrollments
update enrollments set status = 'Completed'
where score is not null and course_id in (select course_id from courses where department = 'Mathematics');
-- check whether the update affected any rows
if sql%found then
dbms_output.put_line(sql%rowcount ||' enrollment(s) marked as Completed');
else
dbms_output.put_line('No enrollments updated');
end if;
-- undo the changes
rollback;
dbms_output.put_line('Changes rolled back');
end;
/


-- Task b2: implicit cursor using sql%notfound
-- Test case 1: student 1050 and course 999
declare
v_student_id enrollments.student_id%type := 1050;
v_course_id enrollments.course_id%type := 999;
begin
-- delete enrollment matching both identifiers
delete from enrollments where student_id = v_student_id and course_id = v_course_id;
-- determine whether a record was deleted
if sql%notfound then
dbms_output.put_line('No enrollment found for student ' || v_student_id || ' in course ' || v_course_id);
else
dbms_output.put_line('Enrollment removed');
end if;
-- restore the database to its original state
rollback;
dbms_output.put_line('Changes rolled back');
-- sql%isopen is always false because oracle
-- automatically closes implicit cursors
-- after executing their associated statements.
-- commit would permanently save the deletion.
end;
/


-- Task b2: implicit cursor using sql%notfound
-- Test case 2: student 1050 and course 105
declare
v_student_id enrollments.student_id%type := 1050;
v_course_id enrollments.course_id%type := 105;
begin
-- attempt to remove the selected enrollment
delete from enrollments where student_id = v_student_id and course_id = v_course_id;
-- check the result of the delete operation
if sql%notfound then
dbms_output.put_line('No enrollment found for student ' || v_student_id || ' in course ' || v_course_id);
else
dbms_output.put_line('Enrollment removed');
end if;
-- undo the deletion
rollback;
dbms_output.put_line('Changes rolled back');
-- oracle automatically closes implicit cursors.
-- therefore sql%isopen always returns false.
-- commit would permanently save the deletion.
end;
/


-- Task c1: explicit cursor with open, fetch, close
declare
-- cursor for students enrolled on 1 september 2024
cursor c_students is select student_id, first_name || ' ' || last_name as full_name, email, gpa
from students
where enrollment_date = date '2024-09-01' order by gpa;
-- record variable based on cursor structure
v_student c_students%rowtype;
-- variables for calculations
v_count number := 0;
v_total_gpa number := 0;
v_gpa_count number := 0;
v_average_gpa number := 0;
begin
dbms_output.put_line('Students enrolled on 1 september 2024');
dbms_output.put_line('----------------------------------------');
-- open the cursor
open c_students;
-- fetch students one by one
loop
fetch c_students into v_student;
exit when c_students%notfound;
-- count students
v_count := v_count + 1;
-- calculate total gpa
if v_student.gpa is not null then
v_total_gpa := v_total_gpa + v_student.gpa;
v_gpa_count := v_gpa_count + 1;
end if;
-- display student information
dbms_output.put_line(v_count || '. ' || v_student.full_name || ' (' || v_student.student_id || ')' || ' | ' || v_student.email || ' | gpa ' || v_student.gpa);
end loop;
-- close cursor
close c_students;
-- calculate average gpa
if v_gpa_count > 0 then
v_average_gpa := round(v_total_gpa / v_gpa_count, 2);
end if;
-- display summary
dbms_output.put_line('----------------------------------------');
dbms_output.put_line('total students: ' || v_count);
if v_gpa_count > 0 then
dbms_output.put_line('average gpa: ' || v_average_gpa);
else
dbms_output.put_line('average gpa: no gpa available');
end if;
exception
when others then
-- close cursor if an error occurs
if c_students%isopen then
close c_students;
end if;
dbms_output.put_line('error: ' || sqlerrm);
raise;
end;
/


-- Task c2: explicit cursor attributes
declare
-- cursor ordered by highest salary
cursor c_employees is select employee_id, first_name, last_name, salary       
from employees order by salary;
-- record for fetched employee
v_employee c_employees%rowtype;
begin
dbms_output.put_line('Top five highest paid employees');
dbms_output.put_line('----------------------------------------');
-- check cursor before opening
if c_employees%isopen then
dbms_output.put_line('before open: cursor is open');
else
dbms_output.put_line('before open: cursor is closed');
end if;
-- open cursor
open c_employees;
-- check cursor after opening
if c_employees%isopen then
dbms_output.put_line('after open: cursor is open');
end if;
-- fetch only the top five employees
loop
fetch c_employees into v_employee;
exit when c_employees%notfound;
dbms_output.put_line(c_employees%rowcount || '. ' || v_employee.first_name || ' ' || v_employee.last_name || ' | salary: ' || v_employee.salary);
-- stop after fetching five employees
exit when c_employees%rowcount >= 5;
end loop;
-- display number of fetched records
dbms_output.put_line('rows fetched: ' || c_employees%rowcount);
-- close cursor
close c_employees;
-- check cursor after closing
if c_employees%isopen then
dbms_output.put_line('after close: cursor is open');
else
dbms_output.put_line('after close: cursor is closed');
end if;
-- rowcount represents the number of rows fetched.
-- it does not represent the total employees
-- because fetching stops after the fifth employee.
exception
when others then
if c_employees%isopen then
close c_employees;
end if;
dbms_output.put_line('error: ' || sqlerrm);
raise;
end;
/


-- Task d1: parameterized cursor course roster
declare
-- cursor accepting course id
cursor c_roster(p_course_id number) is select s.first_name || ' ' || s.last_name as full_name, e.score, e.grade
from students s join enrollments e on s.student_id = e.student_id
where e.course_id = p_course_id order by e.score desc nulls last;
-- course information
v_course_name courses.course_name%type;
-- calculation variables
v_total_students number;
v_graded_students number;
v_total_score number;
v_average_score number;
begin
-- process the three specified courses
for i in 1..3 loop
-- reset counters for each course
v_total_students := 0;
v_graded_students := 0;
v_total_score := 0;
v_average_score := 0;
-- determine the required course id
declare
v_course_id number;
begin
v_course_id := case i
when 1 then 101
when 2 then 103
else 110
end;
-- retrieve course name
select course_name into v_course_name
from courses where course_id = v_course_id;
dbms_output.put_line('----------------------------------------');
dbms_output.put_line('Course: ' || v_course_name);
dbms_output.put_line('----------------------------------------');
-- process students using cursor for loop
for r in c_roster(v_course_id) loop
v_total_students := v_total_students + 1;
if r.score is not null then
v_graded_students := v_graded_students + 1;
v_total_score := v_total_score + r.score;
dbms_output.put_line(r.full_name || ' | score: ' || r.score || ' | grade: ' || r.grade);
else
dbms_output.put_line(r.full_name || ' | score: Not graded' || ' | grade: ' || nvl(r.grade, 'Not graded'));
end if;
end loop;
-- handle empty course
if v_total_students = 0 then
dbms_output.put_line('No students enrolled');
end if;
-- calculate average graded score
if v_graded_students > 0 then
v_average_score := round(v_total_score / v_graded_students, 2);
end if;
-- display summary
dbms_output.put_line('total students: ' || v_total_students);
dbms_output.put_line('graded students: ' || v_graded_students);
if v_graded_students > 0 then
dbms_output.put_line('average score: ' || v_average_score);
else
dbms_output.put_line('average score: no graded results');
end if;
end;
end loop;
exception
when others then
dbms_output.put_line('error: ' || sqlerrm);
raise;
end;
/


-- Task d2: staff above department average
declare
-- outer cursor for departments
cursor c_departments is select department_id, department_name
from departments order by department_name;
-- parameterized cursor for employees
cursor c_employees(p_department number, p_min_salary number) is
select employee_id, first_name, last_name, salary
from employees where department_id = p_department and salary > p_min_salary
order by salary ;
-- variables for calculations
v_average_salary number;
v_staff_count number;
v_above_average number;
v_total_listed number := 0;
begin
dbms_output.put_line('Department salary performance report');
-- outer cursor for loop
for d in c_departments loop
v_staff_count := 0;
v_above_average := 0;
 -- calculate department average salary
select count(*), avg(salary) into v_staff_count, v_average_salary
from employees where department_id = d.department_id;
dbms_output.put_line('----------------------------------------');
dbms_output.put_line('department: ' || d.department_name);
-- check whether department has employees
if v_staff_count = 0 then
dbms_output.put_line('No staff in this department');
else
dbms_output.put_line('average salary: ' || round(v_average_salary, 2));
-- retrieve employees above average
for e in c_employees(d.department_id, v_average_salary) 
loop
v_above_average := e.salary - v_average_salary;
v_total_listed := v_total_listed + 1;
dbms_output.put_line(e.first_name || ' ' || e.last_name || ' | salary: ' || e.salary || ' | above average: ' || round(v_above_average, 2));
end loop;
end if;
end loop;
dbms_output.put_line('----------------------------------------');
dbms_output.put_line('total employees listed: ' || v_total_listed);
exception
when others then
dbms_output.put_line('error: ' || sqlerrm);
raise;
end;
/


-- Task e1: dynamic reports using sys_refcursor
declare
-- cursor variable
v_cursor sys_refcursor;
-- change this value to test each report
v_report varchar2(30) := 'NEW_INTAKE';
-- variables for fetched student information
v_student_id students.student_id%type;
v_full_name varchar2(200);
v_gpa students.gpa%type;
v_enrollment_date students.enrollment_date%type;
-- variable to check report validity
v_valid boolean := true;
-- variable to store fetched row count
v_row_count number := 0;
begin
dbms_output.put_line('Student academic report');
dbms_output.put_line('report type: ' || v_report);
dbms_output.put_line('----------------------------------------');
-- open cursor according to selected report
if v_report = 'HONOURS' then
open v_cursor for
select student_id, first_name || ' ' || last_name, gpa, enrollment_date
from students where gpa >= 3.7
order by gpa;
elsif v_report = 'PROBATION' then
open v_cursor for
select student_id, first_name || ' ' || last_name, gpa, enrollment_date
from students where gpa < 3.0
order by gpa;
elsif v_report = 'NEW_INTAKE' then
open v_cursor for
select student_id, first_name || ' ' || last_name, gpa, enrollment_date
from students where enrollment_date >= date '2024-09-01'
order by enrollment_date;
else
v_valid := false;
dbms_output.put_line('Unknown report type');
end if;
-- process valid report
if v_valid then
loop
fetch v_cursor into v_student_id, v_full_name, v_gpa, v_enrollment_date;
exit when v_cursor%notfound;
dbms_output.put_line('id: ' || v_student_id || ' | name: ' || v_full_name || ' | gpa: ' || nvl(to_char(v_gpa), 'n/a') || ' | enrolled: ' ||
to_char(v_enrollment_date, 'yyyy-mm-dd'));
end loop;
-- capture cursor row count before closing
v_row_count := v_cursor%rowcount;
dbms_output.put_line('----------------------------------------');
dbms_output.put_line('total records: ' || v_row_count);
close v_cursor;
end if;
exception
when others then
-- close cursor variable if still open
if v_cursor%isopen then
close v_cursor;
end if;
dbms_output.put_line('error: ' || sqlerrm);
raise;
end;
/


-- Task f1: score curve using for update
declare
-- cursor for graded scores below 80
cursor c_scores is select student_id, score, grade
from enrollments where course_id = 101 and score is not null and score < 80
for update of score, grade;
-- variables for new values
v_new_score enrollments.score%type;
v_new_grade enrollments.grade%type;
-- count updated enrollments
v_updated_count number := 0;
begin
dbms_output.put_line('Score curve report for course 101');
dbms_output.put_line('----------------------------------------');
-- process records using cursor for loop
for r in c_scores loop
-- increase score by 3 without exceeding 100
v_new_score := least(r.score + 3, 100);
-- calculate new letter grade
v_new_grade := case
when v_new_score >= 90 then 'A'
when v_new_score >= 80 then 'B'
when v_new_score >= 70 then 'C'
when v_new_score >= 60 then 'D'
else 'F'
end;
-- update the current cursor row
update enrollments
set
score = v_new_score, grade = v_new_grade
where current of c_scores;
-- count updated records
v_updated_count := v_updated_count + 1;
-- display original and new values
dbms_output.put_line('student ' || r.student_id || ': ' || r.score || ' (' || r.grade || ')' 
|| ' -> ' || v_new_score || ' (' || v_new_grade || ')');
end loop;
-- display total updated enrollments
dbms_output.put_line('----------------------------------------');
dbms_output.put_line('total enrollments curved: ' || v_updated_count);
-- undo all score changes
rollback;
dbms_output.put_line('Changes rolled back');
-- for update locks the selected rows against
-- conflicting modifications by other transactions.
-- rollback releases the locks and undoes changes.
-- commit would save the updated scores and grades
-- permanently and release the row locks.
exception
when others then
rollback;
dbms_output.put_line('error: ' || sqlerrm);
raise;
end;
/


-- Task g1: computer science performance report
declare
-- outer cursor for computer science courses
cursor c_courses is select course_id, course_code, course_name, instructor, max_students
from courses where department = 'Computer Science'
order by course_code;
-- record variable for outer cursor
v_course c_courses%rowtype;
-- inner parameterized cursor
cursor c_enrollments(p_course_id number) is select s.student_id, s.first_name || ' ' || s.last_name as full_name, e.score, e.grade
from students s join enrollments e on s.student_id = e.student_id where e.course_id = p_course_id order by s.student_id;
-- variables for course calculations
v_enrolled number;
v_graded number;
v_total_score number;
v_average_score number;
v_min_score number;
v_max_score number;
-- course performance classification
v_performance varchar2(30);
-- counters for overall summary
v_course_count number := 0;
v_total_below_average number := 0;
v_course_below_average number;
-- highest performing course information
v_highest_average number := null;
v_best_course varchar2(200);
begin
dbms_output.put_line('Computer science course performance report');
dbms_output.put_line('================================================');
-- open outer cursor
open c_courses;
-- process each computer science course
loop
fetch c_courses into v_course;
exit when c_courses%notfound;
-- count processed courses
v_course_count := v_course_count + 1;
-- reset course statistics
v_enrolled := 0;
v_graded := 0;
v_total_score := 0;
v_average_score := null;
v_min_score := null;
v_max_score := null;
v_course_below_average := 0;
-- first inner loop: calculate course statistics
for r in c_enrollments(v_course.course_id) loop
-- count all enrolled students
v_enrolled := v_enrolled + 1;
-- process graded students only
if r.score is not null then
v_graded := v_graded + 1;
v_total_score := v_total_score + r.score;
-- calculate minimum score
if v_min_score is null or r.score < v_min_score then
v_min_score := r.score;
end if;
-- calculate maximum score
if v_max_score is null or r.score > v_max_score then
v_max_score := r.score;
end if;
end if;
end loop;
-- calculate average score
if v_graded > 0 then
v_average_score := v_total_score / v_graded;
end if;
-- classify course performance
v_performance := case
when v_graded = 0 then
'No results yet'
when v_average_score >= 85 then
'Strong'
when v_average_score >= 75 then
'Satisfactory'
else
'Needs Attention'
end;
-- display course information
dbms_output.put_line('----------------------------------------');
dbms_output.put_line('course: ' || v_course.course_code);
dbms_output.put_line('course name: ' || v_course.course_name);
dbms_output.put_line('instructor: ' || v_course.instructor);
dbms_output.put_line('enrolled students: ' || v_enrolled || '/' || v_course.max_students);
dbms_output.put_line('graded students: ' || v_graded);
-- display statistics when graded results exist
if v_graded > 0 then
dbms_output.put_line('minimum score: ' || v_min_score);
dbms_output.put_line('maximum score: ' || v_max_score);
dbms_output.put_line('average score: ' || round(v_average_score, 2));
else
dbms_output.put_line('minimum score: n/a');
dbms_output.put_line('maximum score: n/a');
dbms_output.put_line('average score: n/a');
end if;
dbms_output.put_line('performance: ' || v_performance);
-- find course with highest average
if v_graded > 0 then
if v_highest_average is null
or v_average_score > v_highest_average then
v_highest_average := v_average_score;
v_best_course := v_course.course_code || ' - ' || v_course.course_name;
end if;
end if;
-- second inner loop: identify below-average students
dbms_output.put_line('students below course average:');
if v_graded > 0 then
for r in c_enrollments(v_course.course_id) loop
if r.score is not null and r.score < v_average_score then
v_course_below_average := v_course_below_average + 1;
v_total_below_average := v_total_below_average + 1;
dbms_output.put_line('- ' || r.full_name || ' | score: ' || r.score);
end if;
end loop;
end if;
-- handle courses without below-average students
if v_course_below_average = 0 then
dbms_output.put_line('none');
end if;
dbms_output.put_line('below-average students in course: ' || v_course_below_average);
end loop;
-- close outer cursor
close c_courses;
-- display overall summary
dbms_output.put_line('================================================');
dbms_output.put_line('overall performance summary');
dbms_output.put_line('================================================');
dbms_output.put_line('total courses processed: ' || v_course_count);
if v_highest_average is not null then
dbms_output.put_line('highest performing course: ' || v_best_course);
dbms_output.put_line('highest average score: ' || round(v_highest_average, 2));
else
dbms_output.put_line('highest performing course: no graded results');
end if;
dbms_output.put_line('total below-average students: ' || v_total_below_average);
exception
when others then
-- close outer cursor if an error occurs
if c_courses%isopen then
close c_courses;
end if;
dbms_output.put_line('error: ' || sqlerrm);
raise;
end;
/