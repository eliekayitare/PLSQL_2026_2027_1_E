# SQL & PL/SQL Cursors Assignment

Name: Niyonkuru Aime Theotime
      Costah Kayitesi

---

## Task A1: SQL Ranking of Students
Approach: Joined `students` and `enrollments`, kept graded rows only, grouped by student, filtered with `HAVING AVG(score) >= 85`, then ranked with `RANK()`.
Learned: How to use `RANK()` on top of a grouped query, and the difference between `WHERE` and `HAVING`.

## Task A2: PL/SQL Fundamentals Without Cursors
Approach: Looped over course IDs 101 to 115, used `SELECT INTO` to get course data and enrollment count, worked out the fill rate, and labelled demand with `CASE`. Counted each label with `IF`.
Learned: How `SELECT INTO` works, and how to handle missing rows with `NO_DATA_FOUND` without stopping the loop.

## Task B1: SQL%FOUND and SQL%ROWCOUNT
Approach: Ran one `UPDATE` on graded Mathematics enrollments, checked `SQL%FOUND`, printed `SQL%ROWCOUNT`, then used `ROLLBACK`.
Learned: Oracle creates an implicit cursor for every DML statement, and `ROLLBACK` lets us test changes safely.

## Task B2: SQL%NOTFOUND
Approach: Deleted an enrollment that does not exist and checked `SQL%NOTFOUND`, then used `ROLLBACK`.
Learned: A DELETE that matches nothing does not cause an error, so we must check `SQL%NOTFOUND`. `SQL%ISOPEN` is always FALSE for implicit cursors.

## Task C1: Explicit Cursor with OPEN-FETCH-CLOSE
Approach: Declared a cursor for the 2024-09-01 cohort, fetched rows into a `%ROWTYPE` variable, and counted students and averaged GPA in the loop. Closed the cursor normally and in the exception handler.
Learned: The full cursor life cycle (OPEN, FETCH, CLOSE) and why a cursor should always be closed, even on error.

## Task C2: Explicit Cursor Attributes
Approach: Printed `%ISOPEN` before opening, after opening and after closing. Used `%ROWCOUNT` to number the employees and stopped after five.
Learned: `%ROWCOUNT` counts only the rows fetched by that cursor, not all rows in the table.

## Task D1: Course Roster with Parameterized Cursor
Approach: Created a cursor that takes a course ID and used a cursor `FOR` loop to print each student's score and grade. Calculated the count and average inside the loop.
Learned: A parameterized cursor can be reused for any course, and a cursor `FOR` loop opens and closes the cursor automatically.

## Task D2: Staff Above Department Average
Approach: Looped over departments, calculated each department's average salary, then listed employees earning above it. Used dynamic SQL because the department column name had to be detected first.
Learned: How to use `EXECUTE IMMEDIATE` with bind variables, and how to open a `SYS_REFCURSOR` for a dynamic query.

## Task E1: One Cursor, Three Reports
Approach: Used one `SYS_REFCURSOR` and opened it with a different query for each report type (HONOURS, PROBATION, NEW_INTAKE). One shared loop prints the results.
Learned: A cursor variable can point to different queries at runtime, which avoids repeating the same fetch loop.

## Task F1: FOR UPDATE and WHERE CURRENT OF
Approach: Locked the low-scoring rows of course 101 with `FOR UPDATE`, added 3 points to each score, recalculated the grade, and updated with `WHERE CURRENT OF`. Then used `ROLLBACK`.
Learned: `FOR UPDATE` locks rows while the cursor is in use, and `WHERE CURRENT OF` updates the exact row just fetched.

## Task G1: Computer Science Course Performance Report
Approach: The outer cursor loops over Computer Science courses, and an inner parameterized cursor collects each course's scores. Stored names and scores in arrays to find students below the course average, and printed a summary.
Learned: How to combine nested cursors with collections and `CASE` labels to build a full report.

## With More Time, We Could

- Turn the repeated report logic into stored procedures and functions that take parameters, so the code can be reused.
- Print full names (first and last) in every task, not only the last name.
- Add more error handling that prints the error message instead of failing silently.
- Make the E1 report type an input value instead of a fixed variable.
- Use `BULK COLLECT` to make the larger reports faster.
- Test every task with more sample data, including empty courses and students with no grades.
- Package the code into a PL/SQL package for easier maintenance.