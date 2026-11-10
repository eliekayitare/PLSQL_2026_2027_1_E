 HEAD
# Assignment 1: SQL Mastery - Verification & Testing Report

**Student Name: Marwan Essameldin Said  
**Student ID: 28860  
**Course: INSY 8311 - Database Development with PL/SQL  



## 1. Environment Setup
- Database Name: XEPDB1
- User: lecturer
- Connection Host: localhost:1521
- Schema Tables: STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, DEPARTMENTS



## 2. Testing & Verification Process
All SQL queries in `28860_marwan_essameldin_said_assignment1.sql` were written and executed using Oracle SQL Developer.

### Section A: Filtering, Sorting, and Expressions
- Verified filtering with `gpa >= 3.5` and sorted results descending.
- Tested `CASE` statement for GPA standing classification (Honors, Good, Probation).
- Validated email pattern matching with `LIKE '%@email.com'` and date conversions.

### Section B: Aggregation and Grouping
- Computed average salary per department rounded to 2 decimal places.
- Tested `LEFT JOIN` for counting course enrollments including zero-enrollment courses.
- Applied `HAVING` clause to filter courses with more than 5 total enrollments.
- Computed global GPA aggregations (`MAX`, `MIN`, `AVG`).

### Section C: Joins
- Tested multi-table `INNER JOIN` (STUDENTS, COURSES, ENROLLMENTS).
- Verified `LEFT JOIN` to identify courses without department budget matches.
- Applied `Self-Join` on `EMPLOYEES` table to display employee-manager relationships using `NVL`.
- Identified unenrolled students using anti-join logic (`WHERE enrollment_id IS NULL`).

### Section D: Subqueries
- Tested single-column subquery with `IN` operator for course CS202.
- Evaluated correlated subqueries for above-average course scores and top department salaries.
- Used `NOT IN` subquery to locate courses with zero enrollments.

### Section E: Data Definition & Manipulation
- Added `advisor_id` column to `STUDENTS` table with foreign key constraint to `EMPLOYEES`.
- Executed salary increase update for Engineering department.
- Verified rows with `SELECT` before deleting target `ENROLLMENTS` rows.
- Created `honor_roll` view (`GPA >= 3.7`) and queried its results.

### Section F: Bonus Task
- Tested window function `RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC)` to rank students within their cohorts.

# PLSQL_2026_2027_1_E 
 1791d6ff57a2fbb3b5d94eab251b632ee944cc5b
