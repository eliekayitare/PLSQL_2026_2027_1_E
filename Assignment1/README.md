Assignment 1: SQL Mastery
Student: Hornella Murerwa
Student ID: 28229
Branch: 28229_hornella_murerwa_assignment1
Database: Oracle XEPDB1 — lecturer user
Tools used: Oracle SQL Developer, Visual Studio Code, Windows PowerShell and Git

1. About the Assignment
This assignment was mainly about testing my understanding of SQL before moving into PL/SQL. I worked with the existing STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES and DEPARTMENTS tables and completed the tasks using normal SQL statements such as SELECT, joins, aggregate functions, subqueries, UPDATE, DELETE, ALTER TABLE and CREATE VIEW.

I used SQL Developer to run and test the queries, VS Code to organize and edit my .sql file, and PowerShell for Git commands.

2. Setup and Git Workflow
I used the same XEPDB1 database and lecturer user that we had already configured for class instead of creating a new database. From the data I worked with, the schema contained 50 students, 15 courses, 40 employees and 6 departments.

For Git, I cloned the class repository and created my own branch:

28229_hornella_murerwa_assignment1

I kept my work on that branch and committed the assignment in stages instead of waiting until the end. I made separate commits as I completed the different sections. This helped me track my progress and made it easier to return to a section when I needed to make a correction.

My assignment folder contains the main files required for submission:

Assignment1/
├── 28229_hornella_murerwa_assignment1.sql
├── README.md
└── 28229_hornella_murerwa_assignment1.pdf
3. Testing the SQL Tasks
Section A — Filtering, Sorting and Expressions
A1: The query returned 25 students with a GPA greater than or equal to 3.5. I checked that the results were arranged from the highest GPA downward and that no student below 3.5 was included.

A2: The query returned 5 Computer Science courses carrying 4 credits. Only the requested course name, course code and instructor were displayed.

A3: The CASE expression returned 50 students and placed each one into Honors, Good or Probation. I checked examples from the different groups to make sure the conditions were working correctly.

A4: The query returned 25 students whose email ended with @email.com and whose enrollment date was on or after 1-JAN-2024. The earliest date in the result was 15-JAN-24, so the date condition was working correctly.

Section B — Aggregation and Grouping
B1: The average salary query returned 5 departments. The English department did not appear because it had no matching employee and the query used an inner join. The results were ordered from the highest average salary to the lowest.

B2: The query returned all 15 courses. I used a LEFT JOIN so that a course would still appear even if it had no enrollment, and COUNT(enrollment_id) would return 0 in that case.

B3: Using HAVING COUNT(...) > 5 returned 5 courses with more than five enrollments.

B4: The query returned 50 students with their average scores. Every student in the current data had at least one non-NULL score, so all 50 appeared in the result.

B5: The query returned one summary row. The highest GPA was 3.9, the lowest was 2.7, and the overall average GPA was 3.386.

Section C — Joins
C1: The three-table inner join returned 75 enrollment rows, showing the student's full name, course name and grade.

C2: The query returned all 15 courses together with the budget of the department offering each course.

C3: The self-join returned 40 employees together with their managers. This was one of the parts where I had to correct my first approach. I originally used NVL around the manager's full name, but employees without managers were still showing a blank value. I changed the logic to a CASE that first checks whether manager_id IS NULL, and then it correctly displayed No Manager.

C4: The query returned 0 rows, which showed that every student in the current data had at least one enrollment.

C5: The query returned all 6 departments with their managers and employee counts. English had an employee count of 0 and no manager name, which helped confirm that the left joins were keeping departments even when matching employee data was missing.

Section D — Subqueries
D1: The subquery returned 10 students enrolled in PL/SQL Programming (CS202) without using a join.

D2: The correlated subquery returned 9 courses whose average score was above the overall enrollment average.

D3: The query returned 5 employees who had the highest salary in their own departments. Only departments that had employees could produce a result.

D4: The query returned 0 rows, meaning every course in the current data had at least one enrollment.

Section E — DDL and DML
E1: I added the advisor_id column to STUDENTS and created the foreign key to EMPLOYEES(employee_id). I also verified that the column and the foreign key constraint existed after running the statements.

E2: The update affected 6 Engineering employees. Their salaries were increased by 5%, and I checked the values after the update.

E3: Before deleting anything, I ran the required SELECT first. It found 5 enrollment rows with status = 'Active', grade C and score below 73. I then ran the DELETE, which removed the same 5 rows.

E4: The HONOR_ROLL view was created successfully and returned 17 students with GPA 3.7 or higher. I checked the result to confirm that only the required students were included.

I was careful with E2 and E3 because they change the data. After confirming that they had worked, I avoided repeatedly running them unnecessarily.

Section F — Bonus
F1: The window-function query ranked all 50 students across 3 enrollment cohorts. I used DENSE_RANK() with PARTITION BY enrollment_date, so the ranking restarts for each cohort. Students with the same GPA in the same cohort receive the same rank, and the next rank does not skip a number.

4. Problems I Met While Testing
1. Manager name showing blank in C3
My first C3 query used NVL on the concatenated manager name. For employees who did not have a manager, the result did not display No Manager the way I expected. I fixed it by checking e.manager_id IS NULL with a CASE expression before concatenating the manager's first and last name.

2. ORA-02275 when repeating the foreign key statement
While checking E1 again, I got:

ORA-02275: such a referential constraint already exists in the table

This happened because the foreign key had already been created successfully the first time. I confirmed that the constraint already existed, so there was no need to add it again.

3. ORDER BY while testing the view
While working on E4, I also tested ordering while creating the view and ran into an error in my worksheet. I adjusted the query and then checked the view separately to make sure the correct students were returned.

4. ORA-00907 from an incomplete statement
At one point I got ORA-00907: missing right parenthesis while working on E1. The statement I had pasted into the worksheet was incomplete. After pasting the whole ALTER TABLE statement and running it again, it worked.

These errors were useful because they made me check what Oracle was actually receiving instead of assuming the query was correct just because the idea looked right.

5. Notes About the Schema
A few things I kept in mind while writing the queries:

COURSES.department stores the department name rather than a department ID.

EMPLOYEES.department also stores the department name, so it can be matched with DEPARTMENTS.department_name.

ENROLLMENTS uses enrollment_id as its row identifier.

Some enrollment scores can be NULL, so in B4 I used the score column carefully when calculating averages and checking whether a student had at least one scored enrollment.

The advisor_id column was added to STUDENTS during E1, so it was not part of the original table before this assignment task was executed.

6. What I Could Have Done With More Time
If I had more time, I would have done one final test of the whole SQL file against a fresh copy of the original database schema. Since some tasks in Section E change the database, testing everything again from a clean starting point would make it easier to confirm that the complete script works in the intended order.

I would also have tested a few more edge cases, especially situations where a department has no employees, a student has no enrollment, or some scores are NULL. The current data already helped me see some of these cases, but additional testing would have helped me understand the behavior of the joins and aggregate functions even better.

Another thing I would spend more time on is comparing different ways of writing some of the queries. For example, some results can be reached using either joins or subqueries. The assignment required specific techniques for certain questions, but comparing the alternatives would help me understand when one approach is clearer or more efficient than another.

7. Conclusion
This assignment helped me understand the difference between just writing a query and actually testing whether it gives the result I intended. The joins were the part I had to pay the most attention to, especially the self-join in C3 and the left joins where missing records still had to be shown.

I also became more comfortable with aggregation, HAVING, correlated subqueries and the window function in the bonus task. The DDL and DML section made me more careful because statements such as UPDATE, DELETE and ALTER TABLE actually change the database.