Introduction

This project is an Oracle SQL database assignment where I practiced different SQL concepts using the tables provided in the database.

The main tables I worked with are:

STUDENTS
COURSES
ENROLLMENTS
EMPLOYEES
DEPARTMENTS

The assignment helped me practice retrieving data, filtering and sorting records, grouping data, joining tables, using subqueries, and performing basic data definition and data manipulation operations.

Assignment Sections

Section A: Filtering, Sorting, and Expressions

=>In this section, I worked on queries for:
Finding students with a GPA of 3.5 or higher.
Finding Computer Science courses with 4 credits.
Classifying students based on their GPA using CASE.
Finding students with an email.com email domain who enrolled from January 1, 2024.

Section B: Aggregation and Grouping

=>In this section, I practiced aggregate functions and grouping. The tasks included:
Finding the average employee salary for each department.
Counting the number of students enrolled in each course.
Finding courses with more than 5 enrollments using HAVING.
Finding the average score for each student.
Finding the highest, lowest, and average GPA of all students.

Section C: Joins

=>This section focused on joining information from different tables. I worked on:
Displaying student names, courses, and grades for enrollments.
Displaying courses together with their department budgets.
Using a self-join to display employees and their managers.
Finding students who have no enrollments.
Displaying departments, their managers, and the number of employees.

Section D: Subqueries

=>In this section, I practiced using subqueries and correlated subqueries. The tasks included:
Finding students enrolled in PL/SQL Programming (CS202).
Finding courses whose average score is above the overall average score.
Finding employees with the highest salary in their department.
Finding courses that have never had an enrollment.

Section E: Data Definition and Manipulation

=>This section involved modifying the database structure and data. I:
Added an advisor_id column to the STUDENTS table.
Created a foreign key connecting STUDENTS.advisor_id to EMPLOYEES.employee_id.
Increased the salary of Engineering employees by 5%.
Selected and deleted enrollments matching the required conditions.
Created the HONOR_ROLL view for students with a GPA of 3.7 or above.
Checked the created view using a SELECT statement.

Section F: Bonus

=>For the bonus task, I used the RANK() window function to rank students by GPA within their enrollment-date cohort.

=>How to Run the SQL File:
-Open Oracle SQL Developer.
-Connect to the Oracle database.
-Open the 28215_Nelia_Pius_Assignment1.sql file.
-Run the SQL statements in SQL Developer.
-Check the results displayed for each query.

Conclusion
This assignment gave me practice using Oracle SQL for different database operations. I worked with filtering, sorting, expressions, aggregate functions, grouping, joins, subqueries, data modification, views, and a window function.It also helped me understand how different tables can be connected and how SQL can be used to retrieve and manage information in a database.
