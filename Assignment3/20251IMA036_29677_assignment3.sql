.sql report


-- ===========================================
-- TASK A1: SQL
-- Student: Uwimpuhwe Luce Clemence ID: 20251IMA036 | Cyusa Salim ID: 29677
-- ===========================================

--comment: this query lists students with graded enrollments whose average score is 85 and above, it uses rank() to rank then by average score


set serveroutput on 
select s.first_name || ' ' || s.last_name as full_name, count(e.score) as graded_courses, round(avg(e.score) ,1) as avg_score, max(e.score) as highest_score, rank() over (order by avg(e.score) desc) as rank
from students s 
join enrollments e on s.student_id=e.student_id
where e.score is not null
group by s.student_id, s.first_name, s.last_name
having avg(e.score)>=85
order by rank;


-- ===========================================
-- TASK A2: PL/SQL Fundamentals (no cursors).
-- Student: Uwimpuhwe Luce Clemence ID: 20251IMA036 | Cyusa Salim ID: 29677
-- ===========================================

--comment: used numeric For loop from 101 to 115 for each course, it gets details using select into and calculates fill rate and labels courses using case.

set serveroutput on

-- declaring variables with %type to match table columns and also counts for each category
declare
v_course_code courses.course_code%type;
v_credits courses.credits%type;
v_max_students courses.max_students%type;
v_enrolled number;
v_fill_rate number;
v_label varchar2(50);

v_low_count number:=0;
v_moderate_count number:=0;
v_high_count number:=0;

begin

dbms_output.put_line('==== course fill rate report ====');
dbms_output.put_line(' ');

--for loop through 101 to 115 course id
for v_course_id in 101..115 loop
begin

select course_code, credits, max_students into v_course_code, v_credits, v_max_students
from courses
where course_id=v_course_id;

select count(*) into v_enrolled
from enrollments 
where course_id=v_course_id;

-- if to calculate the fill rate
if v_max_students>0 then
v_fill_rate:= round((v_enrolled / v_max_students) * 100, 1);
else 
v_fill_rate:=0;
end if;

--case to label the course by fill rate
case
when v_fill_rate<20 then
v_label:=' low demand';
v_low_count:= v_low_count +1;
when v_fill_rate >=20 and v_fill_rate <50 then
v_label:=' moderate demand';
v_moderate_count:=v_moderate_count + 1;
end case;

dbms_output.put_line(rpad(v_course_code, 10) || ' | ' || 'Credits: ' || v_credits || ' | ' || 'Enrolled: ' || v_enrolled || '/' || v_max_students || ' | ' || 'Fill Rate: ' || v_fill_rate || '% | ' || v_label);

exception
when no_data_found then
dbms_output.put_line(' course id ' || v_course_id || ' not found');
end;

end loop;

-- printing the three counts
dbms_output.put_line('low demand: ' || v_low_count);
dbms_output.put_line('moderate demand: ' || v_moderate_count);
dbms_output.put_line('high demand: ' || v_high_count);

end;
/


-- ===========================================
-- TASK B1:  SQL%ROWCOUNT and SQL%FOUND.
-- Student: Uwimpuhwe Luce Clemence ID: 20251IMA036 | Cyusa Salim ID: 29677
-- ===========================================

--comment: the block updates all graded enrollements in mathematics department and uses a subquery to find the mathematics courses

set serveroutput on

declare
v_updated_count number;

 -- update all graded enrollments in mathematics department courses 
 --subquery to find all course_id belonging to mthematics
 begin
 update enrollments
 set status = 'Completed'
 where score is not null and course_id in(
    select course_id 
    from courses
    where department='Mathematics'
 );
 
 --sql%found to see if any rows where updated
 if sql%found then
 v_updated_count:= sql%rowcount;
 dbms_output.put_line(v_updated_count || ' enrollment marked as Completed');
 else
  dbms_output.put_line(' no enrollments updated');
  end if;

-- use rollback to keep the data in its original form. if we had used commit, it would have permanently saved the updates we made
rollback;
dbms_output.put_line('changes rolled back');

end;
/



-- ===========================================
-- TASK B2:  SQL%NOTFOUND. 
-- Student: Uwimpuhwe Luce Clemence ID: 20251IMA036 | Cyusa Salim ID: 29677
-- ===========================================

--comment: use delete that removes enrollment matching both student and course and it uses sql%notfound to see when no matching row exists

-- first run with student 1050 and course 999
set serveroutput on

declare
v_student_id number:=1050;
v_course_id number:=999;

begin
-- delete the matching enrollment
delete from enrollments
where student_id=v_student_id and course_id=v_course_id;

-- use sql%notfound to see if anything was deleted
if sql%notfound then
dbms_output.put_line('no enrollment found for student ' || v_student_id || ' in course ' || v_course_id);
else 
dbms_output.put_line('enrollment removed');
end if;

--rollback to stay with the original data while commit would have permanently removed the enrollment.
rollback;

end;
/

--second run with student 1050 and course 105

set serveroutput on
declare
v_student_id number:=1050;
v_course_id number:=105;

begin
-- delete the matching enrollment
delete from enrollments
where student_id=v_student_id and course_id=v_course_id;

-- use sql%notfound to see if anything was deleted
if sql%notfound then
dbms_output.put_line('no enrollment found for student ' || v_student_id || ' in course ' || v_course_id);
else 
dbms_output.put_line('enrollment removed');
end if;

--rollback to stay with the original data while commit would have permanently removed the enrollment.
rollback;

end;
/

--why sql%isopen always returns false? -> this is because we are using implicit cursor because they are opened and closed by oracle not us.


-- ===========================================
-- TASK C1: OPEN, FETCH, CLOSE with %ROWTYPE.
-- Student: Uwimpuhwe Luce Clemence ID: 20251IMA036 | Cyusa Salim ID: 29677
-- ===========================================

--comment: use explicit cursor to fetch students from the 2024-09-01 cohort and use %rowtype to declare a variable for fetched rows.

set serveroutput on

--declaring explicit cursor for the cohort needed.
declare

cursor student_cursor is
    select student_id, first_name || last_name as full_name, email, gpa
    from students
    where enrollment_date= date '2024-09-01'
    order by gpa desc;

--declaring using %rowtype    
student_rec student_cursor%rowtype;

v_count number :=0;

begin

open student_cursor;

loop
fetch student_cursor into student_rec;
exit when student_cursor%notfound;

v_count:= v_count + 1;

dbms_output.put_line(v_count|| '. ' || student_rec.full_name || '(' ||student_rec.student_id|| ') | '||student_rec.email|| ' | ' || 'GPA' || student_rec.gpa);
end loop;

--closing the cursor
close student_cursor;

dbms_output.put_line('Total students: ' || v_count);

end;
/


-- ===========================================
-- TASK C2: Cursor Attributes.
-- Student: Uwimpuhwe Luce Clemence ID: 20251IMA036 | Cyusa Salim ID: 29677
-- ===========================================

--comment: demonstrate cursor attributes using explicit cursor and fetches top 5 earners and uses %rowcount for numbering and stopping.
set serveroutput on

--declaring an explicit cursor fro employees ordered by salary
declare

cursor emp_cursor is
    select employee_id, first_name || last_name as full_name, salary, job_title
    from employees
    order by salary desc;
    
v_emp emp_cursor%rowtype;

begin

if emp_cursor%isopen then
dbms_output.put_line('cursor state before open: Open');
else
dbms_output.put_line('cursor state before open: Closed');
end if;

--open cursor
open emp_cursor;

--check cursor status again (second time)
if emp_cursor%isopen then
dbms_output.put_line('cursor state after open: Open');
else
dbms_output.put_line('cursor state after open: Closed');
end if;

loop
fetch emp_cursor into v_emp;
exit when emp_cursor%notfound or emp_cursor%rowcount>5;

dbms_output.put_line(emp_cursor%rowcount || '. ' || v_emp.full_name || ' - ' || '$' || to_char(v_emp.salary, '999,999')|| ' - ' || v_emp.job_title);
end loop;

-- after loop, print value %rowcount
dbms_output.put_line('%rowcount : ' ||  emp_cursor%rowcount);

--closing the cursor
close emp_cursor;

--check again the cursor state (third time)
if emp_cursor%isopen then
dbms_output.put_line('cursor state after close: Open');
else
dbms_output.put_line('cursor state after close: Closed');
end if;

--why %rowcount after loop is not the number of employees in the table -> we got 6 instead of 5 because %rowcount counts the number of fect we did not the total rows in the table. and we got 6 because we said the loop should exit (stop) when %rowcount >5

end;
/



-- ===========================================
-- TASK D1: Course Roster
-- Student: Uwimpuhwe Luce Clemence ID: 20251IMA036 | Cyusa Salim ID: 29677
-- ===========================================

--comment: use cursor with a parameter to print rosters fro courses 101, 103 and 110

set serveroutput on

--declaring cursor with a parameter
declare 
cursor course_cursor (p_course_id number) is
    select s.first_name || s.last_name as student_name, e.score, e.grade
    from enrollments e
    join students s on e.student_id=s.student_id
    where e.course_id=p_course_id
    order by e.score desc nulls last;
    
--variables fro course information adn counts
v_course_name courses.course_name%type;
v_course_code courses.course_code%type;
v_total_students number;
v_grade_count number;
v_avg_score number;

begin

--processing courses specifically 101, 103 and 110
for v_course_id in 101..110 loop
if v_course_id in(101, 103, 110) then

begin
    select course_name, course_code into v_course_name, v_course_code
    from courses
    where course_id=v_course_id;
exception 
when no_data_found then
v_course_name:='Unknown course';
v_course_code:='N/A';

end;

dbms_output.put_line('==================================================');
dbms_output.put_line('Course: ' ||v_course_code|| ' - ' ||v_course_name);
dbms_output.put_line('==================================================');

v_total_students:=0;
v_grade_count:=0;
v_avg_score:=0;

--cursor for loop 
for student_rec in course_cursor(v_course_id) loop
v_total_students:= v_total_students + 1;

-- if to display whether they are graded or not
if student_rec.score is null then
dbms_output.put_line(rpad(student_rec.student_name, 30) || ' | Not graded');
else
v_grade_count := v_grade_count + 1;
v_avg_score:= v_avg_score + student_rec.score;
dbms_output.put_line(rpad(student_rec.student_name, 30) || ' | ' || student_rec.score|| ' ('|| student_rec.grade || ')');
end if;

end loop;

if v_total_students=0 then
dbms_output.put_line(' no students enrolled');
else
dbms_output.put_line('total students: ' || v_total_students);
dbms_output.put_line('students graded : ' || v_grade_count);
    if v_grade_count>0 then
    v_avg_score:= round((v_avg_score /v_grade_count), 1);
    dbms_output.put_line('average score (graded): ' || v_avg_score);
    else 
    dbms_output.put_line('average score: no graded score');
    end if;
   end if;
  end if;
end loop;

end;
/



-- ===========================================
-- TASK D2: Staff Above Their Department Average
-- Student: Uwimpuhwe Luce Clemence ID: 20251IMA036 | Cyusa Salim ID: 29677
-- ===========================================

--comment: uses an outer cursor over departments and an inner cursor with two parameters to find employees earning above their department average
 
set serveroutput on

DECLARE
-- Outer cursor: all departments
CURSOR dept_cursor IS
    SELECT department_id, department_name
    FROM departments
    ORDER BY department_name;
    
-- Inner cursor: employees above a minimum salary in a department
CURSOR emp_cursor (p_department VARCHAR2, p_min_salary NUMBER) IS
    SELECT first_name || ' ' || last_name AS full_name, salary, job_title
    FROM employees
    WHERE department = p_department AND salary > p_min_salary
    ORDER BY salary DESC;
    
-- Variables
v_dept_avg_salary NUMBER;
v_dept_emp_count  NUMBER;
v_dept_name       departments.department_name%TYPE;
v_total_listed    NUMBER := 0;
    
BEGIN
DBMS_OUTPUT.PUT_LINE('========================================');
DBMS_OUTPUT.PUT_LINE('STAFF ABOVE DEPARTMENT AVERAGE');
DBMS_OUTPUT.PUT_LINE('========================================');
    
-- Outer loop: process each department
FOR dept_rec IN dept_cursor LOOP
    v_dept_name := dept_rec.department_name;
        
-- Calculate department average salary
    SELECT NVL(AVG(salary), 0), COUNT(*) INTO v_dept_avg_salary, v_dept_emp_count
    FROM employees
    WHERE department = v_dept_name;
        
DBMS_OUTPUT.PUT_LINE('Department: ' || v_dept_name);
DBMS_OUTPUT.PUT_LINE('Average Salary: $' || TO_CHAR(ROUND(v_dept_avg_salary, 2), '999,999.99'));

        
-- Check if department has staff
IF v_dept_emp_count = 0 THEN
DBMS_OUTPUT.PUT_LINE('No staff in this department');
ELSE
-- Inner loop: employees above department average
FOR emp_rec IN emp_cursor(v_dept_name, v_dept_avg_salary) LOOP
v_total_listed := v_total_listed + 1;
DBMS_OUTPUT.PUT_LINE(RPAD(emp_rec.full_name, 25) || ' | ' || '$' || TO_CHAR(emp_rec.salary, '999,999') || ' | ' || 'Above avg by $' || TO_CHAR(ROUND(emp_rec.salary - v_dept_avg_salary, 2), '999,999.99'));
END LOOP;
            
-- If no employees above average
IF v_total_listed = 0 THEN
DBMS_OUTPUT.PUT_LINE('No employees above department average');
    END IF;
END IF;
    
END LOOP;
    
DBMS_OUTPUT.PUT_LINE('Total employees listed across all departments: ' || v_total_listed);
    
END;
/



-- ===========================================
-- TASK E1: One Cursor, Three Reports. 
-- Student: Uwimpuhwe Luce Clemence ID: 20251IMA036 | Cyusa Salim ID: 29677
-- ===========================================

--comment:SYS_REFCURSOR to generate different reports based on v_report

SET SERVEROUTPUT ON;

DECLARE
-- Declare cursor variable
v_cursor SYS_REFCURSOR;
v_report VARCHAR2(20);
v_student_id students.student_id%TYPE;
v_full_name  VARCHAR2(100);
v_gpa  students.gpa%TYPE;
v_enrollment_date students.enrollment_date%TYPE;
v_row_count NUMBER := 0;
    
BEGIN
-- Test with each report type (HONOURS, PROBATION, NEW_INTAKE, INVALID)
v_report := 'HONOURS';  
    
DBMS_OUTPUT.PUT_LINE('=== REPORT: ' || v_report || ' ===');
DBMS_OUTPUT.PUT_LINE('');
    
-- Open cursor variable for different queries based on report type
IF v_report = 'HONOURS' THEN

OPEN v_cursor FOR
    SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
    FROM students
    WHERE gpa >= 3.7
    ORDER BY gpa DESC;
            
ELSIF v_report = 'PROBATION' THEN
    OPEN v_cursor FOR
    SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
    FROM students
    WHERE gpa < 3.0
    ORDER BY gpa ASC;
            
ELSIF v_report = 'NEW_INTAKE' THEN
    OPEN v_cursor FOR
        SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
        FROM students
        WHERE enrollment_date >= DATE '2024-09-01'
    ORDER BY enrollment_date DESC;
            
ELSE
DBMS_OUTPUT.PUT_LINE('Unknown report type');

END IF;
    
-- Fetch rows with common loop (only if cursor was opened)
IF v_report IN ('HONOURS', 'PROBATION', 'NEW_INTAKE') THEN
   LOOP
     FETCH v_cursor INTO v_student_id, v_full_name, v_gpa, v_enrollment_date;
     EXIT WHEN v_cursor%NOTFOUND;
            
    v_row_count := v_row_count + 1;
DBMS_OUTPUT.PUT_LINE( v_row_count || '. ' || v_full_name || ' (' || v_student_id || ') | ' || 'GPA: ' || v_gpa || ' | ' || 'Enrolled: ' || TO_CHAR(v_enrollment_date, 'YYYY-MM-DD'));
END LOOP;
        
-- Print row count using cursor %ROWCOUNT
DBMS_OUTPUT.PUT_LINE('Total rows: ' || v_cursor%ROWCOUNT);
        
-- Close the cursor
CLOSE v_cursor;
END IF;
    
END;
/


-- ===========================================
-- TASK F1: Score Curve for Introduction to Programming.
-- Student: Uwimpuhwe Luce Clemence ID: 20251IMA036 | Cyusa Salim ID: 29677
-- ===========================================

--comment: use FOR UPDATE to lock rows and WHERE CURRENT OF to update and applies a score curve to course 101 graded enrollments below 80.

SET SERVEROUTPUT ON;

DECLARE
-- Declare cursor with FOR UPDATE for graded enrollments below 80
CURSOR curve_cursor IS
    SELECT e.enrollment_id, e.student_id, e.score, e.grade
    FROM enrollments e
    WHERE e.course_id = 101 AND e.score IS NOT NULL AND e.score < 80
    FOR UPDATE OF e.score, e.grade;
    
-- Variables
v_new_score    NUMBER;
v_new_grade    VARCHAR2(2);
v_curved_count NUMBER := 0;
    
BEGIN

DBMS_OUTPUT.PUT_LINE('Applying 3-point curve to scores below 80');
DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    
-- Cursor FOR loop with FOR UPDATE
    FOR rec IN curve_cursor LOOP
-- Calculate new score (add 3 points, cap at 100)
    v_new_score := LEAST(rec.score + 3, 100);
        
-- Recalculate letter grade using Assignment 2 scale
    CASE
        WHEN v_new_score >= 90 THEN 
        v_new_grade := 'A';
        WHEN v_new_score >= 80 THEN 
        v_new_grade := 'B';
        WHEN v_new_score >= 70 THEN 
        v_new_grade := 'C';
        WHEN v_new_score >= 60 THEN 
        v_new_grade := 'D';
        ELSE 
        v_new_grade := 'F';
    END CASE;
        
-- Update using WHERE CURRENT OF
    UPDATE enrollments
    SET score = v_new_score, grade = v_new_grade
    WHERE CURRENT OF curve_cursor;
        
v_curved_count := v_curved_count + 1;

DBMS_OUTPUT.PUT_LINE( 'Student ' || rec.student_id || ': ' ||rec.score || ' (' || rec.grade || ') -> ' ||v_new_score || ' (' || v_new_grade || ')' );
END LOOP;
    
DBMS_OUTPUT.PUT_LINE('----------------------------------------');
DBMS_OUTPUT.PUT_LINE('Total enrollments curved: ' || v_curved_count);
    
-- Rollback to get original database back
-- COMMIT would have permanently applied these score changes
ROLLBACK;
DBMS_OUTPUT.PUT_LINE('Changes rolled back');
    
END;
/

--What FOR UPDATE protects against and when locks are released ?
-- FOR UPDATE locks the selected rows, preventing other sessions from modifying or deleting them until the transaction completes. it prevents lost updates and ensures data consistency during the update process.
-- The row locks are released when the transaction ends - either by commit or rollback or when the session terminates. for example here it was released by rollback.



-- ===========================================
-- TASK G1: Computer Science Course Performance Report.
-- Student: Uwimpuhwe Luce Clemence ID: 20251IMA036 | Cyusa Salim ID: 29677
-- ===========================================

--comment: It uses an explicit outer cursor, inner parameterized cursor, and CASE and produces a comprehensive performance report for CS courses

SET SERVEROUTPUT ON;

DECLARE
-- Outer cursor: Computer Science courses in course_code order
CURSOR cs_course_cursor IS
    SELECT course_id, course_code, course_name, instructor, max_students
    FROM courses
    WHERE department = 'Computer Science'
    ORDER BY course_code;
    
-- Inner cursor: enrollments for a specific course
CURSOR enrollment_cursor (p_course_id NUMBER) IS
    SELECT s.student_id, s.first_name || ' ' || s.last_name AS student_name, e.score, e.grade
    FROM enrollments e
    JOIN students s ON e.student_id = s.student_id
    WHERE e.course_id = p_course_id
    ORDER BY e.score DESC NULLS LAST;
    
-- Outer cursor record
course_rec cs_course_cursor%ROWTYPE;
    
-- Variables 
v_enrolled_count    NUMBER;
v_graded_count      NUMBER;
v_min_score         NUMBER;
v_max_score         NUMBER;
v_avg_score         NUMBER;
v_label             VARCHAR2(20);

v_below_avg_count   NUMBER;
v_below_avg_names   VARCHAR2(500);
    
v_courses_processed NUMBER := 0;
v_highest_avg       NUMBER := 0;
v_highest_avg_course VARCHAR2(100);
v_total_below_avg   NUMBER := 0;
    
BEGIN
DBMS_OUTPUT.PUT_LINE('================================================');
DBMS_OUTPUT.PUT_LINE('COMPUTER SCIENCE COURSE PERFORMANCE REPORT');
DBMS_OUTPUT.PUT_LINE('================================================');
    
-- Outer loop: process each CS course with OPEN/FETCH/CLOSE
OPEN cs_course_cursor;
    
LOOP
  FETCH cs_course_cursor INTO course_rec;
  EXIT WHEN cs_course_cursor%NOTFOUND;
        
v_courses_processed := v_courses_processed + 1;
        
DBMS_OUTPUT.PUT_LINE('------------------------------------------------');
DBMS_OUTPUT.PUT_LINE('Course: ' || course_rec.course_code || ' - ' ||  course_rec.course_name);
DBMS_OUTPUT.PUT_LINE('Instructor: ' || course_rec.instructor);
DBMS_OUTPUT.PUT_LINE('------------------------------------------------');
        
-- Initialize
v_enrolled_count := 0;
v_graded_count := 0;
v_min_score := NULL;
v_max_score := NULL;
v_avg_score := 0;
v_below_avg_count := 0;
v_below_avg_names := '';
        
-- First pass: count enrollments and calculate statistics
    FOR enr_rec IN enrollment_cursor(course_rec.course_id) LOOP
    v_enrolled_count := v_enrolled_count + 1;
            
IF enr_rec.score IS NOT NULL THEN
    v_graded_count := v_graded_count + 1;
    v_avg_score := v_avg_score + enr_rec.score;
                
    IF v_min_score IS NULL OR enr_rec.score < v_min_score THEN
        v_min_score := enr_rec.score;
        END IF;
                
        IF v_max_score IS NULL OR enr_rec.score > v_max_score THEN
            v_max_score := enr_rec.score;
        END IF;
    END IF;
END LOOP;
        
-- Calculate average
    IF v_graded_count > 0 THEN
     v_avg_score := ROUND(v_avg_score / v_graded_count, 2);
    ELSE
     v_avg_score := NULL;
    END IF;
        
-- Display enrollment info
DBMS_OUTPUT.PUT_LINE('Enrolled: ' || v_enrolled_count || ' of ' || course_rec.max_students || ' max');
DBMS_OUTPUT.PUT_LINE('Graded: ' || v_graded_count);
        
-- score statistics and determine label
    IF v_graded_count = 0 THEN
    v_label := 'No results yet';
    DBMS_OUTPUT.PUT_LINE('Score Range: N/A');
    DBMS_OUTPUT.PUT_LINE('Average: N/A');
    ELSE
-- Determine label using CASE
            CASE
                WHEN v_avg_score >= 85 THEN 
                v_label := 'Strong';
                WHEN v_avg_score >= 75 THEN 
                v_label := 'Satisfactory';
                ELSE v_label := 'Needs Attention';
            END CASE;
            
    DBMS_OUTPUT.PUT_LINE('Score Range: ' || v_min_score || ' - ' || v_max_score);
    DBMS_OUTPUT.PUT_LINE('Average: ' || v_avg_score);
    END IF;
        
DBMS_OUTPUT.PUT_LINE('Label: ' || v_label);
        
-- highest average course
IF v_avg_score IS NOT NULL AND v_avg_score > v_highest_avg THEN
    v_highest_avg := v_avg_score;
    v_highest_avg_course := course_rec.course_code || ' - ' || course_rec.course_name;
END IF;
        
-- Second pass: find students below course average
    IF v_graded_count > 0 AND v_avg_score IS NOT NULL THEN
        FOR enr_rec IN enrollment_cursor(course_rec.course_id) LOOP
    IF enr_rec.score IS NOT NULL AND enr_rec.score < v_avg_score THEN
         v_below_avg_count := v_below_avg_count + 1;
        v_total_below_avg := v_total_below_avg + 1;
                    
 IF v_below_avg_names IS NOT NULL AND v_below_avg_names != '' THEN
    v_below_avg_names := v_below_avg_names || ', ';
 END IF;
    v_below_avg_names := v_below_avg_names || enr_rec.student_name;
 END IF;
END LOOP;
            
    IF v_below_avg_count > 0 THEN
        DBMS_OUTPUT.PUT_LINE('');
         DBMS_OUTPUT.PUT_LINE('Students below course average:');
        DBMS_OUTPUT.PUT_LINE(v_below_avg_names);
     ELSE
        DBMS_OUTPUT.PUT_LINE('No students below course average');
     END IF;
END IF;
        
END LOOP;
    
-- Close outer cursor
 CLOSE cs_course_cursor;

DBMS_OUTPUT.PUT_LINE('================================================');
DBMS_OUTPUT.PUT_LINE('SUMMARY');
DBMS_OUTPUT.PUT_LINE('================================================');
DBMS_OUTPUT.PUT_LINE('Courses processed: ' || v_courses_processed);
    
IF v_highest_avg > 0 THEN
DBMS_OUTPUT.PUT_LINE('Highest average course: ' || v_highest_avg_course ||  ' (Average: ' || v_highest_avg || ')');
ELSE
DBMS_OUTPUT.PUT_LINE('Highest average course: No graded courses');
END IF;
    
DBMS_OUTPUT.PUT_LINE('Total students below course average: ' || v_total_below_avg);
DBMS_OUTPUT.PUT_LINE('================================================');
    
END;
/
