Assignment 2: SQL & PL

Description of Assignment 2.

The assignment shows how to use PL/SQL to control the data that are in the database we created first in Assignment 1. As I saw this, the task was from simple to advanced and more challenging than the first
Working areas in this assignment were:
. Basic SQL
.make decisions with IF-THEN and CASE
. Loops in PL (WHILE, FOR, CURSOR, EXISTS-WHILE)
. PL/SQL VS SQL (Section G question)
The assignment we use current database we use in first assignment.
Tables were:
.STUDENTS
.COURSES
.ENROLLMENTS
.EMPLOYEES
.DEPARTMENTS
 PL/SQL structure:
SET SERVEROUT ON;
DECLARE
BEGIN
	….
END:
/

More about each section and task.
Section A
This section was mostly about SQL as A1a,A1b
A1a.
This query show a report for every department.
It shows: Department name, Location, Number of employees, Total salary paid, Average salary, Number of courses offered,
We use LEFT JOIN so departments with no employees still seen able, and a correlated subquery to count courses. Query used:
SELECT d.department_name, d.location, COUNT(e.employee_id) AS number_of_employees, COALESCE(SUM(e.salary), 0) AS total_salary_bill,
ROUND(NVL(AVG(e.salary), 0), 2) AS average_salary,
(SELECT COUNT(*) FROM COURSES c  
WHERE c.department = d.department_name) AS number_of_courses
FROM DEPARTMENTS d LEFT JOIN EMPLOYEES e 
ON e.department = d.department_name
GROUP BY d.department_name, d.location 
ORDER BY total_salary_bill DESC;
A1b.
This query finds departments where the total employee salaries are greater than the department's budget. We use GROUP BY to group employees by department and HAVING to filter departments that are above budget. Query used:
SELECT d.department_name,d.budget,SUM(e.salary) AS total_salary_bill,(SUM(e.salary) - d.budget) AS amount_over_budget FROM DEPARTMENTS d
 JOIN EMPLOYEES e ON e.department = d.department_name
GROUP BY d.department_name,d.budget 
HAVING SUM(e.salary) > d.budget;
Section B
This section was based on basic of PL/SQL (data retrieve and variable declaration )
B1. The program that contains database about data a course then we use if-then condition if course as 3 or more credits is heavy then we display output.
B2. Use SELECT INTO & %TYPE 
We fetch data from database to put in each variable and we set conditions that if  are 25 or fewer seat return a message.
B3. Use %ROWTYPE 
Here we create variable that hold table row (employee 22) of one by one then we calculate year they worked.
%ROWTYPE retrieve the entire row while %type one column data type. 
Section C
C1. This was an employee commission checker
The program gets data in employee tables, sets conditions with IF-THEN ( exist, salary, high-value manager, senior employee as else), otherwise employee profile 
C2. Availability of course
Here we get course capacity; we count them after the condition is settled for enrollment: either (plenty of seats, full, almost full, enrollment closed).
C3. For student age checker
We get student data; after calculating the student age, we set conditions (minor, traditional student, Mature student) and get only the enrollment year. 
Section D: LOOPS
D1. Case and grade
Here we check the score and choose the current grade using case when and this program will calculate grade with grade already in database. 
D2. Simple case
We were checking the department name  and budgets 
D3. Employee job rank
Here we get employee name, title of job, salary then check the job tile and promotion. Employee have rank 1 or 2 and salary below 100000.
Section E
E1. Basic LOOP 
This section introduces repetition.
LOOP
 ...
    EXIT WHEN v_total_credits >= 15;
END LOOP;
This loop keeps repeating until total credits reach at least 15.
Each time, it:
	Gets a course.
	Gets its credits.
	Adds the credits.
	Calculates tuition.
	Prints the result.
	Moves to the next course.
EXIT WHEN --Stop the loop when this condition becomes true.
E2. While loop
This one uses a cursor to get employees from Computer Science.
The basic idea is:
1.	Open cursor
2.	Fetch employee
3.	Process
4.	Get next employee
5.	Repeat while there are employees
6.	Close cursor
Our  program calculate:
Total employees, Total salary, Average salary, High earners, Low earners, Highest-paid employee, ex:
IF salary > 75000 THEN
    high_earners := high_earners + 1;
END IF;means:
Every time an employee earns more than 75,000, increase the high-earner counter by 1.
E3. For loop
The FOR loop is simpler because Oracle controls the counter.
Run the loop for ID 1001, 1002, 1003 ... to 1010.
we don't need:
i := i + 1;
Section F
F1. COMBINATION OF PL/SQL CONCEPTS.
Here is like the combination of every topic we look on in every task , we use PL/SQL concepts together.
-	Gets full employee information using %ROWTYPE.
-	Uses IF-ELSIF to class employees.
-	Uses CASE to class salary.
-	Uses loops & cursors to check department employees.
-	Print employee report.
We use exceptions to avoid same crush on the program that will inform as. 
Section G
Here, I use plain SQL instead of loops to calculate, SQL calculate many rows at once instead of processing them one by one as looping.
We calculate: Number of employees (COUNT), Total salary (SUM), Average salary (AVG), Highest-paid employee (DENSE_RANK) 
Comments:
This assignment was very hard some how, but I find may self weak in loops tasks, like section F; there I was very confused. It would be better to have more time to practice.
files we were assigned to create:
 	.README.md
	.report.pdf
	.query.sql
