--Section A

--A1. All student with gpa of 3.5 or higher and ordered from high to low 
select first_name as Firstname, last_name as Lastname, email as Email from students where gpa >= 3.5 order by gpa desc;

--A2. Department of Computer Science carry 4 credit and showing course name, course code and instructor
select c.course_name as Coursename, c.course_code as Coursecode, c.instructor as Instructor from courses  c 
inner join departments d on c.department = d.department_name where d.department_name = 'Computer Science' and c.credits = 4;

--A3. Grading students if is good at gpa , Probation or fail using Case
select first_name ||' '|| last_name as Fullname, gpa as GPA,
case when gpa >= 3.7 then 'Honors' 
when gpa between 3.0 and 3.6 then 'Good' 
else 'Probation' end as StudentLevel from students;

--A4. students whose email ends with @email.com and enrollment_date is on or after 1-Jan-2024.
select first_name ||' '|| last_name as Fullname, enrollment_date as EnrollDate from students where email like '%@email.com'
and enrollment_date > date'2024-01-01' order by enrollment_date asc; 

--Section B

--B1. Display avg salary of employees in each department and rounding by 2 to decimal place 
select d.department_name as department, round(avg(e.salary),2) as AVGsalary from departments d 
inner join employees e on d.department_name = e.department group by d.department_name order by avg(e.salary) desc;

--B2. Count the number of enrollment records for each course and use left join to fetch all courses even the one has zero enrollment
select c.course_name as CourseName, count(e.course_id) as EnrollCount from courses c left join 
enrollments e on c.course_id = e.course_id group by c.course_name order by count(e.course_id) desc;

--B3. using having only the courses that have more than 5 enrollments
select c.course_name as CourseName, count(e.course_id) as EnrollCount from courses c inner join enrollments e 
on c.course_id = e.course_id group by c.course_name having count(e.course_id)>5 order by count(e.course_id) desc;

--B4.Calculate each students average score across their enrollments and null value not included
select s.first_name ||' '|| s.last_name as Fullname, round(avg(e.score),1) as AVGScore from students s inner join
enrollments e on s.student_id = e.student_id where e.score is not null group by s.first_name, s.last_name;

--B5. Highest and lowest and average gpa of student in single line
select max(gpa) as Highest, min(gpa) as Lowest, round(avg(gpa),2)as AVG_GPA from students;

--Section C

--C1. using inner join to select in student ,enrollment and course tables
select s.first_name ||' '|| s.last_name as Fullname, c.course_name as COurseName, e.grade as grade from students s inner join 
enrollments e on s.student_id = e.student_id inner join courses c on e.course_id = c.course_id;

--C2.Every courses and its budget based on department we use lft join even if there is no matching department in budget
select c.course_name as courseName, d.budget as budget from courses c left join departments d on c.department = d.department_name;

--C3. Use a self-join to match each employee with their manager the LEFT JOIN keeps employees who do not have a manager 
--COALESCE and nvl is the function to replaces NULL with 'No Manager' but there no manager appear!! 
select e.first_name ||' '|| e.last_name as Fullname, COALESCE(m.first_name||' '|| m.last_name, 'No manager') as managerName 
from employees e left join employees m on e.manager_id = m.employee_id; 

--C4. To find students who have no enrollment records and LEFT JOIN keeps every student, including those with no match
SELECT s.first_name as FirstName, s.last_name as LastName, s.email as Email FROM students s
LEFT JOIN enrollments e on s.student_id = e.student_id WHERE e.student_id IS NULL;


--C5.Show every department, its manager, and the number of employees working in that department
--LEFT JOIN keeps departments even if they have no employees or no assigned manager
SELECT d.department_name as DepartmentName, COALESCE(m.first_name || ' ' || m.last_name, 'No Manager') as ManagerName,
COUNT(e.employee_id) as EmployeeCount FROM departments d LEFT JOIN employees m on d.manager_id = m.employee_id
LEFT JOIN employees e on e.department = d.department_name GROUP BY d.department_name,m.employee_id, m.first_name,
m.last_name ORDER BY d.department_name;

--Section D

--D1.To list students enrolled in PL/SQL Programming (CS202) using subqueries
SELECT first_name as FirstName, last_name as LastName FROM students WHERE student_id IN (
SELECT student_id FROM enrollments WHERE course_id = ( SELECT course_id FROM courses WHERE course_code = 'CS202'));
 
--D2.to fiind courses whose average enrollment score is higher than the overall average score.
SELECT c.course_name as CourseName FROM courses c WHERE (SELECT AVG(e.score) FROM enrollments e WHERE e.course_id = c.course_id)
> ( SELECT AVG(e2.score) FROM enrollments e2);

--D3.to find employees whose salary is the highest within their own department using subquery
SELECT e.first_name || ' ' || e.last_name as EmployeeName, e.salary as Salary, e.department as Department FROM employees e
WHERE e.salary = ( SELECT MAX(e2.salary) FROM employees e2  WHERE e2.department = e.department);

--D4.Courses that have never had an enrollment using subquery
SELECT course_name as CourseName FROM courses WHERE course_id NOT IN (SELECT course_id FROM enrollments);

--Section E

--E1.Add a new column advisor_id NUMBER to the STUDENTS table
ALTER TABLE students add (advisor_id number, CONSTRAINT fk_students_advisor FOREIGN KEY (advisor_id)
REFERENCES employees(employee_id));

--E2.UPDATE statement that raises the salary of every employee in the "Engineering" department by 5%
UPDATE employees SET salary = salary * 0.05 WHERE department = 'Engineering';

--E3. DELETE statement that removes all enrollments with status = 'Active' and agrade of 'C' and a score below 73
SELECT * FROM enrollments WHERE status = 'Active' AND grade = 'C' AND score < 73; -- only two going tobe deleted
delete FROM enrollments WHERE status = 'Active' AND grade = 'C' AND score < 73;

--E4.Creating view table
CREATE VIEW honor_roll AS SELECT first_name ||' '|| last_name as fullname, gpa as gpa, enrollment_date as EnrolDate
FROM students WHERE gpa >= 3.7 ORDER BY gpa DESC;
SELECT * FROM honor_roll;

--Section F

--F1. Using RANK function to ranking student gpa based on enrollemnt date and gpa
SELECT first_name ||' '|| last_name as fullname, gpa as gpa, enrollment_date as EnrolDate,
RANK() OVER ( PARTITION BY enrollment_date ORDER BY GPA DESC) as gpa_rank FROM students ORDER BY enrollment_date, gpa_rank desc;












