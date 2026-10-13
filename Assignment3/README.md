# INSY 8311 — Assignment 3
## Cursors and Advanced Data Processing

### Group Members
- Isaro Rubagumya Roxane — 28762
- Kenia — 29079

### Overview
This assignment practices SQL queries and PL/SQL techniques, including numeric `FOR` loops, explicit cursors, parameterized cursors, reference cursors, cursor attributes, and cursor-based updates.

### Assignment Tasks

**A1 — Student Performance Query**

Retrieves students with graded enrollments, calculates their average and highest scores, filters students whose average score is at least 85, and ranks them by average score.

**A2 — Course Fill-Rate Analysis**

Processes course IDs 101 through 115, calculates enrollment and fill rates, classifies course demand, and counts courses in each demand category.

**B1 — Update Enrollment Status**

Updates the status of graded enrollments in Mathematics courses and displays SQL cursor attribute results. The block uses `ROLLBACK` to undo the test changes.

**B2 — Enrollment Deletion Checks**

Tests deletion of specified student-course enrollments and displays whether matching rows were found. Each test uses `ROLLBACK`.

**C1 — Student Cohort Cursor**

Uses an explicit cursor to list students enrolled on the specified date, ordered by GPA, and calculates the total students and average GPA.

**C2 — Top Five Employees**

Uses an explicit cursor to display the five highest-paid employees and demonstrate cursor status and row-count attributes.

**D1 — Parameterized Course Roster**

Uses a parameterized cursor to display student rosters and score summaries for selected courses.

**D2 — Department Salary Analysis**

Uses department and parameterized employee cursors to identify employees earning above their department's average salary.

**E1 — Student Reports with SYS_REFCURSOR**

Uses a reference cursor to display honours, probation, and new-intake reports, and handles an unknown report type.

**F1 — Score Adjustment**

Uses a cursor with `FOR UPDATE` and `WHERE CURRENT OF` to adjust qualifying scores and recalculate grades. Changes are rolled back after testing.

**G1 — Course Performance Report**

Uses explicit and parameterized cursors to report Computer Science course performance, score statistics, and students scoring below the course average.

### How to Run
1. Open Oracle SQL Developer.
2. Connect to the database using the correct course schema.
3. Open `28762_29079_assignment3.sql`.
4. Enable DBMS Output for the connection.
5. Execute and test each task individually.
6. Review the output and any error messages.
7. For tasks that use `ROLLBACK`, confirm that the test changes are undone.

### Testing and Results
Add the actual results and observations after testing each task in Oracle SQL Developer.

### Challenges and Lessons Learned
Complete this section based on the errors you encountered, how you corrected them, and what you learned while testing the assignment.