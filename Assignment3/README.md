# INSY 8311 – Database Development with PL/SQL
## Assignment 3: Cursors and Advanced Data Processing (Group Assignment)

**Student 1:** Ineza Daniella (ID: 26897)  
**Student 2:** Joyeuse Umutoniwase (ID: 28817)  
**Course:** INSY 8311 – Database Development with PL/SQL  
**Faculty:** Faculty of Information Technology, Adventist University of Central Africa (AUCA)  
**Dedicated Branch:** `26897_28817_assignment3`  
**Database Schema:** Oracle Database 21c XE – PDB: `XEPDB1`, User/Schema: `LECTURER`  
**Submission Date:** Sunday, 18th October 2026  

---

## 1. Executive Summary & Approach

This assignment explores advanced row-by-row data processing in Oracle PL/SQL, contrasting single-row `SELECT INTO` techniques with implicit cursors, explicit cursors (`DECLARE`, `OPEN`, `FETCH`, `CLOSE`), record binding (`%ROWTYPE`), cursor attributes (`%FOUND`, `%NOTFOUND`, `%ROWCOUNT`, `%ISOPEN`), cursor `FOR` loops, parameterized cursors, dynamic cursor variables (`SYS_REFCURSOR`), and pessimistic locking with positioned updates (`FOR UPDATE OF ... WHERE CURRENT OF`).

All queries and PL/SQL blocks were authored, tested, and verified against the canonical `LECTURER` schema in Oracle Database 21c XE consisting of:
* **`STUDENTS`** (50 records)
* **`COURSES`** (15 records)
* **`ENROLLMENTS`** (75 records)
* **`EMPLOYEES`** (40 records)
* **`DEPARTMENTS`** (6 records)

---

## 2. Technical Explanations & Assigned Analytical Questions

### 2.1 Task A1: Student Ranking & Result Cardinality
* **Query Objective:** Plain SQL query identifying all students with at least one graded enrollment (`score IS NOT NULL`), calculating their graded course count, rounded average score (`ROUND(AVG(e.score), 1)`), highest score, filtering for students whose average is 85 or above (`HAVING AVG(e.score) >= 85`), and ranking them using the analytic window function `RANK() OVER (ORDER BY AVG(e.score) DESC)`.
* **Students Returned:** Exactly **28 students** satisfy the criteria.
* **Top Performers:** Opal Turner (Rank 1, Avg: 95.0), Chloe Lopez (Rank 2, Avg: 94.5), and Emma Davis (Rank 3, Avg: 94.2).

### 2.2 Task A2: Procedural Numeric FOR Loop vs. Cursors (N+1 Query Analysis)
* **Question:** *Explain in two or three sentences why this approach runs one query per course, and which cursor from this assignment would do the same work more efficiently.*
* **Explanation:**  
  The numeric `FOR` loop iterates over a discrete range of integer IDs (`101 .. 115`) and issues an independent `SELECT INTO` query on every iteration. This forces 15 separate database context switches between the procedural PL/SQL runtime engine and the SQL relational query engine (the classic $N+1$ query overhead).  
  A single **cursor FOR loop** (such as demonstrated in Section D) or an explicit cursor that joins `COURSES` and `ENROLLMENTS` in one set-based pass would execute the SQL query exactly once, batch-fetching all 15 course summaries directly into PL/SQL memory without repetitive context switching.
* **Demand Distribution:**
  * **Low Demand (< 20%):** 11 courses
  * **Moderate Demand (20% – 49.9%):** 4 courses (CS101, CS201, CS202, CS301)
  * **High Demand (>= 50%):** 0 courses

### 2.3 Task B1 & B2: Implicit Cursors & Transaction Mechanics
* **Why does `SQL%ISOPEN` always return `FALSE`?**  
  Implicit cursors are fully lifecycle-managed by the Oracle SQL execution engine. Whenever an SQL DML statement (`INSERT`, `UPDATE`, `DELETE`) or a `SELECT INTO` statement is encountered, Oracle automatically opens the implicit cursor, parses and executes the statement, and immediately closes the cursor before transferring control back to the PL/SQL engine. Because the cursor is already closed by the time the subsequent PL/SQL instruction executes, `SQL%ISOPEN` evaluated on an implicit cursor will always evaluate to `FALSE`.
* **Impact of `COMMIT` vs. `ROLLBACK`:**
  * In **Task B1**, 8 graded enrollment records belonging to Mathematics courses were updated to `'Completed'`. If `COMMIT` were issued instead of `ROLLBACK`, these status updates would be permanently written to the database redo logs and datafiles, altering the baseline data. `ROLLBACK` cleanly undid the modifications, ensuring subsequent tasks run against the uncorrupted schema.
  * In **Task B2 (Run 2)**, student `1050`'s enrollment in course `105` was deleted. `COMMIT` would have permanently excised this enrollment record from the database. `ROLLBACK` restored the deleted row.

### 2.4 Task C2: Cursor Attributes & `%ROWCOUNT` Semantics
* **Question:** *Why is `%ROWCOUNT` after the loop not the number of employees in the table?*
* **Explanation:**  
  In Oracle PL/SQL, `%ROWCOUNT` on an explicit cursor tracks the **cumulative number of rows fetched so far** from the cursor by the `FETCH` statements, *not* the total number of matching rows residing in the database table. Because the basic loop contained an early exit condition (`EXIT WHEN c_emp%ROWCOUNT = 5;`), exactly 5 rows were fetched into the PL/SQL private work area. Consequently, `c_emp%ROWCOUNT` evaluated to 5 immediately upon exiting the loop. To reflect the total table population (40 employees), the cursor would have had to continue fetching rows until `c_emp%NOTFOUND` evaluated to `TRUE`.

### 2.5 Task F1: Concurrency Control with `FOR UPDATE` and `WHERE CURRENT OF`
* **What does `FOR UPDATE` protect against?**  
  `FOR UPDATE` applies exclusive row-level locks on all candidate rows identified by the query as soon as the cursor is opened. This prevents lost updates, dirty reads, and race conditions resulting from concurrent sessions attempting to modify or delete the same enrollment rows while the PL/SQL program reads the current score, calculates the 3-point curve, and assigns the updated letter grade.
* **When are row locks released?**  
  Row locks acquired by `FOR UPDATE` are held until the end of the transaction. They are released **only when an explicit `COMMIT` or `ROLLBACK` is issued**. Closing the cursor (`CLOSE cursor_name`) does *not* release the locks.
* **Positioned Updates (`WHERE CURRENT OF`):**  
  `WHERE CURRENT OF c_curve` eliminates the need to restate the primary key in the `WHERE` clause (`WHERE enrollment_id = ...`). The Oracle database engine uses the internal `ROWID` pointer established by the cursor's current row fetch, enabling maximum update efficiency and absolute row targeting.

### 2.6 Section G: Procedural Aggregation vs. SQL Engine Processing
* **Task G1** requires compiling a comprehensive performance report for all Computer Science courses while computing all metrics (counts, min, max, sum, and average) strictly procedurally inside the cursor loops without executing a separate SQL aggregate query.
* By caching student scores in an in-memory collection (`TYPE t_student_list IS TABLE OF ... INDEX BY PLS_INTEGER`), the block makes a single pass through the inner cursor, calculates the exact course average, and immediately iterates through the collection to flag the specific students scoring below that average.
* **Global Summary Results:**
  * **Courses Processed:** 10 courses
  * **Course with Highest Average:** `CS501 - Machine Learning` (Average Score: **93.75**)
  * **Total Below-Average Students Identified:** **26 students**

---

## 3. Step-by-Step Instructions to Run the Script

Follow these exact steps to execute and verify [`26897_28817_assignment3.sql`](26897_28817_assignment3.sql):

### Option A: Running via SQL*Plus (Command Line)
1. Open Windows Terminal, Command Prompt, or PowerShell.
2. Ensure Oracle Database XE service and listener are running:
   ```powershell
   Get-Service -Name "Oracle*"
   ```
3. Connect to the container database or pluggable database (`XEPDB1`) using `sqlplus`:
   ```bash
   sqlplus system/YourPassword@localhost:1521/XEPDB1
   ```
   *(Or connect as `sysdba` and switch container/schema:)*
   ```sql
   sqlplus / as sysdba
   ALTER SESSION SET CONTAINER = XEPDB1;
   ALTER SESSION SET CURRENT_SCHEMA = LECTURER;
   ```
4. Enable server output buffering:
   ```sql
   SET SERVEROUTPUT ON SIZE UNLIMITED;
   SET LINESIZE 200;
   SET PAGESIZE 100;
   ```
5. Execute the entire assignment script:
   ```sql
   @Assignment3/26897_28817_assignment3.sql
   ```
6. Alternatively, copy and paste any individual anonymous block into SQL*Plus followed by `/` to execute it independently.

### Option B: Running via Oracle SQL Developer (GUI)
1. Launch **Oracle SQL Developer**.
2. Connect using the saved connection for `LECTURER` on `XEPDB1` (Port 1521, Service Name `XEPDB1`).
3. Open the **DBMS Output** window:
   * Navigate to `View` -> `DBMS Output`.
   * Click the green **+** icon and select your `LECTURER` connection.
4. Open [`26897_28817_assignment3.sql`](26897_28817_assignment3.sql) (`File` -> `Open`).
5. Execute the entire file by pressing **F5** (Run Script) or execute individual blocks by highlighting them and pressing **Ctrl + Enter**.
6. View query tables in the Query Result tab and procedural text output in the DBMS Output tab.

---

## 4. Summary of Output Verification

| Task | Core Technique | Key Result / Metric | Status |
| :--- | :--- | :--- | :---: |
| **A1** | Plain SQL Analytic Window Function | Returned 28 students with average score >= 85; Rank 1: Opal Turner (95.0) | Verified |
| **A2** | Numeric `FOR` Loop & `SELECT INTO` | Low Demand: 11, Moderate Demand: 4, High Demand: 0 | Verified |
| **B1** | `SQL%ROWCOUNT` & `SQL%FOUND` | `8 enrollment(s) marked as Completed`; clean `ROLLBACK` | Verified |
| **B2** | `SQL%NOTFOUND` Evaluation | Run 1: Student not found; Run 2: Enrollment removed; clean `ROLLBACK` | Verified |
| **C1** | Explicit Cursor, `%ROWTYPE`, OPEN-FETCH-CLOSE | 12 students in 2024-09-01 cohort; Average GPA: **3.71** | Verified |
| **C2** | Cursor Lifecycle & `%ROWCOUNT` | %ISOPEN: FALSE -> TRUE -> FALSE; %ROWCOUNT after loop: 5 | Verified |
| **D1** | Parameterized Cursor `FOR` Loop | Courses 101, 103, 110 rosters generated; handled NULL scores | Verified |
| **D2** | Nested Parameterized Cursors | 22 staff earning above their department average; English department: No staff | Verified |
| **E1** | `SYS_REFCURSOR` Dynamic Reports | Honours: 17 rows, Probation: 8 rows, New Intake: 12 rows, Invalid: handled | Verified |
| **F1** | `FOR UPDATE` & `WHERE CURRENT OF` | 3 enrollments curved (+3 pts) with re-evaluated grades; clean `ROLLBACK` | Verified |
| **G1** | Procedural Aggregation & Master-Detail Report | 10 CS courses processed; Highest average: CS501 (93.75); 26 below-average students | Verified |

---

## 5. Lessons Learned & Challenges Faced

### Lessons Learned:
1. **Explicit vs. Implicit Cursor Resource Management:** Explicit cursors require disciplined closing, particularly in exception handlers (`IF cursor%ISOPEN THEN CLOSE cursor; END IF;`), to avoid leaking cursor handles in long-running enterprise database sessions.
2. **Cursor `FOR` Loop Efficiency:** The cursor `FOR` loop is the cleanest, most idiomatic PL/SQL construct for sequential reads, abstracting open, fetch, exit-condition evaluation, and close operations into a single structured block.
3. **Pessimistic Concurrency (`FOR UPDATE`):** Learned how database row locking serializes data modifications and protects against concurrent race conditions, and understood why row locks persist across cursor closure until an explicit transaction boundary (`COMMIT` or `ROLLBACK`) is reached.
4. **Dynamic Flexibility of `SYS_REFCURSOR`:** Mastered decoupling query definition from procedural fetch logic, allowing a single unified display loop to process disparate query structures with identical column signatures.
5. **Procedural In-Memory Aggregation:** In Task G1, demonstrated how in-memory PL/SQL associative arrays allow procedural calculations (averages, minimums, maximums) and subsequent comparative analysis (below-average student filtering) in a single unified execution flow without auxiliary SQL calls.

### Challenges Faced & Solutions:
1. **Scope and Cursor State in Exception Handlers:** When writing robust explicit cursor blocks, cursors must be verified with `%ISOPEN` before closing in the `WHEN OTHERS` block to prevent `ORA-01001: invalid cursor` errors if an exception occurs before the cursor is opened.
2. **Handling Null Values in Averages:** Ungraded enrollments (`score IS NULL`) in tasks D1 and G1 required careful conditional handling to ensure that counts and divisors for averages accounted only for graded students, preventing arithmetic skew or division-by-zero errors.
3. **Transaction Isolation During Testing:** Because tasks B1, B2, and F1 perform real DML modifications on the shared `LECTURER` schema, ensuring immediate `ROLLBACK` execution was critical to maintain an unaltered test baseline for all team members.

---

## 6. Deliverables & Repository Structure

The `Assignment3` directory contains the complete set of required submission artifacts:
* [`26897_28817_assignment3.sql`](26897_28817_assignment3.sql): Fully commented, standalone SQL and PL/SQL script containing solutions for all tasks from Section A to Section G.
* [`26897_28817_assignment3.pdf`](26897_28817_assignment3.pdf): Complete PDF report incorporating documentation, approaches, formatted code blocks, query outputs, execution screenshots, and conceptual analyses.
* [`README.md`](README.md): Project documentation, analytical answers, execution manual, and testing logs.
