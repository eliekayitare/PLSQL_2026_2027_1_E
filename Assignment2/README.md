# Assignment 2: PL/SQL Fundamentals (Variables, Conditions, and Loops)

**Student Name:** Ineza Daniella  
**Student ID:** 26897  
**Course:** INSY 8311 – Database Development with PL/SQL  
**Department:** Information Technology, Adventist University of Central Africa (AUCA)  
**Git Branch:** `26897_Ineza_Daniella_assignment2`  

---

## 1. Executive Summary & Approach

This assignment explores fundamental PL/SQL programming constructs while building upon standard SQL querying capabilities. All queries and PL/SQL anonymous blocks were developed, compiled, and verified against the `LECTURER` database schema (`STUDENTS`, `COURSES`, `ENROLLMENTS`, `EMPLOYEES`, `DEPARTMENTS`).

### Key PL/SQL Concepts Implemented:
* **Variables & Anchored Types (`%TYPE`, `%ROWTYPE`)**: Dynamic data binding ensuring schema independence and strong typing.
* **Conditional Control (`IF/ELSIF/ELSE`, Searched & Simple `CASE`)**: Multi-way branching for score grading, commission evaluation, and building allocation.
* **Iterative Control (`LOOP`, `WHILE`, `FOR`)**: 
  * Basic `LOOP` with `EXIT WHEN` for cumulative tuition fee calculations.
  * Explicit cursor-driven `WHILE` loop for department salary aggregation.
  * Numeric `FOR` loop for iterating student records and calculating academic honors.
* **Combined Challenge**: Single procedural block for employee profiling, service classification, raise recommendation, and department peer analysis.
* **Explicit Cursors**: Parameterized and standard explicit cursor declarations following established PL/SQL design patterns.

---

## 2. Technical Explanations & Analytical Tasks

### 2.1 Task A1 Explanation: Multi-Table Join vs Correlated Subquery
**Question:** *Why does joining `EMPLOYEES` and `COURSES` directly to `DEPARTMENTS` in a single query result in incorrect counts?*

**Answer:**  
Joining `EMPLOYEES` and `COURSES` directly to `DEPARTMENTS` in a single query creates a Cartesian product between the employees and courses within each department. If a department has $M$ employees and $N$ courses, the direct `JOIN` operation produces $M \times N$ rows. As a result:
1. `COUNT(employee_id)` multiplies each employee $N$ times.
2. `SUM(salary)` duplicates employee salaries $N$ times.
3. `COUNT(course_id)` multiplies each course $M$ times.

To avoid this cross-product fan-out error, we use a `LEFT JOIN` for `EMPLOYEES` grouped by department, while fetching the course count independently using an isolated **correlated subquery**: `(SELECT COUNT(*) FROM courses c WHERE c.department = d.department_name)`.

---

### 2.2 Task E2 vs Task G1 Comparison: PL/SQL Procedural vs Plain SQL Set-Based Approach

| Metric / Aspect | Task E2 (PL/SQL WHILE Loop with Cursor) | Task G1 (Plain SQL Aggregations & `KEEP` Clause) |
| :--- | :--- | :--- |
| **Execution Paradigm** | Row-by-Row Procedural Processing | Declarative Set-Based Engine |
| **Performance** | Slower due to context switches between PL/SQL and SQL engine per row | Highly optimized by Oracle Query Optimizer |
| **Code Length** | ~40 lines of PL/SQL block code | Single 10-line SQL statement |
| **Flexibility** | Highly custom (custom formatted outputs, complex conditional logging) | Limited to standard SQL output formatting |

**Conclusion & Recommendation:**  
In production database environments, **Task G1 (Plain SQL)** is preferred for analytics and reporting because the Oracle SQL engine processes set operations in memory at speed, utilizing indexes and parallel query execution. PL/SQL loops (Task E2) should be reserved for complex business logic, row-by-row data modifications, or orchestrating procedural workflows.

---

## 3. Lessons Learned & Challenges Faced

### Lessons Learned:
1. **Anchored Types (`%TYPE` / `%ROWTYPE`)**: Using `%ROWTYPE` greatly simplified data retrieval for complete records (e.g., Tom Engineer in Task F1 and Amy in Task B3), eliminating manual column declaration errors.
2. **`BOOLEAN` Handling in `DBMS_OUTPUT`**: Learned that `DBMS_OUTPUT.PUT_LINE` cannot directly print `BOOLEAN` types; explicit conversion using `CASE WHEN v_bool THEN 'TRUE' ELSE 'FALSE' END` is required.
3. **Oracle `KEEP (DENSE_RANK LAST/FIRST)`**: Mastered the SQL `KEEP` clause to retrieve non-aggregate column attributes (e.g., employee name) associated with aggregate maximum values (`MAX(salary)`).
4. **Explicit Cursors**: Differentiated between explicit cursor loops (`OPEN`, `FETCH`, `CLOSE`) and cursor `FOR` loops for efficient memory management.

### Challenges Faced:
1. **Division by Zero Protection**: Ensured average calculations (e.g., average salary or tuition per credit) handle edge cases safely.
2. **Column Naming Conflicts**: In Task F1, carefully differentiated cursor loop variable names from table column names to avoid PL/SQL variable scope ambiguity.

---

## 4. Project Directory & Deliverables

All required submission deliverables reside in the single dedicated `Assignment2` folder:

* [`26897_Ineza_Daniella_assignment2.sql`](file:///c:/Users/HP/Desktop/Assignment1/Assignment2/26897_Ineza_Daniella_assignment2.sql): Executable SQL & PL/SQL script with task header comments.
* [`26897_Ineza_Daniella_assignment2.pdf`](file:///c:/Users/HP/Desktop/Assignment1/Assignment2/26897_Ineza_Daniella_assignment2.pdf): Compiled PDF report with code, output text, and all 16 SQL Developer GUI execution screenshots embedded.
* [`README.md`](file:///c:/Users/HP/Desktop/Assignment1/Assignment2/README.md): Project overview, technical explanations, lessons learned, and verification status.

---

## 5. Verification & Output Confirmation

All code blocks in [`26897_Ineza_Daniella_assignment2.sql`](file:///c:/Users/HP/Desktop/Assignment1/Assignment2/26897_Ineza_Daniella_assignment2.sql) compile and execute cleanly without errors in Oracle SQL Developer when executed with `SET SERVEROUTPUT ON`.
