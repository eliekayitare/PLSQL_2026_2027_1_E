NAMES: HIRWA IMANZI Kelly
ID: 29567
Database Development with PL/SQL assignment README file

Section A: Filtering, Sorting, and Expressions
 A1:High GPA Students
. For the first time I ran this command SELECT first_name, last_name, email 
FROM students 
WHERE gpa >= 3.5 
ORDER BY gpa DESC;
 And I got 25 students who have GPA>= 3.5 and then I used this command SELECT first_name, last_name, email, gpa
FROM   students
WHERE  gpa >= 3.5
ORDER BY gpa DESC; to see every student's GPA and the result is that 5 of them have gpa of 3.9, 5 others have gpa of 3.8, 7 have 3.7 and 4 have 3.6 and 4 have exactly 3.5 gpa which mean out of 25 students 21 have gpa> 3.5 

A2:4-Credit CS Courses
For this I ran SELECT course_name, course_code, instructor 
FROM courses 
WHERE department = 'Computer Science' AND credits = 4;
 And 3 columns were given; course_name, course_code and instructor with 5 courses with their respective instructors and course_codes 

A3:Academic Standing Classification
For this I ran this command SELECT first_name, last_name, 
       CASE 
           WHEN gpa >= 3.7 THEN 'Honors' 
           WHEN gpa >= 3.0 AND gpa < 3.7 THEN 'Good' 
           ELSE 'Probation' 
       END AS standing 
FROM students;
And I got 50 students with 3 columns ; first_name, last_name, and standing and 17 out of 50 students were honors 25 had good and 8 had probation

A4:2024 Enrollments by Email Domain
Filtered for LIKE '%@email.com' and dates >= TO_DATE('2024-01-01'), ordered ascending. Using this command 
SELECT first_name, last_name, enrollment_date 
FROM students 
WHERE email LIKE '%@email.com' 
  AND enrollment_date >= TO_DATE('2024-01-01', 'YYYY-MM-DD') 
ORDER BY enrollment_date ASC;
And it gave out 25 students and 13 of them enrolled on 15 JAN 2024, and 12 enrolled 01 SEP 2024
 
Remember when you run above queries to check your filtering and sorting logics 

Section B: Aggregation and Grouping
B1: Average Salary by Department I used this query SELECT department, ROUND(AVG(salary), 2) AS average_salary
FROM employees
GROUP BY department
ORDER BY average_salary DESC;
So when you type this into your sql you should get 6 rows showing 
Mathematics                                                 82500
Computer Science                                         72133.33
Engineering                                              69666.67
Psychology                                                  67000
Computer                                                    65000
Science                                                          
Business                                                 57444.44 if not then check your data well 

B2: Course Enrollment Count
So here to get the results I wanted I used  this command SELECT c.course_name, COUNT(e.student_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_name, c.course_id
ORDER BY enrollment_count DESC;
Which if you have correct data in your database as required 15 rows will be selected and 2 with count of 10,1 with 9, 2 with 6, 5 with count of 4, 4 with 3
And 1 with count of 2

B3: Popular Courses Only 
So to get the best result here it's better to use this query SELECT c.course_name, COUNT(e.student_id) AS enrollment_count
FROM courses c
JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_name, c.course_id
HAVING COUNT(e.student_id) > 5; in my opinion because you will get 5 rows and for each course give it will have probably enrollment count more than 5

B4: Average Score Per Student
 To make sure that the average score is accurately calculated I used this query SELECT s.first_name || ' ' || s.last_name AS full_name, 
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name
HAVING COUNT(e.score) > 0; mainly the INNER JOIN and WHERE clause ensure we only evaluate students with non-null scores and you have to get all 50 students selected 

B5: Global GPA Stats
There different ways you can approach this but for me I searched for the shortest query that can lead to results with yielding errors and that query is this SELECT MAX(gpa) AS highest_gpa, MIN(gpa) AS lowest_gpa, 
ROUND(AVG(gpa), 2) AS average_gpa
FROM students; this gives you just 1 row containing 3 columns with all the required information .

Section C: Joins

C1: Full Transcript View
So right here it's somehow complicated but I chose to use 2 inner joins in this query SELECT s.first_name || ' ' || s.last_name AS full_name, 
       c.course_name, 
       e.grade
FROM enrollments e
INNER JOIN students s ON e.student_id = s.student_id
INNER JOIN courses c ON e.course_id = c.course_id;
which is good technique which helps to use enrollment table as middleman which joins students table and courses table this will give you 75 rows mainly because some students took many courses 


C2: Course Budgets
In this scenario I chose to use this query SELECT c.course_name, d.budget FROM courses c
LEFT JOIN departments d ON c.department = d.department_name; where the left join helped to pull in the budget so here 15 rows are selected first 10 with 750000 budget , 1 with 550000, 2 with 450000,1 with 400000 and then one with 300000 
 
For this one you gotta be careful while referencing the exact same table twice but I used this query SELECT e.first_name || ' ' || e.last_name AS employee_name,
       COALESCE(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m ON e.manager_id = m.employee_id; which gave 40 rows 

C4: Finding Inactive Students
For this scenario it can be somehow confusing but I used this query SELECT s.first_name, s.last_name FROM students s LEFT JOIN enrollments e ON s.student_id = e.student_id WHERE e.enrollment_id IS NULL; and I used left join to attach enrollment to students and then filter them for rows where enrollment Id came as null but I got 0 rows which means every student is enrolled in one or more courses 

C5: Department Headcount & Managers
Here it is very complex but I used this query SELECT d.department_name, 
       m.first_name || ' ' || m.last_name AS manager_name,
       COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees m ON d.manager_id = m.employee_id
LEFT JOIN employees e ON d.department_name = e.department
GROUP BY d.department_name, m.first_name, m.last_name; but before I fixed my group by logic, the headcount was giving me massive, duplicated numbers because of the way the joins were multiplying rows which is somehow scary for some people but make sure your group by is well organized. As a result you will get 6rows selected and 3 columns if your data meets the one the lecturer gave 

Section D: Subqueries

For this section there some easy steps that I would to advise everyone to use ;

1.Copy the specific SELECT query you want to check.
2.Paste it into your SQL Worksheet.
3.Highlight the code and click "Run Statement" (or press Cmd/Ctrl + Enter) depending on the type of pc you're using 
4.View the results in the Script Output window. These are safe, read-only queries, so you can test them as many times as you want without messing up the data.

Section E: Data Definition & Manipulation
.E1 (advisor column): i used alter table to tack on a new column. i added references employees(employee_id) to create a rule that stops anyone from typing in a fake advisor id that doesn't actually belong to a real employee.
•E2 (salary bump): i wrote an update statement to change existing data. i told it to set the salary to itself times 1.05 (a 5% increase), but strictly limited it with a where clause so only the engineering team got the raise.
•E3 (safe deletion): deleting data is sketchy, so i first wrote a select * query with my conditions to see exactly who i was about to delete. once i confirmed it was just the bad grades, i swapped select * for delete and ran it.
•e4 (honor roll view): i wrote a normal select query to find the smart students, and just slapped create view honor_roll as at the very top. now the database saves that logic as a shortcut i can query later.

Section F: Bonus
•F1 (gpa ranking): i used the rank() function,  partition by enrollment_date essentially draws invisible barriers or fences if I can say that around each group of students who enrolled on the same day, and order by gpa desc ranks them 1, 2, 3 inside their specific fence.



While you're reading these make sure that the data needed which are 50 students, 15 courses, ~90 enrollments, 40 employees, 6 departments you have them all otherwise some queries will not run and others in my POV I think they will just give different results from the real ones 




































