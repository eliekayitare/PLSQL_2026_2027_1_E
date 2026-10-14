# INSY 8311 – Assignment 3: Cursors and Advanced Data Processing

**Students:** Kavumbagu Nicolas (28289) and Keza Edwina (28073)
**Branch:** `28289_28073_assignment3`
**Schema:** `lecturer` user in `XEPDB1` (STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, DEPARTMENTS)

## Files in this folder

| File | Content |
|------|---------|
| `28289_28073_assignment3.sql` | Every query and block of the assignment (A1, A2, B1, B2 ×2, C1, C2, D1, D2, E1 ×4, F1, G1) |
| `28289_28073_assignment3.pdf` | Report: code, screenshot of each output, approach, lessons learned, challenges |
| `README.md` | This file |

## How to run the .sql file

1. Install Oracle Database XE and SQL Developer and create the `lecturer` user and the five tables as in the install guide (the tables must contain the guide's data: 50 students, 15 courses, enrollments, 40 employees, 6 departments).
2. Open SQL Developer and connect as `lecturer` (host `localhost`, port `1521`, service name `XEPDB1`).
3. Open `28289_28073_assignment3.sql` (File → Open).
4. Make sure the connection is selected in the worksheet's connection box (top right).
5. Press **F5** (Run Script), not Ctrl+Enter. The script runs every task in order and each block ends with `/`. The first lines of the script already run `SET SERVEROUTPUT ON SIZE UNLIMITED`.
6. Read the results in the **Script Output** tab (the Query Result grid is not used because the blocks print with `DBMS_OUTPUT.PUT_LINE`). To run only one task, select its text, from the header comment down to the closing `/`, and press F5.
7. Tasks B1, B2 and F1 change data and end with `ROLLBACK`, so the tables are the same after the script as before it. Nothing needs to be reset.
8. Task E1 is one block run four times. Each copy is preceded by `DEFINE report_type = ...` (`HONOURS`, `PROBATION`, `NEW_INTAKE` and `ARCHIVE` for the unknown case). To try another value, change that line and run only that block.

### About the IDs used in the brief

The blocks use the IDs written in the brief: courses 101–115, courses 101, 103 and 110 in D1, student 1050 with courses 999 and 105 in B2, and course 101 in F1. These are the IDs created by the install guide on a fresh database. A block that asks for a course that does not exist prints a "not found" line instead of stopping (see Challenges).

## Answers requested in the brief

**A1 – number of students returned:** the query returns **28 students** (average score 85 or above, ranked with `RANK()`; ties share a rank, for example Maya Perez and Sara Robinson are both rank 5).

**A2 – why this approach runs one query per course, and what would be more efficient:**
The Chapter 2 approach can only read one row at a time with `SELECT INTO`, so for each of the 15 course IDs the loop sends one query for the course data and a second one for the enrollment count, which is 30 separate SQL statements and 30 switches between the PL/SQL and SQL engines. An explicit cursor (or a cursor FOR loop) over a single query that joins `COURSES` to `ENROLLMENTS` and groups with `COUNT`, would fetch all 15 courses in one query and process them row by row.

## Short description of each task

The second column is what our screenshots show (our database). The third column is what the same code should print on a fresh database created with the install guide, where the IDs are the ones in the assignment (courses 101–115, students 1001–1050); we did not run it there.

| Task | Technique | Output on our database | Expected with the assignment's IDs |
|------|-----------|------------------------|------------------------------------|
| A1 | `GROUP BY`, `HAVING`, `RANK()` | 28 students | 28 students |
| A2 | numeric `FOR` loop, `SELECT INTO` with `%TYPE`, `CASE`, `IF` | "Course 101 … 115 not found in COURSES", all three counters 0 (our courses are 121–135) | 11 Low, 4 Moderate, 0 High demand |
| B1 | `SQL%FOUND`, `SQL%ROWCOUNT`, `ROLLBACK` | 8 enrollments marked Completed, then rolled back | 8 |
| B2 | `SQL%NOTFOUND` (two runs), `SQL%ISOPEN` explained | run 1: "No enrollment found for student 1050 in course 999"; run 2: "No enrollment found for student 1050 in course 105" (our students are 1061–1110) | run 1 as ours; run 2: "Enrollment removed" |
| C1 | explicit cursor, `OPEN`/`FETCH`/`CLOSE`, `%ROWTYPE` | 12 students in the 2024-09-01 cohort, average GPA 3.71 | same |
| C2 | `%ISOPEN`, `%ROWCOUNT`, `%NOTFOUND` | top 5 earners (Amy Professor 102,000.00 first), `%ROWCOUNT` = 5 | same |
| D1 | cursor with a parameter, cursor `FOR` loop | "Course 101 / 103 / 110 not found in COURSES" | rosters of courses 101, 103 and 110 |
| D2 | nested cursors, two parameters | 22 employees above their department average, English has no staff | same |
| E1 | `SYS_REFCURSOR`, one common fetch loop | HONOURS 17 rows, PROBATION 8, NEW_INTAKE 12, unknown value prints "Unknown report type" | same |
| F1 | `FOR UPDATE OF`, `WHERE CURRENT OF` | 0 enrollments curved (no course 101 in our database), then rolled back | 3 enrollments curved (students 1008, 1040, 1046) |
| G1 | outer explicit cursor, inner parameterised cursor `FOR` loop, `CASE` | 10 Computer Science courses, best average CS501 (93.75), 27 below-average students | 26 below-average students (the 5 missing enrollments are restored) |

## Challenges

- **The IDs in the assignment did not match our database.** The assignment uses courses 101–115 and students up to 1050, and the code uses exactly those IDs. In our database the same rows are stored as courses 121–135 and students 1061–1110 (most likely the sequences had already handed out numbers in an earlier run of the install guide's script before the final load). So in our screenshots A2 and D1 print "Course ... not found", B2 run 2 prints "No enrollment found" and F1 curves 0 enrollments. The report has a note under each of these screenshots, and a table that maps the assignment's IDs to ours: course 101 = 121, 103 = 123, 105 = 125, 110 = 130, and student 1050 = 1110. To get output for the assignment's IDs, drop and re-create the five tables and the sequences with the install guide's script.
- **Our copy also differed from the lab setup in the data.** ENROLLMENTS had 70 rows instead of 75 (the rows with enrollment_id 402, 414, 420, 444 and 464 were missing) and the Engineering salaries were 5% higher than in the guide.
- **The data file had no column names.** We took them from the CREATE TABLE statements of the install guide (for example `employees.last_name` holds values such as `Manager` and `Professor`, and `employees.department` holds the department name, not an ID).
- **Task E1 has to be run four times.** We used a substitution variable (`DEFINE report_type`) and one copy of the block per case.
- **Department average in D2.** The average has to be known before the second cursor is opened, so it is calculated inside the outer loop and then passed as a parameter.
- **Ties.** GPA, score and salary ties would change the order of the output between runs, so a second sort key (student_id, employee_id, last name) was added.

## Notes

- Every explicit cursor is closed, and the exception section of each block closes it again if it is still open. Every fetch loop has an `EXIT WHEN ...%NOTFOUND`.
- Tasks B1, B2 and F1 end with `ROLLBACK`; the comment in each block says what `COMMIT` would have done.
