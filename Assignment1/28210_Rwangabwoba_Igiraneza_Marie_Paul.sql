declare
list

set serveroutput on
    begin
    dbms_output.put_line('hello world');
    end;
    /
    
    
declare
varchar2()
number
Date
BOOLEAN
begin
end;
/

declare
names varchar2(30):='AB';
salary number:=456746;
begin
dbms_output.put_line('My name is: ' || names);
dbms_output.put_line('salary is: ' || salary);
end;
/

names char prompt 'enter your names:';
salary number prompt 'enter your salary:';
declare
v_names varchar2(30):='&names';
v_salary number:=&salary;
begin
dbms_output.put_line('My name is: ' || v_names);
dbms_output.put_line('salary is: ' || v_salary);
end;
/
emp_id number prompt 'Enter your employee id:';

declare
v_emp_id number:=&emp_id;
v_first_name varchar2(50);
v_last_name varchar2(50);
v_salary number;
begin
select first-name, last_name, salary into v_first_name, v_last_name,v_salary
from employees where 
employee_id=v_emp_id;
dbms_output.put_line(v_first_name);
dbms_output.put_line(v_last_name);
dbms_output.put_line(v_salary);
exception
when no_data_found then
dbms_output.put_line('No employee matching the specified ID:' || v_emp_id || 'exists from the database');
when others then
dbms_output.put_line('The system is busy');




exception 
when no_data_found then
dbms_output.put_line('no data found');

when others then
dbms_output.put_line('An error occured!!');
end;
/



set serveroutput on
accept empid number prompt 'Enter the employee ID';
declare
v_empid number:=&empid;
v_first_name varchar2(50);
v_last_name varchar2(40);
v_salary number;
v_salary_category varchar2(50);
begin
select first_name,last_name,salary into v_first_name,
v_last_name,
v_salary from employees where employee_id=v_empid;
case 
when v_salary>=80000 then
v_salary_category:='Directors';
when v_salary>=60000 and v_salary<80000 then
v_salary_category:='Managers';
when v_salary>=40000 and v_salary<60000 then
v_salary_category:='Senior STAFF';
when v_salary>0 and v_salary<40000 then
v_salary_category:='STAFF';
else
v_salary_category:='INVALID';
end case;

dbms_output.put_line(v_first_name);
dbms_output.put_line(v_last_name);
dbms_output.put_line(v_salary);
dbms_output.put_line(v_salary_category);
exception

when no_data_found then
dbms_output.put_line('No employee matching '|| v_empid || 
' exists from the database');
end;
/


//LOOPS 
declare 
counter number:=1;
begin
loop
dbms_output.put_line(counter);
counter:=counter+1;
exit when counter>10;
end loop;
end;
/

begin

for i in 1..10 loop
dbms_output.put_line(i);
end loop;

end;
/



begin

for i in 1..10 loop
if i=2 then 
--exit;
continue;
end if;
dbms_output.put_line(i);
end loop;

end;
/




BEGIN
    FOR i IN 1..10 LOOP
        IF MOD(i, 2) = 0 THEN
            DBMS_OUTPUT.PUT_LINE(i);
        END IF;
    END LOOP;
END;
/





// A1: List first name, last name, and email of students with GPA >= 3.5, ordered highest to lowest GPA.
SELECT first_name, last_name, email, gpa
FROM students 
WHERE gpa >= 3.5 
ORDER BY gpa DESC;

// A2: List courses in 'Computer Science' department with 4 credits. Show name, code, instructor.
SELECT course_name, course_code, instructor 
FROM courses 
WHERE department = 'Computer Science' AND credits = 4;

// A3: Using CASE, report every student's name and standing.
SELECT first_name, last_name,
       CASE 
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 AND gpa < 3.7 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;


-- A4: List students with email domain 'email.com' enrolled on/after 2024-01-01.
SELECT first_name, last_name, enrollment_date 
FROM students 
WHERE email LIKE '%@email.com' 
  AND enrollment_date >= DATE '2024-01-01' 
ORDER BY enrollment_date ASC;


// B1: For each department, show dept name and average salary rounded to 2 decimals.
SELECT department, ROUND(AVG(salary), 2) AS avg_salary 
FROM employees 
GROUP BY department 
ORDER BY avg_salary DESC;


// B2: Show each course's name and count of enrolled students (include zero enrollments).
SELECT c.course_name, COUNT(e.student_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_name
ORDER BY enrollment_count DESC;


// B3: Using HAVING, list only courses with more than 5 enrollments.
SELECT c.course_name, COUNT(e.student_id) AS enrollment_count
FROM courses c
JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_name
HAVING COUNT(e.student_id) > 5;


-- B4: For each student, show full name and average score (only those with non-NULL scores).
SELECT s.first_name || ' ' || s.last_name AS full_name, ROUND(AVG(e.score), 1) AS avg_score
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name;


-- B5: Highest, lowest, and average GPA in a single query.
SELECT MAX(gpa) AS highest_gpa, MIN(gpa) AS lowest_gpa, ROUND(AVG(gpa), 2) AS avg_gpa 
FROM students;


-- C1: List each enrollment as student full name, course name, and grade (inner join).
SELECT s.first_name || ' ' || s.last_name AS student_full_name, c.course_name, e.grade
FROM enrollments e
JOIN students s ON e.student_id = s.student_id
JOIN courses c ON e.course_id = c.course_id;


-- C2: List every course with the department's budget (LEFT JOIN).
SELECT c.course_name, d.budget
FROM courses c
LEFT JOIN departments d ON c.department = d.department_name;


-- C3: Self-join on EMPLOYEES to show employee next to manager (NVL for 'No Manager').
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       NVL(m.first_name, 'No') || ' ' || NVL(m.last_name, 'Manager') AS manager_name
FROM employees e
LEFT JOIN employees m ON e.manager_id = m.employee_id;

-- C4: List all students with NO enrollments at all (using LEFT JOIN).
SELECT s.first_name || ' ' || s.last_name AS student_name
FROM students s
LEFT JOIN enrollments e ON s.student_id = e.student_id
WHERE e.student_id IS NULL;

-- C5: List every department with manager name and number of employees.
SELECT d.department_name,
       NVL(m.first_name, 'No') || ' ' || NVL(m.last_name, 'Manager') AS manager_name,
       COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees m ON d.manager_id = m.employee_id
LEFT JOIN employees e ON d.department_name = e.department
GROUP BY d.department_name, m.first_name, m.last_name;

-- D1: Using a subquery, list names of students enrolled in 'PL/SQL Programming' (CS202).
SELECT first_name || ' ' || last_name AS student_name
FROM students
WHERE student_id IN (
    SELECT student_id FROM enrollments 
    WHERE course_id = (SELECT course_id FROM courses WHERE course_code = 'CS202')
);

-- D2: Using a correlated subquery, list courses whose average score is above overall average.
SELECT c.course_name
FROM courses c
WHERE (SELECT AVG(e.score) FROM enrollments e WHERE e.course_id = c.course_id) > 
      (SELECT AVG(score) FROM enrollments);


-- D3: Find employee(s) with the highest salary in their own department (correlated subquery).
SELECT e.first_name || ' ' || e.last_name AS employee_name, e.department, e.salary
FROM employees e
WHERE e.salary = (
    SELECT MAX(salary) FROM employees WHERE department = e.department
);

-- D4: Using IN with a subquery, list courses that have never had an enrollment.
SELECT course_name
FROM courses
WHERE course_id NOT IN (SELECT course_id FROM enrollments);


-- E1: Add a new column advisor_id to STUDENTS referencing employees.
ALTER TABLE students ADD advisor_id NUMBER REFERENCES employees(employee_id);

-- E2: Update salary of every employee in 'Engineering' by 5%.
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';

-- E3: Confirm SELECT before DELETE.
-- Verification SELECT:
SELECT * FROM enrollments 
WHERE status = 'Active' AND grade = 'C' AND score < 73;


-- E3: Deletion.
DELETE FROM enrollments 
WHERE status = 'Active' AND grade = 'C' AND score < 73;


-- E4: Create view honor_roll and select from it.
CREATE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name, gpa, enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

-- Check the view:
SELECT * FROM honor_roll;

-- F1: Using a window function, rank students by GPA within their enrollment cohort.
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date,
       gpa,
       DENSE_RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS gpa_rank
FROM students;