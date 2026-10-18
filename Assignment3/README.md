# INSY 8311 - Assignment 3: Cursors and Advanced Data Processing

Students: Jarwin Worquie Monboe (ID 26233) and Nelia Pius Okumu (ID 28215)
Branch: 26233_28215_assignment3

## Folder contents

- 26233_28215_assignment3.sql: all 12 blocks (A1, A2, B1, B2 x2, C1, C2, D1, D2, E1, F1, G1), each with a comment header and explanations
- 26233_28215_assignment3.pdf: report with every query and block, a screenshot of each output, the approach, lessons learned and challenges
- README.md: this file

## How to run the .sql file

Requirements: Oracle Database XE with the lab schema (STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, DEPARTMENTS) in XEPDB1, owned by the LECTURER user, and Oracle SQL Developer.

1. Connect to XEPDB1 as LECTURER in SQL Developer.
2. Open 26233_28215_assignment3.sql on the Worksheet tab (not Query Builder).
3. Run SET SERVEROUTPUT ON (it is the first line of the file). If output does not show, open View > Dbms Output as well.
4. Run one block at a time: select the block from its "-- TASK" header down to the closing "/" and press F5 (Run Script). Do not use Ctrl+Enter for PL/SQL blocks. Task A1 is a plain query: select it and press F5 or Ctrl+Enter.
5. Special runs:
   - B2 has two blocks: run 1 (student 1050, course 999) and run 2 (student 1050, course 105).
   - E1 is run four times. Change v_report on the line marked "-- <== CHANGE THIS VALUE" to 'HONOURS', 'PROBATION', 'NEW_INTAKE' and 'TEST' (unknown type), and run the block after each change.
6. Blocks B1, B2 and F1 change data and end with ROLLBACK, so the database is unchanged afterwards and the other tasks can be run in any order. Comments in the code say what COMMIT would have done instead.

## Expected results (original lab data)

- A1: 28 rows
- A2: 11 Low Demand, 4 Moderate Demand, 0 High Demand
- B1: "8 enrollment(s) marked as Completed", then "Changes rolled back"
- B2: run 1 prints "No enrollment found for student 1050 in course 999"; run 2 prints "Enrollment removed"
- C1: 12 students, cohort average GPA 3.71
- C2: cursor CLOSED, OPEN, CLOSED; top 5 earners; "%ROWCOUNT after loop: 5"
- D1: rosters for courses 101 (10 students), 103 (10 students, 8 graded) and 110 (2 students)
- D2: "Total employees listed: 22"; English prints "No staff in this department"
- E1: HONOURS 17 rows, PROBATION 8 rows, NEW_INTAKE 12 rows, TEST prints "Unknown report type"
- F1: 3 enrollments curved (students 1040, 1046, 1008), then rolled back
- G1: 10 courses processed, highest average CS501 (93.75), 26 below-average students

## A1: how many students did the query return?

28 students have at least one graded enrollment and an average score of 85 or above. Students with equal averages share a rank (for example Maya Perez and Sara Robinson are both rank 5).

## A2: why does this approach run one query per course, and which cursor is more efficient?

The numeric FOR loop with SELECT INTO has to issue separate queries for every course ID (one for the course data and one COUNT(*) for the enrollments), so 15 courses means 30 queries and 30 switches between the PL/SQL and SQL engines. A cursor FOR loop over one joined query (courses joined to the enrollment count, grouped by course) would read all the data in a single statement and fetch the rows one by one, which is more efficient.

## Notes

- Every explicit cursor is closed, including in the EXCEPTION section when it is still open, and every FETCH loop has EXIT WHEN <cursor>%NOTFOUND.
- Fetch variables use %TYPE / %ROWTYPE, and no SELECT INTO is used for a query that can return several rows.
- Averages and totals are calculated, not typed in.
