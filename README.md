INSY 8311: Dtabase Development with PL/SQL
Assignment1
1. Student information
Student ID: 26091
Student Name: Kajibwami Baraka Joel
Course: Database Development with PL/SQL
Database: Oracle Database XEPDB1
Branch: 26091_Kajibwami_Baraka_Joel_assignment1
2. The assignment was completed using the provided relational database schema containing the following tables:
STUDENT
COURSES
ENROLLMENTS
EMPLOYEES
DEPARTMENTS
All SQL statements were written to work with the provided database schema and were tested against the Oracle XEPDB1 database.
3. The database contains five main tables:
Students: contains Student information including names, email addresses, GPA, and enrollments dates.
Courses: Contains information about courses, including course names, codes, departments, credits and instructors.
Enrollments: Records students'courses, including coure names, codes, departments, credits, and instructors
Employees: Contains employee information including employee ID, employee names, departments, salaries, and manager relationships
Departments: Contains department information including department manager and budgets.
4. The main objectives of this assignment were to demonstrate the ability to: 
Retrieve data using (SELECT).
Filter records using (WHERE).
Sort query results using (ORDER BY).
Use conditional logic with (CASE).
Perform aggregate calculations using(COUNT, AVG, MAX, MIN and ROUND).
Group data using (GROUP BY).
Filter grouped results using (HAVING).
Combine data from multiple tables using (SQL JOIN).
Use (INNER JOIN and OUTER JOIN).
Perform (SELF-JOIN).
Use (SUBQUERIES).
Use correlated subqueries where required
Manipulate data using (UPDATE and DELETE).
Create and query database views.
Use window function such as (RANK().).
5. SQL Task
Section A: Basic Queries
A1: Students with GPA 3.5 or Higher
The query retrieves the first name, last name, and email of students whose GPA is at least 3.5. The results are ordered by GPA in descending order.

A2: Computer Science Courses with 4 Credits
The query retrieves the course name, course code, and instructor for Computer Science courses having four credits.

A3: Student Academic Standing
A CASE expression is used to classify students according to their GPA:
GPA ≥ 3.7 → Honors
GPA from 3.0 to 3.69 → Good
GPA below 3.0 → Probation

A4: Students with Specific Email Domain and Enrollment Date
The query retrieves students whose email uses the email.com domain and whose enrollment date is on or after January 1, 2024.

Section B: Aggregation
B1: Average Salary by Department
The query calculates the average employee salary for each department and rounds the result to two decimal places.

B2: Enrollment Count for Each Course
A LEFT JOIN is used to display every course, including courses with no enrollments.

B3: Courses with More Than Five Enrollments
The query groups enrollments by course and uses HAVING to display only courses with more than five enrollments.

B4: Average Score per Student
The query calculates the average non-NULL enrollment score for each student and rounds the result to one decimal place.

B5: Overall GPA Statistics
The query calculates:
Highest GPA
Lowest GPA
Average GPA
These values are returned in a single query.

Section C: Joins
C1: Students, Courses, and Grades
The query uses inner joins to combine STUDENTS, ENROLLMENTS, and COURSES and displays the student name, course name, and grade.

C2: Courses and Department Budgets
A LEFT JOIN is used to display every course together with its department budget where a matching department exists.

C3: Employees and Managers
A self-join on the EMPLOYEES table is used to display each employee and their manager. Employees without a manager are displayed as No Manager.

C4: Students Without Enrollments
A LEFT JOIN and a missing-side condition are used to identify students who have no enrollment records.

C5: Departments, Managers, and Employee Counts
The query displays each department, its manager, and the number of employees belonging to that department.

Section D: Subqueries
D1: Students Enrolled in PL/SQL Programming
A subquery is used to identify students enrolled in the course with course code CS202.

D2: Courses Above the Overall Average Score
The query compares course-level average enrollment scores with the overall average enrollment score.

D3: Highest-Paid Employee in Each Department
A correlated subquery is used to identify employees whose salary is the highest within their respective department.

D4: Courses Never Enrolled
An IN/subquery approach is used to identify courses that have never appeared in the enrollment records.

Section E: Data Definition and Manipulation
E1: Add Student Advisor
The STUDENTS table is modified by adding an advisor_id column and a foreign-key relationship referencing EMPLOYEES(employee_id).

E2: Increase Engineering Salaries
The salaries of employees in the Engineering department are increased by 5%.
The records were checked before and after the update to verify the change.

E3: Delete Specific Enrollments
The assignment requires identifying records that satisfy all of the following conditions:
Status is Active
Grade is C
Score is below 73
The records were first selected before deletion and then checked again after deletion.

E4: Honor Roll View
A view named HONOR_ROLL was created to display students whose GPA is at least 3.7.
The view contains:
Student full name
GPA
Enrollment date
The resulting records are displayed in descending GPA order.

Bonus:
F1 GPA Ranking by Enrollment Cohort
The bonus task uses the RANK() window function to rank students according to GPA within each distinct enrollment date.
The result displays:
Student name
Enrollment date
GPA
GPA rank

6. Conclusion
The assignment provided practical experience with SQL querying, filtering, aggregation, joins, subqueries, data manipulation, table modification, views, and window function using Oracle Database.
