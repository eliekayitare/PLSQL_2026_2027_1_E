# INSY 8311 – Assignment 3: Cursors and Advanced Data Processing

**Students:** Ikaze Regis (ID: 28757) and Linda Rabia (ID: 29731)
**Date:** October 2026
**File:** 28757_29731_assignment3.sql

This script contains the solutions to Assignment 3 from Tasks A1 to G1. It covers SQL recap, implicit cursors, explicit cursors, cursor attributes, cursor FOR loops, parameterized cursors, cursor variables (SYS_REFCURSOR), FOR UPDATE / WHERE CURRENT OF and a combined report.


## 1. Requirements

- **Oracle SQL Developer**.
- A database user that owns the following tables:
  - STUDENTS
  - COURSES
  - ENROLLMENTS
  - EMPLOYEES
  - DEPARTMENTS
- Permission to run SELECT, UPDATE and DELETE on those tables.

## 2. Setup

1. Open **Oracle SQL Developer**.
2. In the **Connections** panel, select (or create) your connection, for example `regis`.
3. Connect and expand **Tables** to confirm the five tables above are visible and contain data.
4. Open the script: **File → Open…** and choose `28757_29731_assignment3.sql`.
5. Make sure the worksheet is attached to the correct connection (shown at the top right of the worksheet).

## 3. Turn on output

due to that most tasks print results with `DBMS_OUTPUT`. Enable it before running any PL/SQL block:

- Run `set serveroutput on;` 

## 4. How to run the script

The file holds 11 separate tasks. **Run them one by one**. This keeps each result readable and lets you take a clean screenshot.

For each task:

1. Click inside the worksheet and **highlight the whole task**, from its -- TASK ... comment banner down to the closing / (or the closing ; for Task A1).
2. click the **Run Script** button.
3. Read the result in the **Script Output** panel. Task A1 is a plain query, so its result appears in the **Query Result** panel.
4. Repeat for the next task.

> The / on its own line marks the end of a PL/SQL block. Always include it when highlighting.


## 5. Task guide

| Task | Topic | What to do | Expected result |
|------|-------|------------|-----------------|
| **A1** | SQL recap with RANK() | Run as a normal query | Students with an average score of 85 or above, ranked by average (28 rows in our data) |
| **A2** | PL/SQL basics, numeric FOR loop | Run the block | One line per course (101 to 115) plus Low, Moderate and High demand totals |
| **B1** | SQL%FOUND, SQL%ROWCOUNT | Run the block | Number of Mathematics enrollments marked Completed, then "Changes rolled back" |
| **B2** | SQL%NOTFOUND | **Run twice** (see below) | Run 1: "No enrollment found"; Run 2: "Enrollment removed" |
| **C1** | Explicit cursor, %ROWTYPE | Run the block | Numbered list of the 2024-09-01 cohort, ordered by GPA |
| **C2** | Cursor attributes | Run the block | %ISOPEN states, top 5 earners, %ROWCOUNT = 5 |
| **D1** | Parameterized cursor, course roster | Run the block | Roster for courses 101, 103 and 110 with totals and averages |
| **D2** | Staff above department average | Run the block | Employees above their department average, plus a grand total |
| **E1** | SYS_REFCURSOR | **Run four times** (see below) | Different report for each report type |
| **F1** | FOR UPDATE / WHERE CURRENT OF | Run the block | Old and new score and grade for curved students, then "Changes rolled back" |
| **G1** | Combined CS course report | Run the block | Report for each Computer Science course and an overall summary |

### Task B2: run it twice

Change the value of v_course_id near the top of the block and run it again:

1. **Run 1:** set v_course_id := 999; (no such enrollment exists, so the output is "No enrollment found").
2. **Run 2:** set v_course_id := 105; (the enrollment exists, so the output is "Enrollment removed").

The student ID stays at 1050 for both runs. The block ends with ROLLBACK, so nothing is deleted permanently.

### Task E1: run it four times

Change the value of v_report near the top of the block each time:

1. 'HONOURS' (GPA of 3.7 or above)
2. 'PROBATION' (GPA below 3.0)
3. 'NEW_INTAKE' (enrolled on or after 2024-09-01)
4. 'UNKNOWN' (prints "Unknown report type" and exits early)



