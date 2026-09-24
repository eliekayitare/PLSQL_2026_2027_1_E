# SQL Assignment 1

## My information

- Name: Manzi Kevin
- Student ID: 28242
- Assignment: SQL Assignment 1
- Database: Oracle Database
- Group: E
## Introduction

This assignment was completed using Oracle SQL Developer.
The queries were written and tested against the provided database.
The assignment covers filtering, sorting, expressions, aggregation,
joins, subqueries, data definition and manipulation, and a window function.

## Section A: Filtering, Sorting, and Expressions

### A1 – Students with GPA 3.5 or Higher

I used a SELECT statement to retrieve the first name, last name,
and email of students with a GPA of 3.5 or higher. I ordered the
results from the highest GPA to the lowest GPA.

### A2 – Computer Science Courses

I selected the course name, course code, and instructor for
Computer Science courses that carry 4 credits.

### A3 – GPA Classification

I used a CASE expression to classify students according to their
GPA. Students with a GPA of 3.7 or higher are classified as
Honors, students from 3.0 to 3.69 as Good, and students below
3.0 as Probation.

### A4 – Students by Email Domain and Enrollment Date

I selected students whose email domain is email.com and whose
enrollment date is on or after January 1, 2024. The results
were ordered by enrollment date.

## Section B: Aggregation and Grouping

### B1 – Average Salary by Department

I calculated the average salary for each department and rounded
the result to two decimal places. I used a LEFT JOIN so that
departments without employees could also be included.

### B2 – Course Enrollment Counts

I counted the number of students enrolled in each course.
A LEFT JOIN was used so that courses with zero enrollments
were also included. The results were ordered from the highest
enrollment count to the lowest.

### B3 – Courses with More Than 5 Enrollments

I grouped the enrollments by course and used the HAVING clause
to display only courses with more than 5 enrollments.

### B4 – Average Score per Student

I calculated the average enrollment score for each student and
rounded the result to one decimal place. Only students with at
least one non-NULL score were included.

### B5 – GPA Statistics

I used MAX, MIN, and AVG to find the highest, lowest, and average
GPA across all students.

## Section C: Joins

### C1 – Student Enrollments

I used INNER JOINs between the students, enrollments, and courses
tables to display each enrollment with the student's full name,
course name, and grade.

### C2 – Courses and Department Budgets

I used a LEFT JOIN between courses and departments to display every
course together with the budget of the department that offers it.
Courses without a matching department were also included.

### C3 – Employees and Managers

I used a self-join on the employees table to display each employee
together with their manager. A LEFT JOIN was used so employees
without a manager were also displayed as "No Manager".

### C4 – Students Without Enrollments

I used a LEFT JOIN between students and enrollments and filtered
for NULL enrollment records to identify students who have no
enrollments.

### C5 – Departments, Managers, and Employee Counts

I used LEFT JOINs to display each department, its manager's full
name, and the number of employees in the department. Departments
with zero employees were also included.

## Section D: Subqueries

### D1 – Students Enrolled in PL/SQL Programming

I used subqueries to find students enrolled in the PL/SQL Programming
course with course code CS202.

### D2 – Courses Above the Overall Average Score

I used a correlated subquery to calculate each course's average
enrollment score and compared it with the overall average score.

### D3 – Highest-Paid Employee in Each Department

I used a correlated subquery to compare each employee's salary with
the maximum salary in their department.

### D4 – Courses with No Enrollments

I used a subquery with IN to identify courses whose course IDs
appear in the enrollments table.

## Section E: Data Definition & Manipulation

### E1 – Add Advisor to Students

I added an advisor_id column to the STUDENTS table and created a
foreign key referencing employee_id in the EMPLOYEES table.

### E2 – Increase Engineering Salaries

I first checked the current salaries of Engineering employees.
I then increased their salaries by 5% using an UPDATE statement.

### E3 – Delete Active C Enrollments

I first used a SELECT statement to identify enrollments with an
Active status and a grade of C. I then deleted those matching
enrollment records and committed the transaction.

### E4 – Honor Roll View

I created a view called honor_roll containing the student's full
name, GPA, and enrollment date for students with a GPA of 3.7 or
above. The results are ordered by GPA in descending order.

## Section F: Bonus

### F1 – GPA Ranking by Enrollment Cohort

I used the RANK() window function to rank students by GPA within
each enrollment-date cohort. The results show the student name,
enrollment date, GPA, and rank.