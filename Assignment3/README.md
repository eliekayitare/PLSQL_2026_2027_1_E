# INSY 8311 — Assignment 3
## Cursors and Advanced Data Processing

### Group Members
- Isaro Rubagumya Roxane — 28762
- Umwali Keza Kenia - 29079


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
## Testing and Results

The assignment tasks were executed in Oracle SQL Developer. The following results were observed during testing.

- **A1:** The query returned 28 students whose average graded score was at least 85. Students were ranked by average score.
- **A2:** The block processed 15 courses. There were 10 low-demand courses, 5 moderate-demand courses, and no high-demand courses.
- **B1:** No enrollments matched the update conditions. The block reported zero updated rows and executed ROLLBACK.
- **B2:** The first deletion test found no matching enrollment. The second test deleted one matching row, then rolled back the change.
- **C1:** The cursor displayed 12 students enrolled on the specified date. The average GPA was 3.71.
- **C2:** The cursor displayed the five highest-paid employees. The cursor status changed from closed to open and back to closed.
- **D1:** The cursor displayed student rosters and score summaries for Database Systems, Computer Networks, and Cloud Computing.
- **D2:** The block listed 22 employees earning above their department's average salary.
- **E1:** The honours report returned 17 students, the probation report returned 8 students, and the new-intake report returned 12 students. The unknown report type was handled.
- **F1:** Three qualifying enrollment scores were increased by three points and their grades recalculated. ROLLBACK undid the test changes.
- **G1:** The block processed 7 Computer Science courses. COMP8809 had the highest average score at 89.75. A total of 16 below-average student records were counted.

### Lessons Learned

This assignment provided practice with SQL queries, PL/SQL loops, explicit cursors, parameterized cursors, cursor attributes, SYS_REFCURSOR, and cursor-based updates.

### Challenges

### Challenges Encountered

During this assignment, we faced challenges understanding explicit cursors and their attributes, especially how to open, fetch from, and close cursors correctly. We also learned how to handle situations where no records matched a condition. Another challenge was managing database transactions using `ROLLBACK` to undo test changes. Some tasks required nested cursors and calculations such as averages, counts, and comparisons between employee salaries and department averages. We addressed these challenges by testing our PL/SQL blocks in Oracle, checking the output, and reviewing the results to identify possible logic errors.

