# Assignment 1: SQL Mastery (INSY 8311)

**Student Name**: Dufitimana Arsene Johnkelly  
**Student ID**: 20251SEN009  
**Branch Name**: `20251SEN009_Dufitimana_Arsene_Johnkelly_Assignment1`  
**Course**: INSY 8311 – Database Development with PL/SQL  
**Institution**: Adventist University of Central Africa (AUCA)  

---

## 1. How to Run Queries in Oracle SQL Developer GUI (Step-by-Step)

Follow these simple steps to connect and run your queries one by one inside **Oracle SQL Developer**:

### Step 1: Open Oracle SQL Developer
Launch Oracle SQL Developer from your desktop or start menu.

### Step 2: Create / Open Database Connection
1. In the **Connections** panel on the left, click the green plus icon **`+`** (New Connection).
2. Enter the following connection parameters:
   * **Name**: `AUCA_Lecturer_XEPDB1`
   * **Username**: `LECTURER`
   * **Password**: `AUCA2025` *(or your configured password)*
   * **Connection Type**: `Basic`
   * **Hostname**: `localhost`
   * **Port**: `1521`
   * **Service Name**: `xepdb1`
3. Click **Test** (ensure it says *Status: Success*), then click **Connect**.

### Step 3: Open the SQL Script File
1. Go to top menu: **File** &rarr; **Open**.
2. Navigate to your repository folder and open:
   `Assignment1/20251SEN009_Dufitimana_Arsene_Johnkelly_Assignment1.sql`
3. Make sure the worksheet is associated with your `AUCA_Lecturer_XEPDB1` connection (top-right dropdown in the worksheet).

### Step 4: Execute Queries One by One
To run any query individually:
1. Click your mouse anywhere inside the query text (or highlight the query).
2. Press **`Ctrl + Enter`** on your keyboard (or click the green **Run Statement ▶️** icon in the toolbar).
3. The result table will immediately appear in the **Query Result** tab at the bottom.

---

## 2. Query-by-Query Breakdown, Expected Results & Verification

---

### SECTION A: Filtering, Sorting, and Expressions

#### **Task A1: Students with GPA >= 3.5**
* **Query**:
  ```sql
  SELECT 
      first_name, 
      last_name, 
      email
  FROM students
  WHERE gpa >= 3.5
  ORDER BY gpa DESC;
  ```
* **How to Run**: Highlight the query and press `Ctrl + Enter`.
* **Expected Result**: **25 rows returned**. Lists student first name, last name, and email sorted from highest GPA to lowest (e.g., Emma Davis, Opal Turner, Kate Thomas).
* **Breakdown & Observation**: Filters using `WHERE gpa >= 3.5` and orders descending by `gpa DESC`. Accurately isolates top academic performers.

---

#### **Task A2: 4-Credit Computer Science Courses**
* **Query**:
  ```sql
  SELECT 
      course_name, 
      course_code, 
      instructor
  FROM courses
  WHERE department = 'Computer Science'
    AND credits = 4;
  ```
* **How to Run**: Highlight the query and press `Ctrl + Enter`.
* **Expected Result**: **5 rows returned** (`CS201` DBMS, `CS301` Data Structures, `CS401` Algorithms, `CS404` Operating Systems, `CS501` Machine Learning).
* **Breakdown & Observation**: Uses logical `AND` to satisfy both department matching and credit requirements simultaneously.

---

#### **Task A3: Academic Standing using CASE Expression**
* **Query**:
  ```sql
  SELECT 
      first_name || ' ' || last_name AS student_name,
      CASE 
          WHEN gpa >= 3.7 THEN 'Honors'
          WHEN gpa >= 3.0 THEN 'Good'
          ELSE 'Probation'
      END AS standing
  FROM students;
  ```
* **How to Run**: Highlight the query and press `Ctrl + Enter`.
* **Expected Result**: **50 rows returned** (all 50 students categorized).
* **Breakdown & Observation**: Evaluates each student sequentially. Students with GPA $\ge 3.7$ get `Honors`, GPA between $3.0$ and $3.69$ get `Good`, and GPA $< 3.0$ receive `Probation`.

---

#### **Task A4: Email Domain & Enrollment Date Filter**
* **Query**:
  ```sql
  SELECT 
      first_name || ' ' || last_name AS student_name,
      enrollment_date
  FROM students
  WHERE email LIKE '%@email.com'
    AND enrollment_date >= DATE '2024-01-01'
  ORDER BY enrollment_date ASC;
  ```
* **How to Run**: Highlight the query and press `Ctrl + Enter`.
* **Expected Result**: **25 rows returned** sorted chronologically from `15-JAN-24` to `01-SEP-24`.
* **Breakdown & Observation**: Uses wildcard pattern `LIKE '%@email.com'` and ANSI date literal `DATE '2024-01-01'` on `STUDENTS.enrollment_date` (not `ENROLLMENTS`).

---

### SECTION B: Aggregation and Grouping

#### **Task B1: Average Salary per Department**
* **Query**:
  ```sql
  SELECT 
      department,
      ROUND(AVG(salary), 2) AS avg_salary
  FROM employees
  GROUP BY department
  ORDER BY avg_salary DESC;
  ```
* **How to Run**: Highlight the query and press `Ctrl + Enter`.
* **Expected Result**: **6 rows returned** (Mathematics: `82500.00`, Computer Science: `72133.33`, Engineering: `69666.67`, Psychology: `67000.00`, Business: `57444.44`).
* **Breakdown & Observation**: Groups employee salaries by department, computes the mean using `AVG()`, and formats cleanly with `ROUND(..., 2)`.

---

#### **Task B2: Course Enrollment Counts (Preserving 0 Enrollments)**
* **Query**:
  ```sql
  SELECT 
      c.course_name,
      COUNT(e.course_id) AS student_count
  FROM courses c
  LEFT JOIN enrollments e ON c.course_id = e.course_id
  GROUP BY c.course_id, c.course_name
  ORDER BY student_count DESC;
  ```
* **How to Run**: Highlight the query and press `Ctrl + Enter`.
* **Expected Result**: **15 rows returned** (all 15 courses listed).
* **Breakdown & Observation**: Using `LEFT JOIN` and `COUNT(e.course_id)` guarantees that courses with zero enrollments display `0` rather than being dropped or showing `1`.

---

#### **Task B3: Courses with > 5 Enrollments using HAVING**
* **Query**:
  ```sql
  SELECT 
      c.course_name,
      COUNT(e.enrollment_id) AS enrollment_count
  FROM courses c
  JOIN enrollments e ON c.course_id = e.course_id
  GROUP BY c.course_id, c.course_name
  HAVING COUNT(e.enrollment_id) > 5;
  ```
* **How to Run**: Highlight the query and press `Ctrl + Enter`.
* **Expected Result**: **5 rows returned** (Introduction to Programming: 10, PL/SQL: 10, DBMS: 9, Data Structures: 6, Web Development: 6).
* **Breakdown & Observation**: `HAVING` filters aggregated course groups to only include those strictly exceeding 5 students.

---

#### **Task B4: Student Average Score (Non-NULL Only)**
* **Query**:
  ```sql
  SELECT 
      s.first_name || ' ' || s.last_name AS full_name,
      ROUND(AVG(e.score), 1) AS average_score
  FROM students s
  JOIN enrollments e ON s.student_id = e.student_id
  WHERE e.score IS NOT NULL
  GROUP BY s.student_id, s.first_name, s.last_name;
  ```
* **How to Run**: Highlight the query and press `Ctrl + Enter`.
* **Expected Result**: **50 rows returned** showing student full names and their average exam score (e.g., Opal Turner: 95.0, Chloe Lopez: 94.5, Emma Davis: 94.2).
* **Breakdown & Observation**: `WHERE e.score IS NOT NULL` ensures unscored enrollments do not skew averages.

---

#### **Task B5: GPA Summary Metrics (MAX, MIN, AVG)**
* **Query**:
  ```sql
  SELECT 
      MAX(gpa) AS highest_gpa,
      MIN(gpa) AS lowest_gpa,
      ROUND(AVG(gpa), 2) AS average_gpa
  FROM students;
  ```
* **How to Run**: Highlight the query and press `Ctrl + Enter`.
* **Expected Result**: **1 summary row**: `HIGHEST_GPA: 3.90 | LOWEST_GPA: 2.70 | AVERAGE_GPA: 3.39`.
* **Breakdown & Observation**: Calculates aggregate statistics across the entire student population in a single efficient query.

---

### SECTION C: Joins

#### **Task C1: 3-Table Inner Join**
* **Query**:
  ```sql
  SELECT 
      s.first_name || ' ' || s.last_name AS student_name,
      c.course_name,
      e.grade
  FROM students s
  JOIN enrollments e ON s.student_id = e.student_id
  JOIN courses c ON e.course_id = c.course_id;
  ```
* **How to Run**: Highlight the query and press `Ctrl + Enter`.
* **Expected Result**: **75 rows returned** showing student names, course names, and grades.
* **Breakdown & Observation**: Performs relational joins across `STUDENTS`, `ENROLLMENTS`, and `COURSES` via primary/foreign key connections.

---

#### **Task C2: Course-to-Department Budget Left Join**
* **Query**:
  ```sql
  SELECT 
      c.course_name,
      c.department,
      d.budget
  FROM courses c
  LEFT JOIN departments d ON c.department = d.department_name;
  ```
* **How to Run**: Highlight the query and press `Ctrl + Enter`.
* **Expected Result**: **15 rows returned** showing all courses alongside their department's budget.
* **Breakdown & Observation**: Uses `LEFT JOIN` so courses without an active matching department budget are preserved.

---

#### **Task C3: Employee & Manager Self-Join**
* **Query**:
  ```sql
  SELECT 
      e.first_name || ' ' || e.last_name AS employee_name,
      NVL2(m.employee_id, m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
  FROM employees e
  LEFT JOIN employees m ON e.manager_id = m.employee_id;
  ```
* **How to Run**: Highlight the query and press `Ctrl + Enter`.
* **Expected Result**: **40 rows returned**. Executive managers display `'No Manager'` while staff members display their manager's full name.
* **Breakdown & Observation**: Uses a self-join `EMPLOYEES e LEFT JOIN EMPLOYEES m` with `NVL2()` for clean NULL handling.

---

#### **Task C4: Anti-Join for Un-enrolled Students (No Subqueries)**
* **Query**:
  ```sql
  SELECT 
      s.student_id,
      s.first_name || ' ' || s.last_name AS student_name
  FROM students s
  LEFT JOIN enrollments e ON s.student_id = e.student_id
  WHERE e.student_id IS NULL;
  ```
* **How to Run**: Highlight the query and press `Ctrl + Enter`.
* **Expected Result**: **0 rows returned (no rows selected)** in the current dataset.
* **Breakdown & Observation**: Implements a pure anti-join pattern (`LEFT JOIN ... WHERE e.student_id IS NULL`) strictly avoiding subqueries as instructed.

---

#### **Task C5: Department Manager & Headcount Summary**
* **Query**:
  ```sql
  SELECT 
      d.department_name,
      NVL2(m.employee_id, m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name,
      COUNT(e.employee_id) AS employee_count
  FROM departments d
  LEFT JOIN employees m ON d.manager_id = m.employee_id
  LEFT JOIN employees e ON d.department_name = e.department
  GROUP BY d.department_id, d.department_name, m.employee_id, m.first_name, m.last_name;
  ```
* **How to Run**: Highlight the query and press `Ctrl + Enter`.
* **Expected Result**: **6 rows returned** (Computer Science: 15, Business: 9, Mathematics: 4, Psychology: 5, Engineering: 6, English: 0).
* **Breakdown & Observation**: Produces exactly one row per department showing its manager and total employee headcount.

---

### SECTION D: Subqueries

#### **Task D1: Students in CS202 using Subqueries Only (No Joins)**
* **Query**:
  ```sql
  SELECT first_name || ' ' || last_name AS student_name
  FROM students
  WHERE student_id IN (
      SELECT student_id 
      FROM enrollments 
      WHERE course_id = (
          SELECT course_id 
          FROM courses 
          WHERE course_code = 'CS202'
      )
  );
  ```
* **How to Run**: Highlight the query and press `Ctrl + Enter`.
* **Expected Result**: **10 rows returned** (Alice Johnson, Carol White, David Green, Grace Wilson, Kate Thomas, Mia Martin, Quinn Garcia, Victor Lewis, Finn Green, Vince Stewart).
* **Breakdown & Observation**: Solved purely with 2-level nested subqueries without any JOIN clauses.

---

#### **Task D2: Courses with Above-Average Scores (Correlated Subquery)**
* **Query**:
  ```sql
  SELECT c.course_id, c.course_name
  FROM courses c
  WHERE (
      SELECT AVG(e.score)
      FROM enrollments e
      WHERE e.course_id = c.course_id
  ) > (
      SELECT AVG(score)
      FROM enrollments
  );
  ```
* **How to Run**: Highlight the query and press `Ctrl + Enter`.
* **Expected Result**: **9 rows returned** (Course IDs: 102, 103, 105, 108, 110, 111, 112, 113, 115).
* **Breakdown & Observation**: Compares each individual course average against the global average score dynamically.

---

#### **Task D3: Highest Salary per Department (Correlated Subquery)**
* **Query**:
  ```sql
  SELECT 
      e.employee_id,
      e.first_name || ' ' || e.last_name AS employee_name,
      e.department,
      e.salary
  FROM employees e
  WHERE e.salary = (
      SELECT MAX(sub.salary)
      FROM employees sub
      WHERE sub.department = e.department
  );
  ```
* **How to Run**: Highlight the query and press `Ctrl + Enter`.
* **Expected Result**: **6 rows returned** showing the highest earner in each department (Amy Professor: $102,000, Tina Professor: $98,000, Laura Professor: $91,000, Kyle Researcher: $85,000, Chris Analyst: $68,000, Mike Analyst: $65,000).
* **Breakdown & Observation**: The inner subquery references outer department `e.department` to determine the department's top salary.

---

#### **Task D4: Un-enrolled Courses via NOT IN**
* **Query**:
  ```sql
  SELECT course_name
  FROM courses
  WHERE course_id NOT IN (
      SELECT DISTINCT course_id
      FROM enrollments
      WHERE course_id IS NOT NULL
  );
  ```
* **How to Run**: Highlight the query and press `Ctrl + Enter`.
* **Expected Result**: **0 rows returned (no rows selected)** in the current dataset.
* **Breakdown & Observation**: Uses null-safe `NOT IN` logic with `WHERE course_id IS NOT NULL` to identify un-enrolled courses.

---

### SECTION E: Data Definition & Manipulation (DDL / DML)

#### **Task E1: Add Foreign Key Column (advisor_id)**
* **Statement**:
  ```sql
  ALTER TABLE students 
  ADD advisor_id NUMBER REFERENCES employees(employee_id);
  ```
* **How to Run**: Highlight the statement and press `Ctrl + Enter`.
* **Expected Result**: *Table STUDENTS altered.*
* **Breakdown & Observation**: Adds a new column `advisor_id` with a foreign key constraint referencing `EMPLOYEES(employee_id)`.

---

#### **Task E2: 5% Salary Increase for Engineering**
* **Statement**:
  ```sql
  UPDATE employees
  SET salary = salary * 1.05
  WHERE department = 'Engineering';
  ```
* **How to Run**: Highlight the statement and press `Ctrl + Enter`.
* **Expected Result**: *6 rows updated.*
* **Breakdown & Observation**: Raises salary by 5% (`salary * 1.05`) specifically for employees in Engineering.

---

#### **Task E3: Inspection SELECT and Selective DELETE**
* **Step 1 — Verification SELECT**:
  ```sql
  SELECT *
  FROM enrollments
  WHERE status = 'Active'
    AND grade = 'C'
    AND score < 73;
  ```
  *Expected Result*: **5 rows returned** (Enrollment IDs: 8, 20, 26, 50, 70).

* **Step 2 — Deletion Statement**:
  ```sql
  DELETE FROM enrollments
  WHERE status = 'Active'
    AND grade = 'C'
    AND score < 73;
  ```
  *Expected Result*: *5 rows deleted.*

---

#### **Task E4: Honor Roll View Creation & Verification**
* **Step 1 — Create View**:
  ```sql
  CREATE OR REPLACE VIEW honor_roll AS
  SELECT 
      first_name || ' ' || last_name AS full_name,
      gpa,
      enrollment_date
  FROM students
  WHERE gpa >= 3.7
  ORDER BY gpa DESC;
  ```
  *Expected Result*: *View HONOR_ROLL created.*

* **Step 2 — Query View**:
  ```sql
  SELECT * FROM honor_roll;
  ```
  *Expected Result*: **17 rows returned** (all students with $\text{GPA} \ge 3.7$ sorted descending).

---

### SECTION F: Bonus (Window Functions)

#### **Task F1: Cohort GPA Ranking using DENSE_RANK()**
* **Query**:
  ```sql
  SELECT 
      first_name || ' ' || last_name AS student_name,
      enrollment_date,
      gpa,
      DENSE_RANK() OVER (
          PARTITION BY enrollment_date 
          ORDER BY gpa DESC
      ) AS cohort_gpa_rank
  FROM students
  ORDER BY enrollment_date, cohort_gpa_rank;
  ```
* **How to Run**: Highlight the query and press `Ctrl + Enter`.
* **Expected Result**: **50 rows returned**. Students are partitioned into their enrollment cohorts (`01-SEP-23`, `15-JAN-24`, `01-SEP-24`) and ranked by GPA without gaps.
* **Breakdown & Observation**: Analytic window function partitions and ranks students dynamically without collapsing rows or needing self-joins.
