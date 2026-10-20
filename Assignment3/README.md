
# Assignment 3: Cursors and Advanced Data Processing.
* **Student1 Name:** Jean D'Amour NDAGIJIMANA
* **Student ID:** 20251SEN017

* **Student2 Name:** Patrick NIYONKURU
* **Student ID:** 20251SEN018

* **Course:** DATABASE DEVELOPMENT WITH PL/SQL
* **Course code:** INSY8311

---

## 1. Section A: Recap of Previous Chapters

## 1.1.A1: SQL Academic Honor Roll (Plain SQL)
* **PURPOSE:** Plain SQL query (no PL/SQL) identifying students with graded enrollments who maintain an average score >= 85.0.
* **TECHNIQUE:** Standard JOIN, GROUP BY, aggregate functions (COUNT, ROUND(AVG(), 1), MAX), filtering via HAVING, and window ranking with RANK() OVER (ORDER BY AVG(score) DESC).

## 1.2.A2: Course Demand Analysis via Numeric Loop (PL/SQL Fundamentals)
* **PURPOSE:**Iterate course IDs 101 to 115 using a numeric FOR loop and SELECT INTO (no cursors).
* **TECHNIQUE:**Calculates fill rate (enrolled / max_students) * 100, assigns demand labels (Low Demand, Moderate Demand, High Demand) via CASE, and tracks category totals using IF counters.

---

## 2.Section B: Implicit Cursors

## 2.1.B1: Departmental Enrollment Update (SQL%ROWCOUNT & SQL%FOUND)
* **PURPOSE:** Update enrollment status to 'Completed' for all graded Mathematics courses via a subquery.
* **TECHNIQUE:** Uses implicit attributes SQL%FOUND and SQL%ROWCOUNT immediately after an UPDATE statement. Mandates a trailing ROLLBACK.

## 2.2.B2: Targeted Enrollment Removal (SQL%NOTFOUND)
* **PURPOSE:** Remove a specific enrollment given a student ID and course ID.
* **TECHNIQUE:**  Uses SQL%NOTFOUND to report missing records. Tested twice (Student 1050/Course 999; Student 1050/Course 105). Mandates ROLLBACK per run.

---

## 3. Section C: Explicit Cursors and Cursor Attributes

##3.1.C1:Cohort Roster Processing (OPEN-FETCH-CLOSE)
* **PURPOSE:** Generate a numbered roster and cohort statistics for students enrolled on DATE '2024-09-01'.
* **TECHNIQUE:**  Explicit cursor lifecycle (DECLARE, OPEN, FETCH, CLOSE) using %ROWTYPE. Calculates student count and average GPA manually inside the loop without AVG().

##3.2.C2:Top Earners & State Monitoring (%ISOPEN & %ROWCOUNT)
* **PURPOSE:** Fetch and display the top 5 highest-earning employees.
* **TECHNIQUE:**  Explicit cursor ordered by salary descending. Checks %ISOPEN before opening, inside execution, and after closing. Uses %ROWCOUNT for row numbering and loop termination (EXIT WHEN c_emp%ROWCOUNT = 5 OR c_emp%NOTFOUND).

---

## 4. Section D: Cursor FOR Loops and Cursors with Parameters

## 4.1.D1: Parameterized Course Rosters (Cursor FOR Loop)
* **PURPOSE:** Generate rosters for courses 101, 103, and 110.
* **TECHNIQUE:** Parameterized cursor (p_course_id NUMBER) driven by a cursor FOR loop. Handles ungraded students (score IS NULL displayed as 'Not graded'), calculates class averages, and handles empty rosters gracefully.

## 4.2.D2: Staff Above Department Average (Nested Cursors)
* **PURPOSE:** Find employees earning above their specific department's average salary.
* **TECHNIQUE:** Outer cursor FOR loop over DEPARTMENTS. Inner parameterized cursor (p_department, p_min_salary) fetching employees earning above p_min_salary. Displays individual salary variance above average and running total count across all departments.
---

## 5.Section E: Cursor Variables

## 5.1.E1: Multi-Report Generation (SYS_REFCURSOR)
* **PURPOSE:** Dynamic report generation driven by a selector variable v_report.
* **TECHNIQUE:** SYS_REFCURSOR opened conditionally for three distinct queries (HONOURS, PROBATION, NEW_INTAKE). Processed using one common FETCH loop and reports total rows via %ROWCOUNT. Validated across 4 test cases (including an unknown report type).
---

## 6.Section F: FOR UPDATE and WHERE CURRENT OF

## 6.1.F1: Selective Score Adjustment & Regrading
* **PURPOSE:** Apply a 3-point curve (capped at 100) to graded scores < 80 in course 101 and recompute letter grades.
* **TECHNIQUE:** Explicit cursor declared with FOR UPDATE OF score, grade. Performs positioned updates via UPDATE ... WHERE CURRENT OF. Requires ROLLBACK at completion. 
---

## 7.Section G: Combined Challenge

## 7.1.G1:Computer Science Department Master Performance Report
* **PURPOSE:** Comprehensive departmental audit for all Computer Science courses.
* **TECHNIQUE:** Explicit outer cursor (OPEN/FETCH/CLOSE) over CS courses. Inner parameterized cursor FOR loop over course enrollments. Classifies course performance (Strong, Satisfactory, Needs Attention, No results yet) using CASE. Lists students below course average and prints an overall summary block.

## 8. Testing

* **Ensure the database contains the required baseline counts (50 students, 15 courses, 75 enrollments, 40 employees, 6 departments).
* **Execute tasks in sequential order or individually.
* **Confirm that data modification tasks (B1, B2, F1) display "Changes rolled back" in DBMS_OUTPUT.
* **Re-run query SELECT COUNT(*) FROM enrollments; after running B1, B2, and F1 to verify that the row count remains exactly 75.

```