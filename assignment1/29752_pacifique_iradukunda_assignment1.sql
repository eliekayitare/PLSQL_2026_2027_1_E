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
 
-- ===================================================================================
 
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
 
