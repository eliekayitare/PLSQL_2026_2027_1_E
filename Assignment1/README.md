# PLSQL_2026_2027_1_E 
 INSY 8311 - Assignment 1: SQL Mastery



Name:Ihimbazwe Gisele
Student ID:28390
Course:Database Development with PL/SQL
Assignment:Assignment 1 

 1. Introduction

This assignment was completed using Oracle SQL Developer and the database schema provided for the course.

The database contains the following tables:

- STUDENTS
- COURSES
- ENROLLMENTS
- EMPLOYEES
- DEPARTMENTS

Before starting the assignment, I verified that the database contained the expected data.

The counts I obtained were:

- Students: 50
- Courses: 15
- Employees: 40
- Departments: 6

 2. Tools Used

- Oracle SQL Developer
- Oracle Database
- Visual Studio Code

 3. Work Completed

#Section A – Basic Queries

I used filtering, sorting and CASE expressions.

- A1: Selected students with GPA of 3.5 or higher.
- A2: Selected Computer Science courses with 4 credits.
- A3: Classified students using their GPA.
- A4: Selected students according to their email domain and enrollment date.

 Section B – Aggregation and Grouping

I used aggregate functions, GROUP BY and HAVING.

- B1: Calculated average salary by department.
- B2: Counted enrollments for every course, including courses with zero enrollments.
- B3: Found courses with more than five enrollments.
- B4: Calculated average student scores.
- B5: Found the highest, lowest and average GPA.

#Section C – Joins

I used INNER JOIN, LEFT JOIN and SELF JOIN.

- C1: Joined students, enrollments and courses.
- C2: Matched courses with department budgets.
- C3: Matched employees with their managers.
- C4: Found students without enrollments.
- C5: Found department managers and employee counts.

Section D – Subqueries

I used normal and correlated subqueries.

- D1: Found students enrolled in PL/SQL Programming.
- D2: Found courses with an average score above the overall average.
- D3: Found the highest-paid employee in each department.
- D4: Found courses that had never been enrolled in.

Section E – Data Definition and Manipulation

I used ALTER TABLE, UPDATE, DELETE and CREATE VIEW.

- E1: Added an advisor_id column to STUDENTS.
- E2: Increased Engineering employee salaries by 5%.
- E3: Selected and deleted the specified active C-grade enrollments.
- E4: Created the honor_roll view.

 Section F – Bonus

I used the RANK() window function to rank students by GPA within their enrollment-date cohort.

 4. Testing

I tested the SQL queries using Oracle SQL Developer.

I first verified the number of records in the main tables. The results were 50 students, 15 courses, 40 employees and 6 departments.

I then executed the assignment queries and checked that they ran successfully and returned results according to the requirements.

For E3, I used the required SELECT statement before the DELETE statement to identify the records that would be affected.

 5. Challenges

One challenge was understanding how the different tables were related and choosing the correct joins.

Another challenge was understanding the difference between normal subqueries and correlated subqueries.

I also needed to pay attention to the questions that required a specific SQL technique.


Conclusion

This assignment helped me practice SQL concepts including filtering, sorting, aggregation, joins, subqueries, data manipulation, views and window functions.