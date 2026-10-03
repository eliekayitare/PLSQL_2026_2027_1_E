# Assignment 2: PL/SQL Fundamentals (INSY 8311)

**Student Name**: Dufitimana Arsene Johnkelly  
**Student ID**: 20251SEN009  
**Branch Name**: `20251SEN009_Dufitimana_Arsene_Johnkelly_Assignment2`  
**Course**: INSY 8311 – Database Development with PL/SQL  
**Institution**: Adventist University of Central Africa (AUCA)  

---

## 1. How to Run Queries in Oracle SQL Developer GUI

Follow these simple steps to run queries and PL/SQL blocks one by one inside **Oracle SQL Developer**:

### Step 1: Open Oracle SQL Developer & Connect
1. Connect to your `XEPDB1` pluggable database as the `LECTURER` user.
   * **Host**: `localhost`
   * **Port**: `1521`
   * **Service Name**: `xepdb1`
   * **Username**: `LECTURER`
   * **Password**: `AUCA2025`

### Step 2: Open the SQL Worksheet
1. Go to top menu: **File** &rarr; **Open**.
2. Open: `Assignment2/20251SEN009_Dufitimana_Arsene_Johnkelly_Assignment2.sql`.
3. Ensure **`SET SERVEROUTPUT ON;`** is executed at the start of your session so DBMS_OUTPUT messages appear in the output panel.

### Step 3: Run Queries and Blocks One by One
1. Place your cursor inside the query or highlight the specific block.
2. Press **`Ctrl + Enter`** on your keyboard (or click the green **Run Statement ▶️** button).
3. The tabular result or `DBMS_OUTPUT` log will appear in the output window below.

---

## 2. Section A: SQL Recap Breakdown & Verification

### **Task A1(a): Multi-Department Statistics**
* **Query**:
  ```sql
  SELECT 
      d.department_name,
      d.location,
      COUNT(e.employee_id) AS num_employees,
      NVL(SUM(e.salary), 0) AS total_salary_bill,
      NVL(ROUND(AVG(e.salary), 2), 0) AS avg_salary,
      (
          SELECT COUNT(*)
          FROM courses c
          WHERE c.department = d.department_name
      ) AS num_courses
  FROM departments d
  LEFT JOIN employees e ON d.department_name = e.department
  GROUP BY d.department_id, d.department_name, d.location
  ORDER BY total_salary_bill DESC;
  ```
* **Expected Output**: **6 rows returned**
  * **Computer Science**: 15 employees, Total Salary: RWF 1,082,000.00, Avg Salary: RWF 72,133.33, 10 courses.
  * **Business**: 9 employees, Total Salary: RWF 517,000.00, Avg Salary: RWF 57,444.44, 1 course.
  * **Engineering**: 6 employees, Total Salary: RWF 418,000.00, Avg Salary: RWF 69,666.67, 0 courses.
  * **Psychology**: 5 employees, Total Salary: RWF 335,000.00, Avg Salary: RWF 67,000.00, 1 course.
  * **Mathematics**: 4 employees, Total Salary: RWF 330,000.00, Avg Salary: RWF 82,500.00, 2 courses.
  * **English**: 0 employees, Total Salary: RWF 0.00, Avg Salary: RWF 0.00, 1 course.

* **Important Observation & Cartesian Product Explanation**:
  > Joining `EMPLOYEES` and `COURSES` to `DEPARTMENTS` in the same `FROM` clause would create a **Cartesian product** for each department (every employee row paired with every course row). For example, in Computer Science (15 employees and 10 courses), a direct multi-join produces 150 rows. This falsely multiplies the employee count by 10 and inflates the total salary bill ten-fold. Using a `LEFT JOIN` for employees and an isolated **correlated subquery** for the course count ensures accurate counts and sums.

---

### **Task A1(b): Over-Budget Departments Filter (`HAVING`)**
* **Query**:
  ```sql
  SELECT 
      d.department_name,
      d.budget,
      SUM(e.salary) AS total_salary_bill,
      (SUM(e.salary) - d.budget) AS amount_over_budget
  FROM departments d
  JOIN employees e ON d.department_name = e.department
  GROUP BY d.department_id, d.department_name, d.budget
  HAVING SUM(e.salary) > d.budget;
  ```
* **Expected Output**: **1 row returned**
  * **Computer Science**: Budget: RWF 750,000.00, Total Salary: RWF 1,082,000.00, Amount Over Budget: RWF 332,000.00.
* **Breakdown & Observation**: Isolates departments where employee payroll exceeds the allocated operational budget using `HAVING SUM(e.salary) > d.budget`.

---

## 3. Approach, Lessons Learned & Challenges

### **Approach Used**
* Used `LEFT JOIN` on `EMPLOYEES` to ensure departments with zero employees (such as English) are still preserved.
* Utilized scalar correlated subqueries to calculate course counts independently per department to avoid relational duplication.
* Handled `NULL` values cleanly using `NVL()` for zero-employee aggregates.

### **Lessons Learned**
* Understanding how independent one-to-many relationships (Department &rarr; Employees and Department &rarr; Courses) interact when joined together.
* Mastering the use of scalar subqueries in the `SELECT` list to aggregate separate relational branches without cross-multiplication.

### **Challenges Faced**
* Preventing row inflation caused by joining two separate child tables to the same parent table.
* Handled by separating the course aggregation into an autonomous correlated subquery.
