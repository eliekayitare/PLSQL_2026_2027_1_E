# Assignment 3: Cursors and Advanced Data Processing

**Course:** Database Development with PL/SQL  
**Students:** Mazimpaka Ikirezi Ora Lesly (27802) and Ishimwe Vanessa (27968)  
**Date:** 16 October 2026  
**Database:** Oracle Database (XEPDB1)  
**Tool:** Oracle SQL Developer

## 1. Introduction

In this assignment, we worked with SQL and PL/SQL to retrieve, process, and report information from a university database. We practiced implicit cursors, explicit cursors, cursor attributes, parameterized cursors, cursor FOR loops, `SYS_REFCURSOR`, and `FOR UPDATE ... WHERE CURRENT OF`.

We tested the tasks in Oracle SQL Developer and reviewed the results. This README explains how to run the SQL file and what each section does.

## 2. Files in the Assignment3 folder

```text
Assignment3/
 27802_27968_assignment3.sql
 27802_27968_assignment3.pdf
 README.md
```

- **27802_27968_assignment3.sql:** SQL queries and PL/SQL blocks for Tasks A1 to G1.
- **27802_27968_assignment3.pdf:** Report explaining our approach, results, learning, challenges, and screenshots from SQL Developer.
- **README.md:** Instructions for running and checking the assignment.

## 3. Requirements before running

You need:

1. Oracle Database with an accessible **XEPDB1** service (or the equivalent service containing your assignment data).
2. Oracle SQL Developer.
3. A working database connection to the schema used for the assignment.
4. The five tables **STUDENTS**, **COURSES**, **ENROLLMENTS**, **EMPLOYEES**, and **DEPARTMENTS**, already created and populated with the assignment's sample data.

**Important:** The script uses existing tables. It does not create or populate them. Running it on a different dataset can produce different counts and results.

## 4. How to run the assignment

1. Open **Oracle SQL Developer**.
2. Connect to the Oracle database account containing the five tables. We used the **XEPDB1** service.
3. Confirm that the tables are present. You can run:

   ```sql
   select table_name
   from user_tables
   where table_name in ('STUDENTS', 'COURSES', 'ENROLLMENTS', 'EMPLOYEES', 'DEPARTMENTS')
   order by table_name;
   ```

4. Open **27802_27968_assignment3.sql** using **File > Open**.
5. Make sure the correct database connection is selected in the SQL Worksheet.
6. Run the **whole file using F5 (Run Script)**, not Ctrl+Enter. F5 displays the results of the SQL queries and the messages printed by `DBMS_OUTPUT.PUT_LINE` in **Script Output**.
7. Scroll through **Script Output** to see the results for Tasks A1 through G1. Some tasks produce many lines.
8. If you prefer to test one PL/SQL task at a time, select the complete block, including the `/` on its own line, and run it using F5.
9. Compare the output with the screenshots and explanations in the PDF report.

The SQL file begins with:

```sql
set serveroutput on size unlimited;
```

This enables the messages produced by `DBMS_OUTPUT.PUT_LINE` when the script runs.

## 5. What each task does

| Task | Description |
|---|---|
| A1 | Ranks students whose average graded score is at least 85 using SQL and `RANK()`. |
| A2 | Uses a numeric FOR loop to calculate enrollment fill rates for courses 101–115. |
| B1 | Uses `SQL%FOUND` and `SQL%ROWCOUNT` after updating Mathematics enrollments, then rolls back. |
| B2 | Uses `SQL%NOTFOUND` after two DELETE tests, then rolls back each test. |
| C1 | Uses an explicit cursor with `OPEN`, `FETCH`, `%NOTFOUND`, `%ROWTYPE`, and `CLOSE` to list a student cohort. |
| C2 | Uses explicit cursor attributes to show the five highest-paid employees. |
| D1 | Uses a parameterized cursor FOR loop to display course rosters for courses 101, 103, and 110. |
| D2 | Uses department and staff cursors to show employees earning above their department average. |
| E1 | Uses `SYS_REFCURSOR` for HONOURS, PROBATION, NEW_INTAKE, and an INVALID report-type test. |
| F1 | Uses `FOR UPDATE` and `WHERE CURRENT OF` to temporarily adjust selected scores, then rolls back. |
| G1 | Combines an explicit course cursor and a parameterized enrollment cursor to produce a Computer Science performance report. |

## 6. Results we obtained during testing

These are the results from the SQL Developer output we saved for this assignment:

- **A1:** 28 ranked students.
- **A2:** 15 courses: 11 Low Demand, 4 Moderate Demand, and 0 High Demand.
- **B1:** 8 enrollments temporarily marked Completed; changes rolled back.
- **B2:** No enrollment found for student 1050 in course 999; the enrollment for course 105 was temporarily removed; both tests were rolled back.
- **C1:** 12 students; average GPA 3.71.
- **C2:** 5 highest-paid employees displayed; cursor closed at the end.
- **D1:** Course 101 average 82.5; course 103 average 86.1; course 110 average 93.8.
- **D2:** 22 employees earning above their department average; the English department had no staff in the sample data.
- **E1:** HONOURS returned 17 students, PROBATION 8, NEW_INTAKE 12, and INVALID displayed `Unknown report type`.
- **F1:** 3 scores temporarily adjusted; changes rolled back.
- **G1:** 10 Computer Science courses processed; CS501 (Machine Learning) had the highest average at 93.8; 26 below-average student entries were listed.

## 7. Notes about testing and data safety

The tasks that modify data (**B1, B2, and F1**) end with `ROLLBACK`. This lets us demonstrate UPDATE or DELETE operations without permanently changing the sample data. **Do not replace `ROLLBACK` with `COMMIT`** when reproducing the assignment's test output.

For **E1**, the SQL file runs the four report choices separately so that all required cases can be seen in Script Output. The INVALID case is an intentional test of the message shown when the report name is not recognized; it is not an Oracle error.

If a task fails, check that you are connected to the correct schema, the tables contain the expected data, and the complete block was executed. Also check the Oracle error message and its line number before changing the script.

## 8. Report and submission

Our PDF report contains the approach, SQL/PLSQL code, observed results, explanations, and designated places for screenshots from our actual SQL Developer execution.

The final **Assignment3** folder should contain exactly the required SQL file, PDF report, and this README. Submit it to the **class Git repository** on the dedicated branch:

```text
27802_27968_assignment3
```

Do **not** push the assignment directly to the `main` branch or merge the assignment branch into `main` unless the lecturer gives different instructions.

---

**Prepared by:**  
Mazimpaka Ikirezi Ora Lesly:27802  
Ishimwe Vanessa : 27968
