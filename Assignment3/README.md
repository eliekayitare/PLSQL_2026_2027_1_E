# Assignment 3: Cursors and Advanced Data Processing

**Students:** Hornella Murerwa (28229) and Buregeya Teta Samuella (28288)  
**Branch:** `28229_28288_assignment3`  
**Database:** Oracle XEPDB1 - lecturer user  
**Tools used:** Oracle SQL Developer, VS Code, Windows PowerShell and Git

## About this assignment

This assignment helped us move from the basic PL/SQL blocks we used before into processing many rows with cursors. We worked with implicit cursors, explicit cursors, cursor attributes, cursor FOR loops, parameterized cursors, `SYS_REFCURSOR`, and `FOR UPDATE ... WHERE CURRENT OF`.

We used the same database schema from class with the `STUDENTS`, `COURSES`, `ENROLLMENTS`, `EMPLOYEES` and `DEPARTMENTS` tables.

Before testing the PL/SQL blocks, we enabled output with:

```sql
SET SERVEROUTPUT ON;
```

We worked through the assignment in order, tested every query or block in SQL Developer, checked the output, and saved screenshots for the report.

## Steps we used to write the SQL file

### 1. Start with the recap section

We first completed the two recap tasks before using cursors.

For A1, we wrote one plain SQL query that grouped graded enrollments by student, calculated the number of graded courses, average score and highest score, then used `RANK()` to rank students by average score.

Our A1 query returned **28 students** whose average graded score was 85 or above.

For A2, we used a numeric `FOR` loop from course ID 101 to 115. Inside the loop, `SELECT INTO` fetched the course information and enrollment count for one course at a time. We then calculated the fill rate, used `CASE` to assign the demand label, and used `IF` statements to count each label.

Our A2 result was:

- Low Demand: 11 courses
- Moderate Demand: 4 courses
- High Demand: 0 courses

This approach runs one query for each course because the `SELECT INTO` statement is inside the numeric `FOR` loop. A cursor FOR loop would do the same type of work more efficiently and more cleanly because the query could return the rows once and PL/SQL would process each returned row automatically.

### 2. Test implicit cursor attributes

For B1, we used one `UPDATE` statement to mark graded enrollments in Mathematics courses as `Completed`. We checked `SQL%FOUND` and `SQL%ROWCOUNT` immediately after the update.

The test showed:

```text
8 enrollment(s) marked as Completed
Changes rolled back
```

We used `ROLLBACK` so the shared lab data stayed unchanged.

For B2, we tested `SQL%NOTFOUND` with two different values.

Test 1:

```text
Student 1050, Course 999
No enrollment found for student 1050 in course 999
Changes rolled back
```

Test 2:

```text
Student 1050, Course 105
Enrollment removed
Changes rolled back
```

We also noted that `SQL%ISOPEN` is always `FALSE` for an implicit cursor because Oracle opens, processes and closes it automatically.

### 3. Build explicit cursors with OPEN, FETCH and CLOSE

For C1, we declared an explicit cursor for students in the `01-SEP-2024` cohort. We used:

- `OPEN`
- `FETCH`
- `EXIT WHEN cursor_name%NOTFOUND`
- `CLOSE`
- `cursor_name%ROWTYPE`

We calculated the total students and average GPA while processing the rows instead of using SQL `AVG()`.

Our result was:

```text
Total Students: 12
Average GPA: 3.71
```

For C2, we used another explicit cursor over employees ordered by salary from highest to lowest. We checked `%ISOPEN` before opening, after opening and after closing the cursor. We also used `%ROWCOUNT` to number the rows and stop after the top five employees.

The final cursor row count was:

```text
Cursor ROWCOUNT after loop: 5
```

This does not mean there are only five employees in the table. It only means that five rows were fetched before the loop was stopped.

### 4. Use cursor FOR loops and cursor parameters

For D1, we created a parameterized cursor that receives a course ID and returns the students enrolled in that course. We used the same cursor for course IDs 101, 103 and 110.

The results were:

```text
CS101 - Introduction to Programming
Total Students: 9
Graded Students: 9
Average Graded Score: 83.61

CS202 - PL/SQL Programming
Total Students: 9
Graded Students: 7
Average Graded Score: 88.07

CS501 - Machine Learning
Total Students: 2
Graded Students: 2
Average Graded Score: 93.75
```

The PL/SQL Programming roster also had two ungraded students, and the block displayed their scores as `Not graded`.

For D2, we used an outer cursor FOR loop over all departments. For each department, we calculated its average salary and passed that average into a second parameterized cursor. The inner cursor returned only employees earning above that department average.

English had no employees, so the block printed:

```text
No staff in this department
```

Across all departments, the block listed **22 employees** earning above their department average.

### 5. Use one SYS_REFCURSOR for several reports

For E1, we declared one `SYS_REFCURSOR` and changed only the value of `v_report` to test the different reports.

We tested:

```text
HONOURS      -> 17 rows
PROBATION    -> 8 rows
NEW_INTAKE   -> 12 rows
ALL_STUDENTS -> Unknown report type
```

The three valid reports all returned the same four values:

- student ID
- full name
- GPA
- enrollment date

Because the returned columns were the same, we used one common `FETCH` loop for all three valid reports.

For the invalid value, the cursor was not opened and the block printed:

```text
Unknown report type
```

### 6. Test FOR UPDATE and WHERE CURRENT OF safely

For F1, we created a cursor over graded enrollments in course 101 where the score was below 80.

The cursor used:

```sql
FOR UPDATE OF score, grade
```

and the update used:

```sql
WHERE CURRENT OF c_scores
```

The test curved two enrollments:

```text
Student 1008: 78.5 (B) -> 81.5 (B)
Student 1046: 75.0 (C) -> 78.0 (C)
Enrollments curved: 2
Changes rolled back
```

`FOR UPDATE` protects the selected rows from conflicting changes by another transaction while they are being processed. The row locks are released when the transaction ends with `COMMIT` or `ROLLBACK`.

We used `ROLLBACK` because the assignment required us to leave the database unchanged after testing.

### 7. Combine the cursor techniques in the final challenge

For G1, we created one complete Computer Science course performance report.

We used:

- an explicit outer cursor with `OPEN`, `FETCH` and `CLOSE`
- an inner parameterized cursor
- a cursor FOR loop
- `CASE` for the course performance label
- variables and collections to calculate the statistics inside the loops

We did not use a separate aggregate query for the course statistics.

The final result showed:

```text
Courses Processed: 10
Highest Average Course: CS501 - Machine Learning
Highest Average: 93.75
Total Below-Average Students: 27
```

The course labels were based on the required rules:

- Strong: average score 85 or above
- Satisfactory: average score from 75 to below 85
- Needs Attention: average score below 75
- No results yet: no graded results

## How we tested our work

We tested each section in Oracle SQL Developer before moving to the next one. For PL/SQL blocks, we used **Run Script (F5)** so that the `DBMS_OUTPUT` results were visible.

For tasks that changed data, we checked the output and made sure `ROLLBACK` ran successfully. This was important in B1, B2 and F1 because we did not want our testing to change the shared database data.

We also used results from earlier tasks to help us check later tasks. For example, the D1 and G1 results for the same Computer Science courses gave us another way to see whether the enrollment counts and score calculations made sense.

## Main things we learned

The biggest difference we noticed is that the cursor technique matters, not only the final result. A cursor FOR loop is easier because Oracle handles opening, fetching and closing automatically, while an explicit cursor gives more control but requires us to manage `OPEN`, `FETCH`, `%NOTFOUND` and `CLOSE` ourselves.

Parameterized cursors were useful because the same cursor could be reused with different course IDs or department values. `SYS_REFCURSOR` was different because the query itself could change at runtime as long as the values fetched by the common loop matched.

We also learned that `%ROWCOUNT` describes how many rows a particular cursor has fetched, not the total number of rows in the table.

## Challenges we faced

One challenge was making sure we used the exact cursor method requested in each question. Some tasks could have been written in a shorter way, but the assignment was testing specific cursor techniques, so we followed the required method.

Another challenge was keeping data-changing tasks safe. We had to remember that an `UPDATE` or `DELETE` can work correctly but still affect later tasks if it is not rolled back. We therefore checked that B1, B2 and F1 all finished with `ROLLBACK`.

The final G1 task required the most attention because we had to calculate enrollment totals, graded totals, minimum, maximum, average, course labels and below-average students while processing the cursor rows instead of using separate aggregate queries.
