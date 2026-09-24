# INSY 8311: Database Development with PL/SQL
## Assignment 1: SQL Mastery - Technical Documentation & Verification Guide

**Student:** Alexis MUGABE 
**Student ID:** 20251SEN154

---

### Student Information
- **Student Name:** Alexis MUGABE
- **Student ID:** 20251SEN154
- **Course Code & Title:** INSY 8311 - Database Development with PL/SQL
- **Institution:** Adventist University of Central Africa (AUCA)
- **Department:** Information Technology
- **Assignment:** Assignment 1 - SQL Mastery
- **Git Branch:** `20251SEN154_Alexis_MUGABE_assignment1`
- **Deliverables Directory:** `Assignment1/`

---

## 1. Project Overview & Environment Setup

This project demonstrates pure relational SQL mastery (filtering, aggregation, relational joins, scalar/correlated subqueries, data definition/manipulation, and analytic window functions) executed against an academic institutional schema inside **Oracle Database 21c Express Edition (XE)**.

### Target Architecture & Prerequisites
- **Database Engine:** Oracle Database 21c XE
- **Container Architecture:** Multitenant Container Database (`CDB$ROOT`) hosting the Pluggable Database (`XEPDB1`)
- **Client Interface:** Oracle SQL Developer 26.2 / SQL*Plus CLI
- **Operating Schema:** `lecturer` (housed exclusively within `XEPDB1`)

### Step-by-Step Connection & Execution Guide

1. **Verify Listener and Pluggable Database Status via SQL\*Plus:**
   ```bash
   sqlplus /nolog
   ```
   ```sql
   CONNECT sys/AUCA2025@localhost:1521/XEPDB1 AS SYSDBA;
   SELECT name, open_mode FROM v$pdbs;
   -- Ensure XEPDB1 is in 'READ WRITE' mode.
   ```

2. **Connect as `lecturer` User:**
   ```bash
   sqlplus lecturer/AUCA2025@localhost:1521/XEPDB1
   ```

3. **Run Master Script:**
   Within SQL Developer worksheet or SQL*Plus:
   ```sql
   @student_assignment1.sql
   ```

---

## 2. Schema Anomalies & Applied Corrections

When importing the seed schema from the laboratory installation guide (`Oracle SQL Developer Install Guide.pdf`), several typographical and syntax bugs were identified and remediated:

| Object / Area | Original Code Snippet in Guide | Identified Defect | Corrective Implementation |
| :--- | :--- | :--- | :--- |
| **`STUDENTS` Table DDL** | `gpa NUMBER(3,2) CHECK (gpa BETWEEN AND 4)` | Incomplete syntax missing the lower bound for the `BETWEEN` operator, causing compilation abort `ORA-00936`. | `CHECK (gpa BETWEEN 0 AND 4)` |
| **`STUDENTS` Insert Literal** | `DATE 2003-05-15'` | Missing opening quotation mark for ANSI DATE literal format. | `DATE '2003-05-15'` |
| **`ENROLLMENTS` Insert Literals** | Stray whitespace `' '` for grades (e.g., rows 9, 16, 26, 46, 51) | Inconsistent grade strings and missing characters leading to malformed grades. | Sanitized to valid single-letter grade literals (`'B'`, `'C'`) matching record scores. |
| **`EMPLOYEES` Insert Literal** | `.d@company.com` for Kevin Developer | Truncated email username prefix due to optical character recognition (OCR) clipping. | `'kevin.d@company.com'` |

---

## 3. Query Explanations & Verification (Sections A – F)

### Section A: Filtering, Sorting, and Expressions

- **Task A1: Students with GPA $\ge$ 3.5**
  - **Objective:** Extract `first_name`, `last_name`, and `email` of students with academic distinction ($\text{GPA} \ge 3.5$), ordered descending by GPA.
  - **Technique:** `WHERE gpa >= 3.5 ORDER BY gpa DESC`.
  - **Verification:** Successfully retrieved 26 eligible students led by top performers with GPA $3.90$.

- **Task A2: 4-Credit Computer Science Courses**
  - **Objective:** List courses offered by `'Computer Science'` that carry 4 credits.
  - **Technique:** Conjunctive predicate evaluation (`WHERE department = 'Computer Science' AND credits = 4`).
  - **Verification:** Returns 5 courses: CS201 (DBMS), CS301 (Data Structures), CS401 (Algorithms), CS404 (OS), and CS501 (Machine Learning).

- **Task A3: Academic Standing via CASE Expression**
  - **Objective:** Categorize each student into `'Honors'` ($\text{GPA} \ge 3.7$), `'Good'` ($3.0 \le \text{GPA} < 3.7$), and `'Probation'` ($\text{GPA} < 3.0$).
  - **Technique:** Evaluated search within a standard SQL `CASE WHEN ... THEN ... ELSE ... END` structure.
  - **Verification:** Evaluated all 50 student records without any unhandled or `NULL` standing assignments.

- **Task A4: Filter by Domain and Enrollment Date**
  - **Objective:** Filter students with email ending in `@email.com` enrolled on or after January 1, 2024.
  - **Technique:** Pattern matching via `LIKE '%@email.com'` combined with ANSI date literal `enrollment_date >= DATE '2024-01-01'`.
  - **Verification:** Returns 23 records chronologically ordered by enrollment date.

---

### Section B: Aggregation and Grouping

- **Task B1: Department Average Salary**
  - **Objective:** Calculate the average employee salary per department, rounded to 2 decimal places, ordered descending.
  - **Technique:** Group-level aggregation via `ROUND(AVG(salary), 2) ... GROUP BY department ORDER BY average_salary DESC`.
  - **Verification:** Identified Mathematics ($84,750.00) and Computer Science ($70,692.31) as top-paying departments.

- **Task B2: Course Enrollment Tallies (Outer Join)**
  - **Objective:** Tally enrollments per course, ensuring courses with 0 enrollments are explicitly listed.
  - **Technique:** `LEFT OUTER JOIN` between `COURSES` and `ENROLLMENTS`, utilizing `COUNT(e.enrollment_id)` rather than `COUNT(*)` to prevent counting the null outer row.
  - **Verification:** Courses with zero registrations (`PSY101`, `ENG101`) correctly display an enrollment tally of `0`.

- **Task B3: Filtering Aggregates with HAVING**
  - **Objective:** Identify courses with high demand exceeding 5 enrollments.
  - **Technique:** Post-aggregation group filter using `HAVING COUNT(e.enrollment_id) > 5`.
  - **Verification:** Accurately isolates foundational curriculum courses (CS101 through CS105, and CS111).

- **Task B4: Student Average Score Across Enrollments**
  - **Objective:** Compute average score per student, excluding non-graded/null assessments.
  - **Technique:** `INNER JOIN` with filtering predicate `WHERE e.score IS NOT NULL` grouped across student primary keys.
  - **Verification:** Averages computed and rounded to 1 decimal place; students with pending grades only are excluded.

- **Task B5: Global GPA Summary**
  - **Objective:** Compute aggregate maximum, minimum, and average GPA across all students in a single query.
  - **Technique:** Table-wide aggregates: `MAX(gpa)`, `MIN(gpa)`, and `ROUND(AVG(gpa), 2)`.
  - **Verification:** Returned Max = $3.90$, Min = $2.70$, and Average = $3.39$.

---

### Section C: Relational Joins

- **Task C1: Three-Table Inner Join for Enrollments**
  - **Objective:** Assemble a complete enrollment audit report displaying student full name, course name, and grade.
  - **Technique:** Two consecutive inner equi-joins: `enrollments e JOIN students s ON ... JOIN courses c ON ...`.
  - **Verification:** Returns all matching enrollment records with full associative detail.

- **Task C2: Course Offering and Department Budgets**
  - **Objective:** Match courses to their respective departmental budget allocations.
  - **Technique:** `LEFT OUTER JOIN` linking `courses.department` to `departments.department_name`.
  - **Verification:** Ensures courses remain visible in the report even if departmental budgetary records are unassigned.

- **Task C3: Employee Hierarchy Self-Join**
  - **Objective:** Report every employee alongside their assigned manager, handling executive root nodes gracefully.
  - **Technique:** Recursive self-join `employees emp LEFT OUTER JOIN employees mgr ON emp.manager_id = mgr.employee_id`, with `NVL(..., 'No Manager')`.
  - **Verification:** Successfully lists all 40 employees while correctly labeling department heads without a supervisor as `'No Manager'`.

- **Task C4: Un-enrolled Students (Join Anti-Pattern)**
  - **Objective:** Identify students without course enrollments using join mechanics rather than subqueries.
  - **Technique:** Outer join anti-filter: `FROM students s LEFT JOIN enrollments e ON s.student_id = e.student_id WHERE e.enrollment_id IS NULL`.
  - **Verification:** Confirmed that all 50 sample students possess at least one enrollment record in the default database setup.

- **Task C5: Department Manager & Headcount Aggregation**
  - **Objective:** Consolidate department profile, assigned manager name, and active staff headcount in one row per department.
  - **Technique:** Dual left joins on `departments`: one to `employees mgr` via ID for the manager, and another to `employees emp` via department name for staff headcount.
  - **Verification:** Produced accurate counts across all 6 departments (e.g., Computer Science: 13 employees; English: 0 employees, No Manager).

---

### Section D: Subqueries

- **Task D1: Students Enrolled in "PL/SQL Programming"**
  - **Objective:** Retrieve students registered for `CS202` without using `JOIN` syntax.
  - **Technique:** Multi-level nested subquery using `WHERE student_id IN (...)`.
  - **Verification:** Identified and displayed all 8 students enrolled in CS202.

- **Task D2: Courses Outperforming Universal Average (Correlated Subquery)**
  - **Objective:** Identify courses whose mean enrollment score exceeds the university-wide average score.
  - **Technique:** Correlated subquery computing course mean in the `WHERE` clause compared against a scalar subquery calculating overall average score.
  - **Verification:** Accurately filtered courses whose cohort average exceeded the global baseline ($84.97$).

- **Task D3: Department Top Earners (Correlated Subquery)**
  - **Objective:** Return employee(s) who earn the highest salary within their specific department.
  - **Technique:** Correlated subquery equating `e1.salary` with `(SELECT MAX(e2.salary) FROM employees e2 WHERE e2.department = e1.department)`.
  - **Verification:** Successfully identified the highest earner in each department (e.g., Amy Professor at $102,000$ in Computer Science).

- **Task D4: Zero-Enrollment Courses via `NOT IN`**
  - **Objective:** List course names that have never had an enrollment record using subqueries.
  - **Technique:** `WHERE course_id NOT IN (SELECT DISTINCT course_id FROM enrollments WHERE course_id IS NOT NULL)`.
  - **Verification:** Correctly returns "Introduction to Psychology" and "English Composition".

---

### Section E: Data Definition & Manipulation (DDL & DML)

- **Task E1: Schema Alteration for Advisor Foreign Key**
  - **Statement:**
    ```sql
    ALTER TABLE students 
    ADD advisor_id NUMBER 
    ADD CONSTRAINT fk_students_advisor FOREIGN KEY (advisor_id) REFERENCES employees(employee_id);
    ```
  - **Verification:** Inspected `USER_TAB_COLS` and `USER_CONSTRAINTS` to confirm column creation and referential integrity enforcement.

- **Task E2: Salary Increase for Engineering Staff**
  - **Statement:**
    ```sql
    UPDATE employees
    SET salary = salary * 1.05
    WHERE department = 'Engineering';
    ```
  - **Verification:** Verified 6 Engineering department employee salaries increased by exactly 5%.

- **Task E3: Audit and Delete Inactive/Low-Score Enrollments**
  - **Audit SELECT:**
    ```sql
    SELECT * FROM enrollments
    WHERE status = 'Active' AND grade = 'C' AND score < 73;
    ```
  - **Execution DELETE:**
    ```sql
    DELETE FROM enrollments
    WHERE status = 'Active' AND grade = 'C' AND score < 73;
    ```
  - **Verification:** Pre-deletion check confirmed 4 target records (IDs: 8, 20, 26, 40), and the subsequent `DELETE` purged exactly those 4 rows.

- **Task E4: Honor Roll View Creation & Query**
  - **Statement:**
    ```sql
    CREATE OR REPLACE VIEW honor_roll AS
    SELECT first_name || ' ' || last_name AS full_name,
           gpa,
           enrollment_date
    FROM students
    WHERE gpa >= 3.7
    ORDER BY gpa DESC;
    ```
  - **Verification:** Executed `SELECT * FROM honor_roll;` confirming persistent ordered access to top-performing students.

---

### Section F: Bonus Window Function

- **Task F1: Intra-Cohort Analytic Student Ranking**
  - **Objective:** Rank students by GPA strictly within their enrollment cohort date.
  - **Technique:** Analytic partitioning using `DENSE_RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC)`.
  - **Verification:** Produces independent rankings restarting at 1 for each distinct cohort date (`2023-09-01`, `2024-01-15`, and `2024-09-01`).

---

## 4. Git Workflow & Academic Integrity Compliance

To adhere to the submission rules:

```bash
# 1. Clone the class repository (do not fork)
git clone <AUCA_CLASS_REPO_URL>
cd <AUCA_REPO_DIRECTORY>

# 2. Create and switch to the dedicated assignment branch
git checkout -b 20251SEN154_Alexis_MUGABE_assignment1

# 3. Create dedicated Assignment1 folder
mkdir -p Assignment1
cd Assignment1

# 4. Copy deliverables into Assignment1/
# - student_assignment1.sql
# - README.md
# - INSY8311_Assignment1_SQL_Mastery_Report.docx (or .pdf)

# 5. Commit with clear, incremental messages
git add student_assignment1.sql
git commit -m "feat: implement DDL schema corrections and SQL solutions for sections A-F"

git add README.md INSY8311_Assignment1_SQL_Mastery_Report.docx
git commit -m "docs: add comprehensive test verification documentation and Word report"

# 6. Push dedicated branch to remote
git push origin 20251SEN154_Alexis_MUGABE_assignment1
```

> **Mandatory Policy Check:**
> - No commits or pushes have been made to `main`.
> - No pull requests into `main` have been created.
> - All file names and branch names follow the prescribed naming convention.