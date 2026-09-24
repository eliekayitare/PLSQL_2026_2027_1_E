--Section A: Filtering, Sorting, and Expression

--A1. List the first name, last name, and email of all students with a GPA of 3.5 or higher,
--ordered from highest to lowest GPA.

   select first_name,last_name,email from students where gpa >= 3.5 order by gpa desc;

--A2. List all courses in the "Computer Science" department that carry 4 credits, showing
--course name, course code, and instructor.

   select course_name,course_code,instructor from courses where department = 'Computer Science' AND credits = 4;
 
--A3. Using CASE, produce a report of every student's name and a new column standing that
--shows 'Honors' for GPA ? 3.7, 'Good' for GPA between 3.0 and 3.69, and 'Probation' for anything
--below 3.0.

   select first_name,last_name,
   case
   when gpa >= 3.7 then 'Honors'
   when gpa >=3 and gpa <=3.69 then 'Good'
   else 'probation'
   end as Standing from students;
 
 
--A4. List all students whose email domain is email.com and who enrolled on or after 1-
--JAN-2024, showing name and enrollment date, sorted by enrollment date. (Use enrollment_date
--from STUDENTS, not ENROLLMENTS.)

   select first_name, last_name,enrollment_date from students 
   where email LIKE '%email.com' and enrollment_date >=DATE '2024-01-01' order by enrollment_date;
 
-- =====================================================================================================================
--Section B: Aggregation and Grouping
 
 --B1. For each department, show the department name and the average salary of its
--employees, rounded to 2 decimal places. Order by average salary descending.

    select department,round(avg(salary),2) as Average_Salary from employees group by Department order by avg(salary) desc;
 
--B2. Show each course's course name and how many students are enrolled in it (count of
--rows in ENROLLMENTS per course_id), including courses with zero enrollments. Order by
--enrollment count descending.
   select c.course_name,count(e.course_id) as Number_Of_Enrollment from courses c
   left join enrollments e ON c.course_id = e.course_id group by c.course_name 
   order by Number_Of_enrollment desc; 
 
--B3. Using HAVING, list only the courses that have more than 5 enrollments.
 
   select c.course_name,count(e.course_id) as Number_Of_Enrollment from courses c 
   left join enrollments e on c.course_id = e.course_id group by course_name
   having  count(e.course_id) > 5 ;
 
--B4. For each student, show their full name and their average score across all their
--enrollments, but only include students who have at least one enrollment with a non-NULL score.
--Round the average to 1 decimal place.

  select s.first_name||' '||s.last_name as Full_Name , round(avg(e.score),1) As Average_Score from students s
  join enrollments e ON s.student_id = e.student_id group by s.first_name,s.last_name having count(e.score)>0;
 
--B5. Find the highest, lowest, and average GPA across all students in a single query, each
--in its own labeled column.

  select max(gpa) as Highest_Gpa, min(gpa) as Lowest_Gpa, avg(gpa) as Average_Gpa from students;

--=====================================================================================================================
--Section C: Joins

--C1. List each enrollment as: student full name, course name, and grade. For all enrollments,
--using an inner join across the three relevant tables.

   select s.first_name||' '||s.last_name as full_name, c.course_name, e.grade from students s 
   inner join enrollments e ON s.student_id = e.student_id inner join courses c 
   ON c.course_id = e.course_id ;
   
--C2. List every course together with the department's budget for the department that offers
--it (match on courses.department to departments.department_name). Include courses even if no
--matching department budget is found.

   select c.course_name, c.department, d.budget from courses c left join departments d 
   ON c.department = d.department_name;

--C3. Using a self-join on EMPLOYEES, list every employee's name next to their manager's
--name. For employees with no manager, show 'No Manager' instead of NULL.

   select e.first_name||' '||e.last_name as employee_name, 
   CASE 
   when e.manager_id IS null then 'No Manager'
   else m.first_name ||' '||m.last_name 
   end as manager_name
   FROM employees e left join employees m 
   ON e.manager_id = m.employee_id;
   
--C4. List all students who have no enrollments at all (use a JOIN and filter for the missing
--side; do not use a subquery here).

   select s.student_id, s.first_name||' '||s.last_name as full_name from students s
   left join enrollments e on s.student_id = e.student_id where e.student_id is null;

--C5. List every department along with the name of its manager (join
--DEPARTMENTS.manager_id to EMPLOYEES.employee_id), and the number of employees in
--that department (from EMPLOYEES.department matching by name). One row per department.
   
   select d.department_name, m.first_name ||' '||m.last_name as Manage_Name,count(e.department) as number_of_employees
   from departments d left join employees m on  d.manager_id = m.employee_id left join employees e on
   d.department_name = e.department group by d.department_name, m.first_name, m.last_name;

--=====================================================================================================================
--Section D: Subqueries

--D1. Using a subquery (not a join), list the names of students who are enrolled in "PL/SQL
--Programming" (course code CS202).

   select first_name||' '||last_name as full_name from students where student_id IN
   (select student_id from enrollments where course_id IN(select course_id from courses
   where course_code = 'CS202'));
   
--D2. Using a correlated subquery, list every course whose average enrollment score is above
--the overall average score across all enrollments.

   select c.course_id, c.course_name from courses c where(select avg(e.score) from
   enrollments e where e.course_id = c.course_id) > (select avg(score) from
   enrollments );

--D3. Find the employee(s) with the highest salary in their own department, using a correlated
--subquery (i.e., the employee's salary equals the max salary among employees in the same
--department).

   select e.first_name||' '||e.last_name as employee_name, e.department,
   e.salary from employees e where e.salary = (select max(e2.salary) from
   employees e2 where e2.department = e.department);
   
--D4. Using IN with a subquery, list the names of courses that have never had a single
--enrollment.

   select course_name from courses where course_id NOT IN(select course_id from enrollments );
--======================================================================================================================
--Section E: Data Definition & Manipulation

--E1. Add a new column advisor_id NUMBER to the STUDENTS table, referencing
--employees(employee_id). Write the ALTER TABLE statement (do not just describe it).

   alter table students add(advisor_id number CONSTRAINT
   fk_students_advisor REFERENCES employees(employee_id));
   
--E2. Write an UPDATE statement that raises the salary of every employee in the
--"Engineering" department by 5%.

    --CHECKING WHICH RWOS WILL CHANGE
   select first_name ,salary from employees where department = 'Engineering';

   
   update  employees set salary = (salary + (salary * 5/100))
   where department = 'Engineering';

--E3. Write a DELETE statement that removes all enrollments with status = 'Active' and a
--grade of 'C' and a score below 73. Before writing the DELETE, write the equivalent SELECT you
--used to confirm which rows would be affected (include both in your submission).

--wnrollments with status = 'Active' and a grade of 'C' and a score below 73.
   select * from enrollments where status = 'Active' and grade = 'C' and score <73;
   
--a DELETE statement that removes all enrollments with status = 'Active' and a
--grade of 'C' and a score below 73.

   delete from enrollments where status = 'Active' and grade ='C' and score <73;

--E4. Create a view called honor_roll that shows the full name, GPA, and enrollment date of
--every student with a GPA of 3.7 or above, ordered by GPA descending. Then write the single
--SELECT * FROM honor_roll query that would be used to check it.
   
--create a view called honor_roll that shows the full name, GPA, and enrollment date of
--every student with a GPA of 3.7 or above, ordered by GPA descending.

   create view honor_roll as select first_name||' '||last_name as full_name,
   gpa, enrollment_date from students where gpa >=3.7 order by gpa desc;

--checking view honor_roll

   select * from honor_roll;

--====================================================================================================================
--Section F: Bonus

--F1. Using a window function (RANK() or DENSE_RANK()), rank students by GPA
--within their own enrollment cohort (group by enrollment_date, treating each distinct date as a
--cohort). Show student name, enrollment date, GPA, and rank.

   select first_name||' '||last_name as Student_name, enrollment_date,gpa,
   rank() over(partition by enrollment_date order by gpa desc)as Gpa_Rank
   from students order by gpa_rank; 




