# INSY 8311 - Assignment 3: Cursors and Advanced Data Processing

**Group:** SINGIZWA Benitha & SEBATWARE Bonny  
**Student IDs:** 27908 & 28321  
**Branch / folder:** `27908_28321_assignment3`

## Contents of this folder

| File | Purpose |
|------|---------|
| `27908_28321_assignment3.sql` | All tasks (A1, A2, B1, B2 x2, C1, C2, D1, D2, E1 x4, F1, G1) in one script. Every block starts with the required comment header. |
| `27908_28321_assignment3.pdf` | Report: code, output screenshots, approach, lessons learned and challenges for every task. |
| `README.md` | This file. |

## 1. Prerequisites

1. Oracle Database XE and SQL Developer installed as described in *Oracle_SQL_Developer_Install_Guide*.
2. The `lecturer` user exists in the `XEPDB1` pluggable database and owns the five lab tables with their original data: **STUDENTS (50 rows), COURSES (15), ENROLLMENTS (75), EMPLOYEES (40), DEPARTMENTS (6)**.
3. Quick check (run as `lecturer`; expected result `50 15 75 40 6`):

```sql
SELECT (SELECT COUNT(*) FROM students)    AS students,
       (SELECT COUNT(*) FROM courses)     AS courses,
       (SELECT COUNT(*) FROM enrollments) AS enrollments,
       (SELECT COUNT(*) FROM employees)   AS employees,
       (SELECT COUNT(*) FROM departments) AS departments
FROM dual;
```

## 2. How to run the script

1. Open SQL Developer and connect as **lecturer** (host `localhost`, port `1521`, service name `XEPDB1`).
2. **File > Open** and choose `ID1_ID2_assignment3.sql`. Make sure the worksheet is connected to the lecturer connection.
3. Press **Run Script (F5)** - *not* Run Statement (F9). The first lines of the script run `SET SERVEROUTPUT ON`, so the `DBMS_OUTPUT` text appears in the **Script Output** panel. If it does not, open **View > Dbms Output**, click the green **+** and choose your connection.
4. To run a single task, select everything from its `-- TASK ...` header down to the closing `/` and press **F5**. Each task is independent of the others.
5. Take your screenshots from the Script Output / Query Result panel for the report.
```

## Notes on the data

- B1, B2 (both runs) and F1 change data but each ends with `ROLLBACK`, so the tables are unchanged afterwards. If a run is interrupted half-way, type `ROLLBACK;` and run the check query above again.
- Task E1 contains four copies of the block (HONOURS, PROBATION, NEW_INTAKE, UNKNOWN); only the value of `v_report` differs.

### 3. Task overview and expected results

| Task | Technique | Expected result with the lab data |
|------|-----------|-----------------------------------|
| A1 | Plain SQL, GROUP BY / HAVING / RANK() | **28 students** returned |
| A2 | Numeric FOR loop, SELECT INTO, CASE, IF | 15 course lines; 11 Low, 4 Moderate, 0 High demand |
| B1 | SQL%FOUND, SQL%ROWCOUNT | `8 enrollment(s) marked as Completed`, then `Changes rolled back` |
| B2 | SQL%NOTFOUND | run 1: `No enrollment found for student 1050 in course 999`; run 2: `Enrollment removed` |
| C1 | Explicit cursor, OPEN/FETCH/CLOSE, %ROWTYPE | 12 students, cohort average GPA 3.71 |
| C2 | %ISOPEN, %ROWCOUNT, %NOTFOUND | state FALSE / TRUE / FALSE, top 5 earners, `%ROWCOUNT` = 5 |
| D1 | Cursor FOR loop with a parameter | rosters for courses 101 (10 students), 103 (10 students, 2 not graded), 110 (2 students) |
| D2 | Nested cursor FOR loops, 2 parameters | English prints `No staff in this department`; 22 employees listed in total |
| E1 | SYS_REFCURSOR | HONOURS 17 rows, PROBATION 8 rows, NEW_INTAKE 12 rows, any other value prints `Unknown report type` |
| F1 | FOR UPDATE OF, WHERE CURRENT OF | 3 enrollments curved (students 1040, 1046, 1008), then rolled back |
| G1 | Outer explicit cursor, inner parameter cursor, CASE | 10 Computer Science courses, best course CS501 (93.75), 26 below-average students |

### A1 - number of students returned

The query returns **28 students** (graded average of 85 or above).

### A2 - why this approach runs one query per course

The FOR loop executes two `SELECT ... INTO` statements on every pass (one for the course row and one for the enrollment `COUNT`), so the 15 courses cost 30 separate queries, each one a switch between the PL/SQL and SQL engines. A single cursor would do the same work in one pass: a cursor FOR loop (as in D1/D2) over one query such as `courses LEFT JOIN enrollments ... GROUP BY course` returns every course with its enrollment count in one result set that is simply fetched row by row.

## 4. Design decisions

- *Full name* is `first_name || ' ' || last_name`.
- Every explicit cursor that is OPENed by hand (C1, C2, E1, G1) is also closed in the `EXCEPTION` section if it is still open, and every FETCH loop has an `EXIT WHEN cursor%NOTFOUND`.
- Ordering has a secondary key (`student_id`, `employee_id` or name) so output is identical on every run.
- A1 ranks by the unrounded average; the rounded value is only for display.
- G1 loops over the parameterised inner cursor twice per course: the average is only known after all scores are read, and no separate aggregate query is allowed.

## 5. Git submission steps


git checkout -b 27908_28321_assignment3
mkdir Assignment3(this is for creating the folder for our assignment)
git add Assignment3/the sql file,the read me and pdf one at a time so to show the increment each section
git commit -m "Assignment 3"( here put a message to be displayed for example (Section A added)if you just finished it and so on up to the readme and pdf)
git push -u origin 27908_27908_assignment3(-u for the first push and then for the next section you just do git push)

