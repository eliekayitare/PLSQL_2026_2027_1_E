# PLSQL_2026_2027_1_E 
Names:ISIMBI Kabera Ghislaine
ID:28036

# INTRODUCTION

These queries were written in Visual Studio Code and tested using oracle SQL Developer. the queries are organized into sections A,B,C,D,E and F. The following are the steps explain how to run each section.

# How to Run the SQL Queries

1. Clone the Repository

First, make sure Git is installed on your computer.
Open Command Prompt or PowerShell and run:
git clone https://github.com/eliekayitare/PLSQL_2026_2027_1_E.git
Then move into the repository: cd PLSQL_2026_2027_1_E

2. Switch to the Assignment Branch
The assignment queries are located on the student's dedicated branch.
Run:  git checkout 28036_isimbi_kabera_ghislaine_assignment1

Confirm the branch using: git branch

The following branch should have an asterisk (*):

28036_isimbi_kabera_ghislaine_assignment1

3. Open the Assignment Folder
Inside the repository, open the:
Assignment1
folder.
The folder contains:

- 28036_isimbi_kabera_ghislaine_assignment1.sql
- 28036_isimbi_kabera_ghislaine_assignment1.pdf

4. Open Oracle SQL Developer

Open Oracle SQL Developer and connect to the database containing the assignment tables.

5. Open the SQL File

Open:
28036_isimbi_kabera_ghislaine_assignment1.sql

The SQL file can be opened in Visual Studio Code or directly in Oracle SQL Developer.

- Before running the queries, make sure that:

You have access to the database connection containing the assignment tables. the following tables are available: 
STUDENTS, COURSES, ENROLLMENTS, DEPARTMENTS and EMPLOYEES.

# SECTION A- Filtering , Sorting and Expressions
A1 - Display students with GPA of 3.5 or higher
1. Open the SQL file.
2. Locate the query labelled A1.
3. Run the A1 query in Oracle SQL Developer.
4. Check the Query Result window.
5. The query displays students with a GPA of 3.5 or higher and orders them from the highest GPA to the lowest.

A2 – Computer Science courses with 4 credits

1. Locate the query labelled A2.
2. Run the query.
3. Check the results for course name, course code and instructor.
4. The query filters courses belonging to Computer Science with 4 credits.

A3 – Student academic standing based on GPA

1. Locate the query labelled A3.
2. Run the query.
3. Check the STANDING column in the results.
4. The query uses CASE to classify students as Honors, Good or Probation according to their GPA.

A4 – Students with email.com domain enrolled from 2024

1. Locate the query labelled A4.
2. Run the query.
3. Check the returned student names and enrollment dates.
4. The query filters students whose email belongs to the required domain and whose enrollment date is on or after 1-JAN-2024.
# SECTION B: Aggregation and Grouping
B1 - Average GPA of students in each department
1. Locate B1.
2. Run the query.
3. Check the average salary displayed for each department.
The query uses AVG, ROUND and GROUP BY.

B2 – Enrollment count by course

1. Locate B2.
2. Run the query.
3. Check the number of students enrolled in each course.
4. The query uses a LEFT JOIN so that courses with zero enrollments can also be included.

B3 – Courses with more than five enrollments

1. Locate B3.
2. Run the query.
3. Check the courses displayed.
4. The query uses GROUP BY and HAVING to return courses with more than five enrollments.

B4 – Average score per student

1. Locate B4.
2. Run the query.
3. Check each student's average score.
4. The query calculates the average score for students who have at least one non-NULL score.

B5 – GPA summary

1. Locate B5.
2. Run the query.
3. Check the highest GPA, lowest GPA and average GPA.
4. The query uses MAX, MIN and AVG.
# SECTION C: JOINS

C1 – Enrollment details
1. Locate C1.
2. Run the query.
3. Check the student name, course name and grade.
4. The query uses an INNER JOIN between the required tables.

C2 – Course and department budget

1. Locate C2.
2. Run the query.
3. Check each course together with its department budget.
4. The query uses a LEFT JOIN so that courses without a matching department can still appear.

C3 – Employees and their managers

1. Locate C3.
2. Run the query.
3. Check each employee and their manager.
4. The query uses a self-join on the EMPLOYEES table and displays No Manager where appropriate.

C4 – Students with no enrollments

1. Locate C4.
2. Run the query.
3. Check the result for students who do not have enrollments.
4. The query uses a LEFT JOIN and checks for the missing side of the relationship.

C5 – Department manager and employee count

1. Locate C5.
2. Run the query.
3. Check the department name, manager name and employee count.
4. The query joins DEPARTMENTS and EMPLOYEES and groups the employees by department.
# Section D – Subqueries

D1 – Students enrolled in PL/SQL Programming
1. Locate D1.
2. Run the query.
3. Check the student names returned.
4. The query uses a subquery to identify students enrolled in the course with code CS202.

D2 – Courses above the overall average

1. Locate D2.
2. Run the query.
3. Check the courses returned.
4. The query uses a correlated subquery to compare each course average with the overall average score.

D3 – Highest-paid employee in each department

1. Locate D3.
2. Run the query.
3. Check the employees and their salaries.
4. The query uses a correlated subquery to find employees whose salary is the highest in their department.

D4 – Courses with no enrollments

1. Locate D4.
2. Run the query.
3. Check the course names returned.
4. The query uses a subquery with IN to identify courses that have never had an enrollment.
# Section E- Data Definition and Manipulations

E1 - Add advisor_id to STUDENTS
1. Locate E1.
2. Run the ALTER TABLE statement.
3. Check that the advisor_id column has been added to STUDENTS.
4. The query also creates the required foreign-key relationship with EMPLOYEES.

E2 – Increasing Engineering salaries by 5%

1. Locate the verification query before E2.
2. Run it to check the Engineering employees.
3. Locate the UPDATE statement.
4. Run the UPDATE once.
5. Run the verification query after the UPDATE to confirm the salary changes.

E3 – Delete selected enrollments

1. Locate the SELECT statement before the DELETE.
2. Run the SELECT first.
3. Check which enrollment records meet the required conditions.
4. If the records are correct, run the DELETE statement.
5. Run the verification SELECT again to confirm the records were removed.

E4 – Create honor_roll view

1. Locate E4.
2. Run the CREATE VIEW statement.
3. Check that the view is created successfully.
Run:
SELECT * FROM honor_roll;
4. Check the students displayed in the view.

# Section F – Bonus: Rank students by GPA within enrollment cohorts

1. F1 – GPA ranking
2. Locate F1.
3. Run the query in Oracle SQL Developer.
4. Check the student name, enrollment date, GPA and rank.
5. The query uses the RANK() window function and PARTITION BY enrollment_date to rank students within their enrollment-date cohort.



