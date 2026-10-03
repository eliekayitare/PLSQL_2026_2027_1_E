# INSY 8311 Database Development with PL/SQL
## Assignment 1: SQL Mastery

**Student:** Linda Rabia (29731)  
**Branch:** `29731_linda_rabia_assignment1`  
**Script:** `29731_linda_rabia_assignment1.sql`  
**Database:** Oracle 21c XE  
**PDB / Schema:** `linda` / `lecturer`  
**Tool:** Oracle SQL Developer  
**Date:** October 2026


## 1. Introduction

This repository contains my submission for Assignment 1 (SQL Mastery) of the course INSY 8311 Database Development with PL/SQL. The goal of this assignment was to demonstrate solid command of core SQL querying, joining, aggregating, filtering and manipulating relational data before moving on to PL/SQL programming.

The submission is a single SQL script, `29731_linda_rabia_assignment1.sql`, which contains every query required across Sections A to F of the assignment. Each query is preceded by a short comment explaining what the query does, which technique it uses (for example, `GROUP BY`, `LEFT JOIN`, or a correlated subquery), and why that technique was chosen. All queries were written and tested by me in my own environment before being committed.

This README serves two purposes. First, it explains how someone else can recreate my environment and run my script from scratch. Second, it documents what I observed while testing each section, so the marker can confirm that the queries actually execute and produce sensible results against the sample dataset.


## 2. What this script contains

The SQL script is organised into six clearly labelled sections, following the structure of the assignment brief.

- **Section A. Filtering, sorting, and expressions.** This section uses `WHERE`, `ORDER BY`, `CASE`, `LIKE` and Oracle date literals. It covers questions A1 to A4, which ask for filtered student lists, courses meeting specific criteria, a CASE based classification of students by GPA and a date range filter on enrollment.

- **Section B. Group functions and aggregation.** This section uses `GROUP BY`, `HAVING`, `AVG`, `COUNT`, `MAX`, and `MIN`. It covers questions B1 to B5, which ask for per department salary statistics, per course enrollment counts (including courses with zero enrollments) a `HAVING` filter on enrollment counts, per student score averages and a single row summary of highest, lowest and average GPA.

- **Section C Joins.** This section uses inner joins, left joins, self-joins, and anti-joins. It covers questions C1 to C5, which ask for enrollment details joined across three tables, courses joined with department budgets, an employee self-join showing managers, an anti-join to find students with no enrollments, and a department summary joining managers and employee counts.

- **Section D. Subqueries.** This section uses `IN`, `NOT IN`, and correlated subqueries. It covers questions D1 to D4, which ask for students enrolled in a specific course (via `IN`), courses above the overall average score (via a correlated subquery), the highest paid employee per department (via another correlated subquery), and courses with no enrollments (via `NOT IN`).

- **Section E. DDL and DML.** This section uses `ALTER TABLE`, `UPDATE`, `DELETE` and `CREATE VIEW`. It covers questions E1 to E4, which ask for adding a foreign-key column to `STUDENTS`, raising Engineering salaries by 5%, deleting a specific set of enrollments and creating an `honor_roll` view.

- **Section F. Bonus.** This section uses the analytic function `RANK() OVER (PARTITION BY ...)`. It covers question F1, which asks for a ranking of students by GPA within each enrollment cohort.

The script uses five tables `STUDENTS`, `COURSES`, `ENROLLMENTS`, `EMPLOYEES`, and `DEPARTMENTS`. These tables are already present in the `lecturer` schema and are populated with the sample data described in the assignment brief: 50 students, 15 courses, about 90 enrollments, 40 employees, and 6 departments.

---

## 3. Prerequisites

Before running the script, make sure the following are in place.

First, you need Oracle Database 21c XE installed and running, with the pluggable database `linda` open in read write mode. If you are using a different PDB name, you will need to adjust the connection details in Section 4 accordingly.

Second, you need Oracle SQL Developer installed. The screenshots and instructions in this report were produced with SQL Developer, though the script itself will also run in SQL*Plus or any other Oracle compatible client.

Third, you need a user/schema named `lecturer` that already contains the five tables listed above, populated with the sample data. If you are setting up the environment from scratch, follow the instructor's configuration guide to create the user, grant the necessary privileges and load the data.

Finally, if you plan to clone the repository rather than just download the SQL file, you need Git installed on your machine.


## 4. Steps to run the queries

### Step 1. Get the script

The easiest way to obtain the script is to clone the class repository and switch to my assignment branch. In a terminal run:

```bash
git clone <repository-url>
cd <repository-folder>
git checkout 29731_linda_rabia_assignment1
```

If you do not want to clone the whole repository, you can also just download the single file `29731_linda_rabia_assignment1.sql` from the branch page on GitHub.

### Step 2. Open SQL Developer and create a connection

Open Oracle SQL Developer. In the Connections panel on the left, click the green plus (+) icon to create a new connection. Fill in the fields as follows:

- **Name:** `Linda PDB - Lecturer` (or any name you prefer)
- **Username:** `lecturer`
- **Password:** the password for the `lecturer` schema
- **Hostname:** `localhost`
- **Port:** `1521`
- **Service name:** `linda`

Note that it is important to use the **Service name** `linda` rather than a SID. The `lecturer` user only exists inside the pluggable database `linda`, so using a SID such as `XE` would connect you to the root container, where this user does not exist.

Click **Test** to verify the connection. When the status shows Success, click **Connect**.

### Step 3. Open the script

In SQL Developer, go to **File to Open** and select `29731_linda_rabia_assignment1.sql`. When asked which connection to use, choose **Linda PDB Lecturer**. The connection name should appear in the top right corner of the worksheet, confirming that queries will run against the correct database.

### Step 4. Run the queries

You can run the script in two ways.

The first option is to run **one query at a time**. Highlight a single query, or place the cursor anywhere inside it, and press **Ctrl + Enter**. The results appear in the **Query Result** tab below the worksheet. This is the recommended way when you are learning the script, because you can read the output of each query before moving to the next one.

The second option is to run the **whole script at once** by pressing **F5** (Run Script). The output of every statement appears in the **Script Output** tab. This is faster but harder to follow if you want to inspect each result individually.

Whichever approach you take, run the sections **in order, A through F**. This matters because Section E changes both the data (E2, E3) and the structure of the `STUDENTS` table (E1), and Section F depends on the data being in its original state for the ranking to make sense.

### Step 5. Make the changes permanent

Sections E1, E2, and E3 modify the database. After running them, save the changes by executing:

```sql
COMMIT;
```

If you want to undo the E2 and E3 data changes while testing for example, so you can re-run Section E from a clean state use:

```sql
ROLLBACK;
```

Note that the `ALTER TABLE` statements in E1 and the `CREATE OR REPLACE VIEW` in E4 are DDL statements and are committed automatically; a `ROLLBACK` will not undo them.


## 5. Important notes before running Section E

Section E is **not safely repeatable**. If you run it more than once against the same database, several things will go wrong.

- **E1** adds the `advisor_id` column and the `fk_students_advisor` foreign key to `STUDENTS`. If you run it a second time, it fails with an Oracle error because the column and constraint already exist. To run it again, you would first need to drop them manually.

- **E2** raises every Engineering salary by 5%. If you run it a second time, it applies another 5% on top of the already-raised salaries. The salaries compound, so a third run would raise them by yet another 5%. The only way to undo this is to restore the original salary values from a backup of the data.

- **E3** first shows the matching enrollments with a `SELECT`, and then deletes them. If you run it a second time, the `SELECT` returns 0 rows and the `DELETE` deletes 0 rows, because the rows have already been removed.

- **E4** creates the `honor_roll` view. This one is safe to run repeatedly because it uses `CREATE OR REPLACE VIEW`, which overwrites any existing definition.

Because E2 and E3 change the underlying data, the results of any query that reads from `EMPLOYEES` or `ENROLLMENTS` can differ depending on whether you run it before or after Section E. The row counts listed in Section 8 of this README are the ones I observed when running the script in the natural order A to F. If your results differ slightly, it likely means Section E was run more than once.


## 6. Columns returned by each query

A key requirement of this assignment is that each query returns **only the columns the task asks for**, not the whole row. Below is the exact shape of the output for each question, using the aliases I chose in the script.

For **Section A**:

- **A1** returns `FIRST_NAME`, `LAST_NAME`, `EMAIL`.
- **A2** returns `COURSE_NAME`, `COURSE_CODE`, `INSTRUCTOR`.
- **A3** returns `STUDENT_NAME` (the concatenated first and last name) and `STANDING`.
- **A4** returns `STUDENT_NAME` and `ENROLLMENT_DATE`.

For **Section B**:

- **B1** returns `DEPARTMENT` and `AVG_SALARY`.
- **B2** returns `COURSE_NAME` and `ENROLLMENT_COUNT`.
- **B3** returns `COURSE_NAME` and `ENROLLMENT_COUNT`.
- **B4** returns `STUDENT_NAME` and `AVG_SCORE`.
- **B5** returns three columns: `HIGHEST_GPA`, `LOWEST_GPA`, and `AVERAGE_GPA`, all in a single row.

For **Section C**:

- **C1** returns `STUDENT_NAME`, `COURSE_NAME`, and `GRADE`.
- **C2** returns `COURSE_NAME`, `DEPARTMENT`, and `BUDGET`.
- **C3** returns `EMPLOYEE_NAME` and `MANAGER_NAME`.
- **C4** returns `STUDENT_ID` and `STUDENT_NAME`.
- **C5** returns `DEPARTMENT_NAME`, `MANAGER_NAME`, and `EMPLOYEE_COUNT`.

For **Section D**:

- **D1** returns a single column, `STUDENT_NAME`.
- **D2** returns `COURSE_NAME` and `COURSE_AVG_SCORE`.
- **D3** returns `EMPLOYEE_NAME`, `DEPARTMENT`, and `SALARY`.
- **D4** returns a single column, `COURSE_NAME`.

For **Section F**:

- **F1** returns `STUDENT_NAME`, `ENROLLMENT_DATE`, `GPA`, and `GPA_RANK`.


## 7. Detailed testing process and observations

In this section I describe exactly how I tested each query and what I observed. I ran every query individually in SQL Developer against the `linda` PDB as the `lecturer` user, and I inspected both the row counts and the actual values returned before committing.

### 7.1 Section A. Filtering, sorting, and expressions

**A1.** I filtered `STUDENTS` on `gpa >= 3.5` and ordered the results by GPA descending. The query returned 25 rows, which is roughly half of the 50 students in the table. I verified the ordering by scrolling through the results the top rows had GPAs close to 3.9 and the bottom rows were around 3.5, confirming that `ORDER BY gpa DESC` was working correctly.

**A2.** I filtered `COURSES` on two conditions: `department = 'Computer Science'` and `credits = 4`. The query returned 5 rows, all with course codes in the CS series (CS201, CS301, CS401, CS404, CS501). This confirmed that the AND combination of both filters was working.

**A3.** I used a `CASE` expression to classify every student into Honors, Good, or Probation based on GPA thresholds. The query returned all 50 students, which is what I expected since it has no `WHERE` clause. I spotted students in all three categories while scrolling the output, which confirms that the CASE logic is correct.

**A4.** I filtered on `email LIKE '%@email.com'` and `enrollment_date >= DATE '2024-01-01'`. The query returned 25 rows, all with an `@email.com` address and an enrollment date in September 2024. This confirmed that the `LIKE` pattern and the date literal were both working.

### 7.2 Section B. Group functions and aggregation

**B1.** I grouped `EMPLOYEES` by `department` and computed `ROUND(AVG(salary), 2)`. The query returned 6 rows, one per department. The departments were ordered from highest average salary (Mathematics) to lowest (Business). This confirmed that `GROUP BY` and `ORDER BY` on an aggregate alias both work as expected.

**B2.** I used a `LEFT JOIN` between `COURSES` and `ENROLLMENTS` and counted `e.enrollment_id`. The query returned 15 rows, one per course, including the ones with zero enrollments. This is important because an inner join would have hidden those courses — the `LEFT JOIN` keeps them with a count of 0.

**B3.** I used `GROUP BY` and `HAVING COUNT(...) > 5` to filter courses by enrollment count. The query returned 5 courses. The top course, "Introduction to Programming", had 10 enrollments. This confirmed that `HAVING` filters after aggregation, as expected.

**B4.** I joined `STUDENTS` and `ENROLLMENTS`, computed `ROUND(AVG(e.score), 1)`, and used `HAVING COUNT(e.score) > 0` to exclude students whose scores were all NULL. The query returned 50 rows, one per student who had at least one score.

**B5.** I ran a single-row query with `MAX(gpa)`, `MIN(gpa)`, and `ROUND(AVG(gpa), 2)`. The output was a single row with three columns: 3.9, 2.7, and 3.39. This matches the natural range of the sample GPA data.

### 7.3 Section C. Joins

**C1.** I inner-joined `ENROLLMENTS`, `STUDENTS`, and `COURSES`, and selected the student's full name, course name, and grade. The query returned 75 rows. This is more than the ~90 enrollments in the assignment brief because some enrollments have NULL grades (drop/adds), and the inner join still matches those rows.

**C2.** I used a `LEFT JOIN` between `COURSES` and `DEPARTMENTS`, matching on `courses.department = departments.department_name`. The query returned 15 rows one per course. Some rows had a matching budget, and others were NULL where no department matched. This confirmed that the `LEFT JOIN` correctly includes unmatched courses.

**C3.** I self-joined `EMPLOYEES` (aliased as `e` for the employee and `m` for the manager) and used `NVL(...)` to replace NULL manager names with 'No Manager'. The query returned 40 rows. The top level manager had 'No Manager' shown, which confirms the `NVL` worked.

**C4.** I used a `LEFT JOIN` from `STUDENTS` to `ENROLLMENTS` and filtered on `e.enrollment_id IS NULL`. The query returned 0 rows, which means every student in the sample data is enrolled in at least one course. The query is logically correct it simply returns empty because there are no orphan students in this particular dataset.

**C5.** I joined `DEPARTMENTS` with `EMPLOYEES` (for the manager name) and used a correlated subquery to count employees per department. The query returned 6 rows, one per department, with the manager's name and the employee count. This combined several techniques in one query.

### 7.4 Section D. Subqueries

**D1.** I used `WHERE student_id IN (subquery)` to find students enrolled in course code 'CS202'. The query returned 10 students. The subquery itself was a join between `ENROLLMENTS` and `COURSES` to convert the course code into a `course_id`, but the outer query used no join — exactly what the question asked for.

**D2.** I used a correlated subquery that computes the average score per course, and compared it against the overall average score. The query returned 9 courses. Courses like "Machine Learning" (93.75 average) and "English Composition" (93) were clearly above the overall average, while "Calculus I" (88.88) and "Linear Algebra" (85.38) were just above.

**D3.** I used another correlated subquery that computes `MAX(salary)` per department, and kept only employees whose salary equals that maximum. The query returned 6 employees — one per department. This is a classic pattern for "top earner per group".

**D4.** I used `WHERE course_id NOT IN (subquery)` to find courses with no enrollments. The query returned 0 rows, which means every course in the sample data has at least one enrollment. As with C4, the logic is correct — the dataset just has no gaps.

### 7.5 Section E. DDL and DML

**E1.** I ran two `ALTER TABLE` statements: one to add the `advisor_id` column, and one to add the foreign key constraint `fk_students_advisor`. Both returned `Table STUDENTS altered.` I confirmed the change by running `DESC students` and seeing the new column in the output.

**E2.** I ran an `UPDATE` that set `salary = salary * 1.05` for every employee in the Engineering department. The output was `6 rows updated.` This matches the number of Engineering employees in the sample data.

**E3.** I first ran a `SELECT` to confirm which rows would be affected, and it returned 5 rows. Then I ran the matching `DELETE`, and it returned `5 rows deleted.` The two queries used the exact same `WHERE` clause (`status = 'Active' AND grade = 'C' AND score < 73`), so I am confident that exactly the rows shown in the SELECT were removed.

**E4.** I created the `honor_roll` view with `CREATE OR REPLACE VIEW`, then ran `SELECT * FROM honor_roll`. The view returned 17 rows, all with a GPA of 3.7 or higher, ordered from highest GPA down. This confirmed both that the view was created and that its `WHERE` and `ORDER BY` clauses work.

### 7.6 Section F. Bonus

**F1.** I used `RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC)` to rank students by GPA within each enrollment cohort. The query returned 50 rows — every student in the table. Because most students enrolled on 01-SEP-2024 and 01-SEP-2023, the ranks were spread across two main cohorts. Ties shared the same rank, which is the expected behaviour of `RANK()`.


## 8. Expected results (sanity check)

Below are the row counts and outputs I observed when running the script in order against the provided data. Rows marked *before E* were measured before the E3 delete modified the `ENROLLMENTS` table.

- **A1:** 25 rows.
- **A2:** 5 rows.
- **A3:** 50 rows.
- **A4:** 25 rows.
- **B1:** 6 departments.
- **B2:** 15 courses (before E).
- **B3:** 5 courses (before E).
- **B4:** 50 students (before E).
- **B5:** one row containing Highest GPA 3.9, lowest 2.7, and average 3.39.
- **C1:** 75 rows (before E).
- **C2:** 15 rows.
- **C3:** 40 rows.
- **C4:** 0 rows.
- **C5:** one row per department, so 6 rows total.
- **D1:** 10 students.
- **D2:** 9 courses (before E).
- **D3:** 6 employees.
- **D4:** 0 rows.
- **E1:** `Table STUDENTS altered.` returned twice, once per ALTER statement.
- **E2:** `6 rows updated.`
- **E3:** `5 rows deleted.`
- **E4:** `honor_roll` view returns 17 rows.
- **F1:** 50 rows with a `gpa_rank` per enrollment date.

**Note on C4 and D4 returning 0 rows.** Both queries are logically correct. They return empty simply because the provided dataset has no orphan students or courses every student is enrolled in at least one course, and every course has at least one enrollment. The `LEFT JOIN ... IS NULL` and `NOT IN (subquery)` patterns would return rows if such gaps existed. I chose to keep these queries as they are because the assignment specifically asked for these patterns, and the logic is what is being assessed.


## 9. Troubleshooting

Here are the most likely problems you might hit when running this script, together with the cause and the fix.

- **`ORA-00942: table or view does not exist`** You are connected to the wrong schema or the wrong pluggable database. Check that your SQL Developer connection is set to the `lecturer` user and that the Service Name is `linda`, not `XE` or anything else.

- **Cannot connect at all (`ORA-12514` or a listener error)** Either the database instance is not running, or the listener is not running, or the service name is wrong. On Windows, open a Command Prompt and run `lsnrctl status` to check the listener. The service name must be exactly `linda`.

- **`ORA-01430` or `ORA-02275` on E1** These errors mean that the `advisor_id` column or the `fk_students_advisor` constraint already exists on `STUDENTS`. This happens if E1 has already been run. It is not an error in the script itself.

- **`ORA-00959: tablespace 'USERS' does not exist`** This can happen on a fresh PDB where the seed has not created a `USERS` tablespace. Fix it by first creating the tablespace (`CREATE TABLESPACE users DATAFILE '...' SIZE 100M AUTOEXTEND ON;`), then running `ALTER USER lecturer DEFAULT TABLESPACE users;` and `ALTER USER lecturer QUOTA UNLIMITED ON users;`.

- **Dates display as `01-SEP-24`** This is normal. Oracle's default date display format on XE is `DD-MON-RR`, and it does not affect the underlying data.

- **Section E results differ from the expected values above** This usually means E2 or E3 was run more than once, or the data was modified by another session. Restore the sample data from the installation script and run Section E exactly once.

- **The `honor_roll` view already exists** This is not a problem. The script uses `CREATE OR REPLACE VIEW`, which overwrites the existing definition cleanly.


## 10. Conclusion

Working through this assignment gave me solid practice with the set-based features of SQL that the course expects me to master before moving on to PL/SQL. I used filtering and sorting with `WHERE` and `ORDER BY`, derived columns with `CASE` and string concatenation, aggregate functions with `GROUP BY` and `HAVING`, inner and outer joins, self-joins, anti-joins, correlated and non-correlated subqueries, DDL statements like `ALTER TABLE` and `CREATE VIEW`, DML statements like `UPDATE` and `DELETE`, and finally an analytic function with `RANK() OVER (PARTITION BY ...)`.

The most valuable lesson was how important it is to test each query individually before combining everything into one script. Several queries especially the ones using `HAVING`, `LEFT JOIN`, and correlated subqueries initially returned results that looked wrong until I traced the logic and realised that the dataset itself had no orphan rows. Documenting these quirks in this README forced me to be precise about what each query is actually doing and why.


## 11. Repository layout

The `Assignment1` folder on the `29731_linda_rabia_assignment1` branch contains three files:

- `29731_linda_rabia_assignment1.sql` the full SQL script with all queries for Sections A to F.
- `README.md` this report.
- `29731_linda_rabia_assignment1.pdf` a PDF version of this report, produced for submission.


## 12. Author

Linda Rabia (29731), INSY 8311 Database Development with PL/SQL, Assignment 1.