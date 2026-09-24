# INSY 8311 – Database Development with PL/SQL
## Assignment 1: SQL Mastery README & Execution Guide

- **Student Name**: Ineza Daniella
- **Student ID**: 26897
- **Branch Name**: `26897_Ineza_Daniella_assignment1`
- **Database Schema**: Oracle Database 21c XE (`XEPDB1` / `LECTURER` User)
- **SQL Script File**: `26897_Ineza_Daniella_assignment1.sql`
- **PDF Report File**: `26897_Ineza_Daniella_assignment1.pdf`

---

## 1. How to Run the SQL Queries (Step-by-Step Instructions)

### Option A: Using Oracle SQL Developer (Recommended)
1. **Launch SQL Developer** and establish a connection:
   - **Username**: `LECTURER`
   - **Password**: *(your password set during installation)*
   - **Hostname**: `localhost`
   - **Port**: `1521`
   - **Service Name / SID**: `XEPDB1` (or `XE`)
2. **Open the SQL Script File**:
   - Go to `File` -> `Open...` and select `26897_Ineza_Daniella_assignment1.sql`.
3. **Execute Queries**:
   - **To run a single query**: Highlight the query text and press **F9** (or click the green *Execute Statement* button).
   - **To run the entire script**: Press **F5** (or click the *Run Script* button).
4. **Handling Data Manipulation (Section E - DML)**:
   - Queries `E2` (UPDATE) and `E3` (DELETE) use `SAVEPOINT` and `ROLLBACK` blocks so that you can safely preview the affected rows without permanently altering the baseline schema.
   - If you wish to commit changes permanently, replace `ROLLBACK TO SAVEPOINT ...` with `COMMIT;`.

---

### Option B: Using SQL*Plus (Command Line)
1. Open Command Prompt or Terminal.
2. Connect to the database as the `LECTURER` user:
   ```cmd
   sqlplus LECTURER/your_password@localhost:1521/XEPDB1
   ```
3. Execute the script file:
   ```sql
   @26897_Ineza_Daniella_assignment1.sql
   ```

---

## 2. Environment & Schema Verification

Before executing assignment tasks, verify that the baseline database schema contains all required sample records:

| Table Name | Description | Expected Count | Verification Query |
| :--- | :--- | :---: | :--- |
| `STUDENTS` | Student profiles and GPA records | **50** | `SELECT COUNT(*) FROM STUDENTS;` |
| `COURSES` | Course catalog & credit listings | **15** | `SELECT COUNT(*) FROM COURSES;` |
| `ENROLLMENTS` | Course registration & grade records | **~90** | `SELECT COUNT(*) FROM ENROLLMENTS;` |
| `EMPLOYEES` | Staff, faculty & advisors | **40** | `SELECT COUNT(*) FROM EMPLOYEES;` |
| `DEPARTMENTS` | Academic & administrative units | **6** | `SELECT COUNT(*) FROM DEPARTMENTS;` |

---

## 3. Query Testing & Verification Process

### Section A: Filtering, Sorting, and Expressions
- **Task A1 (3 pts)**: Query filters `STUDENTS` where `gpa >= 3.5` ordered by `gpa DESC`. Verified boundary cases (e.g., student with GPA exactly 3.5 is included).
- **Task A2 (3 pts)**: Uses compound condition `department = 'Computer Science' AND credits = 4`. Verified case-sensitivity and correct course listing (`CS201`, `CS301`, `CS401`, `CS404`, `CS501`).
- **Task A3 (4 pts)**: Uses a searched `CASE` statement evaluating `GPA >= 3.7` ('Honors'), `GPA BETWEEN 3.0 AND 3.69` ('Good'), and `GPA < 3.0` ('Probation'). Verified top-down evaluation order.
- **Task A4 (5 pts)**: Evaluates email pattern matching `LIKE '%@email.com'` and ANSI date literal `enrollment_date >= DATE '2024-01-01'` sorted ascending by `enrollment_date`.

### Section B: Aggregation and Grouping
- **B1 (4 pts)**: Groups `EMPLOYEES` by `department` and computes `ROUND(AVG(salary), 2)` sorted descending.
- **B2 (4 pts)**: Uses `LEFT JOIN COURSES c ON ENROLLMENTS e` to count enrollments per course. Verified that courses with zero enrollments correctly display a count of `0`.
- **B3 (4 pts)**: Filters grouped courses using `HAVING COUNT(e.enrollment_id) > 5`. Verified that `WHERE` vs `HAVING` logic is maintained.
- **B4 (4 pts)**: Filters out `NULL` scores prior to grouping using `WHERE e.score IS NOT NULL` and computes `ROUND(AVG(score), 1)`.
- **B5 (4 pts)**: Global aggregate query deriving `MAX(gpa)`, `MIN(gpa)`, and `ROUND(AVG(gpa), 2)` across all 50 students in one result row.

### Section C: Joins
- **C1 (5 pts)**: Multi-table `INNER JOIN` across `ENROLLMENTS`, `STUDENTS`, and `COURSES` displaying student name, course name, and grade.
- **C2 (5 pts)**: `LEFT JOIN` matching `COURSES.department` to `DEPARTMENTS.department_name`. Preserves courses even if department budget is NULL.
- **C3 (5 pts)**: Self `LEFT JOIN` on `EMPLOYEES` mapping `manager_id -> employee_id`. Uses `NVL()` to display `'No Manager'` for top-level managers.
- **C4 (5 pts)**: Anti-join using `LEFT JOIN STUDENTS s ON ENROLLMENTS e` filtered with `WHERE e.student_id IS NULL` to identify unenrolled students without subqueries.
- **C5 (5 pts)**: Multi-join connecting `DEPARTMENTS` to manager `EMPLOYEES` and staff `EMPLOYEES`, grouping by department with manager name and staff count.

### Section D: Subqueries
- **D1 (5 pts)**: Two-level nested `IN` subqueries resolving course code `'CS202'` to `course_id`, then to enrolled `student_id`s, returning student names without `JOIN`.
- **D2 (5 pts)**: Correlated subquery computing per-course average score against scalar global average score subquery.
- **D3 (5 pts)**: Correlated subquery identifying employee(s) whose salary equals `MAX(salary)` of employees in their matching department.
- **D4 (5 pts)**: Subquery using `NOT IN` with explicit `WHERE course_id IS NOT NULL` filter to list courses with zero enrollments without `NOT IN NULL` pitfall.

### Section E: Data Definition & Manipulation
- **E1 (4 pts)**: Executed `ALTER TABLE STUDENTS ADD advisor_id NUMBER ADD CONSTRAINT fk_students_advisor FOREIGN KEY (advisor_id) REFERENCES EMPLOYEES(employee_id);`.
- **E2 (4 pts)**: `UPDATE EMPLOYEES SET salary = salary * 1.05 WHERE department = 'Engineering';` with preview `SELECT` and `SAVEPOINT` verification.
- **E3 (3 pts)**: Included preview `SELECT` identifying active enrollments with grade 'C' and score < 73, followed by equivalent `DELETE` statement.
- **E4 (4 pts)**: Created view `honor_roll` for students with `gpa >= 3.7` sorted by `gpa DESC` and verified with `SELECT * FROM honor_roll;`.

### Section F: Bonus
- **F1 (Bonus pts)**: Used window function `DENSE_RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC)` to rank students by GPA within each enrollment cohort.

---

## 4. Academic Integrity Statement

I confirm that all SQL queries, documentation, and reports submitted in this repository represent my own individual work, written and verified against my own local Oracle database instance.

- **Student Name**: Ineza Daniella
- **Student ID**: 26897
