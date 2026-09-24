# PLSQL_2026_2027_1_E 
# Assignment 1 – SQL Mastery

## Student Information

- **Student ID: 29609
- **Name:** MUHIRWA CYUSA Brillant 
- **Course:** INSY 8311 – Database Development with PL/SQL
- **Assignment:** Assignment 1 – SQL Mastery
- **Database:** Oracle XEPDB1

## 1. Introduction

This assignment focused on practicing core SQL operations using the database schema provided for the course. The tasks involved querying, filtering, sorting, joining, grouping, subqueries, data manipulation, and data definition.

The tables used in this assignment included STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, and DEPARTMENTS.

## 2. Work Completed

### Section A – Filtering, Sorting, and Expressions

I completed the queries for:
- Students with GPA of 3.5 or higher.
- Computer Science courses with 4 credits.
- Student standing using CASE.
- Students with the required email domain and enrollment date.

### Section B – Aggregation and Grouping

I completed queries for:
- Average employee salary by department.
- Number of students enrolled in each course.
- Courses with more than 5 enrollments.
- Average score for students.
- Highest, lowest, and average GPA.

### Section C – Joins

I completed queries using:
- Inner joins between students, enrollments, and courses.
- Joins between courses and departments.
- A self-join on employees to display managers.
- A LEFT JOIN to identify students without enrollments.
- A join between departments and employees.

### Section D – Subqueries

I completed the required subquery exercises, including:
- Students enrolled in PL/SQL Programming.
- Courses whose average score is above the overall average.
- Employees with the highest salary in their department.
- Courses with no enrollments.

### Section E – Data Definition and Manipulation

I completed the following:
- Added `advisor_id` to the STUDENTS table and created the foreign-key relationship.
- Increased Engineering employee salaries by 5%.
- Identified and deleted the specified enrollment records.
- Created the `honor_roll` view.

### Section F – Bonus

I completed the window-function task using a ranking function to rank students by GPA within their enrollment-date cohort.

## 3. Testing and Verification

I tested my SQL statements in Oracle SQL Developer using the `LECTURE` database connection.

For each query, I executed the statement and checked the results returned by Oracle. For modification statements such as UPDATE and DELETE, I first checked the affected records before applying the changes.

**My observations during testing:**

it is combined in the pdf file i provided

## 4. Challenges Encountered

During the implementation, I encountered the following issues:

1. there's some codes i runned it told me no rows selected
2. i solved finding that there was no rows arleady


For example, when working with the `advisor_id` column, I received an Oracle message indicating that the column already existed because the statement had already been executed. I verified the table structure before continuing.

## 5. Conclusion

This assignment helped me practice SQL operations using the provided relational database. I worked with SELECT statements, filtering, aggregation, joins, subqueries, UPDATE, DELETE, ALTER TABLE, views, and window functions. Testing the queries in Oracle SQL Developer helped me verify that the statements produced the expected results.

## 6. Git Submission

The completed assignment was placed in the required assignment folder and committed to my dedicated branch.

- **Branch:** `29609_cyusa_brillant_muhirwa_assignment1`
- **Folder:** `PLSQL_2026_2027_1_E`
- **Files:** SQL file, README.md, and PDF report
