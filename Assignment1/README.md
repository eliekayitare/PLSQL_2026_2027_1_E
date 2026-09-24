# INSY 8311 – Database Development with PL/SQL
## Assignment 1 – SQL Mastery

**Student Name:** umutoniwase joyeuse  
**Student ID:** 28817

## 1. Introduction

This assignment focuses on using SQL to retrieve, filter, sort,
group, join, and manipulate data in an Oracle database.

## 2. Database Environment

- **Database:** Oracle Database
- **Tool:** Oracle SQL Developer
- **Connection:** lecturer_XE
- **Schema/User:** LECTURER

## 3. How I Tested the SQL Script

I used Oracle SQL Developer with the `lecturer_XE` connection and
the `LECTURER` schema.

To run the SQL queries:

1. Open Oracle SQL Developer and connect using `lecturer_XE`.
2. Confirm that the active schema is `LECTURER` and that the required tables are available.
3. Open `28817_joyeuse_umutoniwase_assignment1.sql`.
4. Select a query and press `Ctrl+Enter` to run it individually, or press `F5` to run the complete script.
5. Review the output in the Query Result or Script Output window and compare the results with the requirements.
6. Run the sections in order: A, B, C, D, E, and F.

Section E contains statements that modify the database. Review the affected
records before running them, and do not rerun E2 because it increases
Engineering salaries by another 5% each time. E1 may fail if the column and
constraint already exist. Commit changes only after verifying them.

I tested the queries individually using the Query Result window and
checked the returned rows against the requirements of each question.

Sections A-D and F mainly contain read-only queries. Section E contains
statements that modify the database, so I verified the affected records
before applying changes.

## Query Testing

### A1 - Students with GPA >= 3.5

**Purpose:** Retrieve students with a GPA of at least 3.5 and order them from the highest GPA to the lowest GPA. The result contains the first name, last name, and email.

**Result:** 25 rows returned.


### A2 - Computer Science courses with 4 credits

**Purpose:** Retrieve Computer Science courses that have four credits.

**Result:** 5 rows returned.


### A3 - Students' GPA standing

**Purpose:** Use a `CASE` expression to categorize students as Honors, Good, or Probation according to their GPA.

**Result:** 50 rows returned.

### A4 - Students by email domain and enrollment date

**Purpose:** Retrieve students using the `email.com` domain who enrolled on or after January 1, 2024.

**Result:** 25 rows returned.


### B1 - Average salary by department

**Purpose:** Calculate the average employee salary for each department, rounded to two decimal places.

**Result:** 5 rows returned.

### B2 - Enrollment count for each course

**Purpose:** Count enrollments for every course, including courses with zero enrollments.

**Result:** 15 rows returned.


### B3 - Courses with more than five enrollments

**Purpose:** Use `HAVING` to return courses with more than five enrollments.

**Result:** 5 rows returned.


### B4 - Average score per student

**Purpose:** Calculate each student's average score and exclude students without a non-NULL enrollment score.

**Result:** 50 rows returned.

### B5 - GPA statistics

**Purpose:** Return the maximum, minimum, and average GPA of all students.

**Result:** 1 row returned.


### C1 - Enrollment details

**Purpose:** Display every enrollment together with the student's full name, course name, and grade.

**Result:** 50 rows were returned. The query uses inner joins, so only enrollment records with matching students and courses are included.

 

### C2 - Courses and department budgets

**Purpose:** Display every course together with the budget of its department, including courses without a matching department.

**Result:** 15 rows were returned.


### C3 - Employees and managers

**Purpose:** Display each employee together with the name of their manager. Employees without a manager are displayed as "No Manager".

**Result:** 40 rows were returned.


### C4 - Students without enrollments

**Purpose:** Identify students who do not have any enrollment records.

**Result:** 0 rows were returned.

### C5 - Departments, managers, and employee counts

**Purpose:** Display each department with its manager and employee count. One row is returned for each department.

**Result:** 6 rows were returned.


### D1 - Students enrolled in PL/SQL Programming

**Purpose:** Use a subquery to identify students enrolled in PL/SQL Programming.

**Result:** 6 rows were returned.


### D2 - Courses above the overall average score

**Purpose:** Return courses whose average enrollment score is greater than the overall average enrollment score.

**Result:** 7 rows were returned 


### D3 - Highest-paid employees by department

**Purpose:** Return employees whose salary is the highest within their department.

**Result:** 5 rows were returned.


### D4 - Courses with no enrollments

**Purpose:** Return courses that have never appeared in the `ENROLLMENTS` table.

**Result:** 0 rows were returned.


### E1 - Add student advisor information

**Purpose:** Add the `advisor_id` column to `STUDENTS` and create a foreign key referencing `EMPLOYEES`.

**Result:** The `advisor_id` column and foreign key constraint were already present in the database, so the `ALTER TABLE` statement did not need to be applied again.


### E2 - Increase Engineering salaries

**Purpose:** Increase the salary of every Engineering employee by 5%.

**Result:** 6 Engineering employee records were updated. Do not run the `UPDATE` again, because another execution would increase those salaries by another 5%.


### E3 - Active C students with scores below 73

**Purpose:** First identify, then delete, enrollments for students whose status is `Active`, whose grade is `C`, and whose score is below 73.

**Result:** The confirmation query returned 0 rows, so 0 enrollments were deleted.


### E4 - Create the honor roll view

**Purpose:** Create the `HONOR_ROLL` view containing students with a GPA of 3.7 or higher, their full name, GPA, and enrollment date.

**Result:** The view was created successfully.


### F1 - Rank students by GPA

**Purpose:** Rank students by GPA within each enrollment-date cohort using `RANK()` and `DENSE_RANK()`.

**Result:** 50 rows were returned.

