# INSY 8311 -- Database Development with PL/SQL

## Assignment 3: Cursors and Advanced Data Processing

**Academic Year:** 2026-2027
**Assignment:** Assignment_3  Cursors and Advanced Data Processing
**Group Members:**
**Name** **MANZI Kevin**  ID: **28242** 
**Name** **KAJIBWAMI BARAKA Joel** ID: **26091** 

------------------------------------------------------------------------

## 1. Introduction

This assignment focuses on cursors and advanced data processing in
PL/SQL. The work was completed using the same database schema used in
the previous assignment, including the `STUDENTS`, `COURSES`,
`ENROLLMENTS`, `EMPLOYEES`, and `DEPARTMENTS` tables.

The main purpose of the assignment was to practice different cursor
techniques and understand how they can be used to process multiple rows
in PL/SQL. The assignment covered implicit cursors, explicit cursors,
cursor attributes, cursor FOR loops, parameterized cursors, cursor
variables using `SYS_REFCURSOR`, and `FOR UPDATE` with
`WHERE CURRENT OF`.

All blocks were tested in Oracle SQL Developer with `SERVEROUTPUT`
enabled, and the outputs were captured in the PDF report.

------------------------------------------------------------------------


This `Assignment3` folder contains:

  `26091_28242_Assignment3.sql`
  SQL and PL/SQL solutions for all
  assignment tasks

  `26091_28242_Assignment3.pdf`
  Report containing explanations,
  code/output screenshots,
  observations, and verification

  `README.md`   
  Instructions, implementation
  summary, testing process, and lessons learned
  -----------------------------------------------------------------------

------------------------------------------------------------------------

## 2. Environment and Tools Used

-   **Database:** Oracle Database
-   **Schema/Database:** XEPDB1
-   **IDE:** Oracle SQL Developer
-   **Language:** SQL and PL/SQL
-   **Output:** `DBMS_OUTPUT.PUT_LINE`
-   **Version control:** Git and the class GitHub repository

Before running the PL/SQL blocks, we enabled server output:

SET SERVEROUTPUT ON;

------------------------------------------------------------------------

## 3. Database Tables Used

The assignment uses the following tables:

-   `STUDENTS`
-   `COURSES`
-   `ENROLLMENTS`
-   `EMPLOYEES`
-   `DEPARTMENTS`

The assignment database contains the lab data used for testing,
including students, courses, enrollments, employees, and departments.

------------------------------------------------------------------------

# 4. Implementation and Testing by Section

## Section A -- Recap of Previous Chapters

### A1 -- Student Performance Ranking

The first task was completed using a normal SQL query with aggregation
and the `RANK()` analytical function.

The query:

-   joined students with their enrollments;
-   ignored enrollments where the score was `NULL`;
-   counted graded courses;
-   calculated each student's average score;
-   found each student's highest score;
-   kept students with an average of at least 85;
-   ranked the qualifying students by average score; and
-   displayed the results according to the ranking.

### Testing Result

The query returned **8 students** who satisfied the required condition.

The output also demonstrated how `RANK()` handles equal values. When
students have the same ranking value, they receive the same rank, and
subsequent ranking positions can be skipped.

### A2 -- Course Enrollment and Demand Analysis

This task intentionally did not use a cursor. A numeric `FOR` loop was
used to process course IDs from **101 through 115**.

For each course, the block:

1.  retrieved the course information using `SELECT INTO`;
2.  counted enrolled students;
3.  calculated the fill rate;
4.  classified the course using `CASE`;
5.  counted courses in each demand category; and
6.  printed the final category counts.

The three categories were:

-   **Low Demand:** below 20%
-   **Moderate Demand:** 20% to below 50%
-   **High Demand:** 50% or more

This approach executes one query for each course because the
`SELECT INTO` statement is inside the numeric loop. Since there are 15
courses, the block performs 15 separate query executions. A cursor FOR
loop could process the required course information more efficiently
using one cursor query.

------------------------------------------------------------------------

## Section B -- Implicit Cursors

### B1 -- `SQL%FOUND` and `SQL%ROWCOUNT`

This block updated graded enrollments belonging to courses in the
Mathematics department.

The update:

-   found Mathematics courses using a subquery;
-   selected only graded enrollments;
-   changed their status to `Completed`;
-   used `SQL%FOUND` to determine whether any rows were affected;
-   used `SQL%ROWCOUNT` to display the number of affected rows; and
-   ended with `ROLLBACK`.

### Testing Result

The test reported:

8 enrollment(s) marked as Completed
Changes rolled back

The rollback was important because the assignment requires the database
to remain unchanged after testing.

### B2 -- `SQL%NOTFOUND`

The delete operation was tested with two different combinations:

1.  Student **1050**, Course **999**
2.  Student **1050**, Course **105**

The first test demonstrated the `SQL%NOTFOUND` case where no matching
enrollment existed. The second demonstrated the successful delete case.

Both executions ended with `ROLLBACK`, so the original database data was
preserved.

`SQL%ISOPEN` is always `FALSE` for these implicit cursor operations
because Oracle automatically manages implicit cursors when SQL
statements are executed.

------------------------------------------------------------------------

## Section C -- Explicit Cursors and Cursor Attributes

### C1 -- Explicit Cursor with `OPEN`, `FETCH`, `CLOSE` and `%ROWTYPE`

An explicit cursor was created to retrieve students whose enrollment
date was:

2024-09-01


The cursor returned:

-   student ID;
-   full name;
-   email; and
-   GPA.

A cursor `%ROWTYPE` record was used to receive each fetched row.

The processing followed the required sequence:

1.  `OPEN`
2.  `FETCH`
3.  `EXIT WHEN cursor%NOTFOUND`
4.  `CLOSE`

The block also calculated the number of students and the average GPA
inside the loop rather than using a separate aggregate query.

### Testing Result

The test produced **6 students** for the specified cohort, with an
average GPA of approximately **3.71**.

------------------------------------------------------------------------

### C2 -- Cursor Attributes

This task demonstrated the lifecycle of an explicit cursor over
employees ordered by salary from highest to lowest.

The block checked:

-   `%ISOPEN` before opening;
-   `%ISOPEN` after opening;
-   `%ROWCOUNT` while fetching;
-   `%ROWCOUNT` after fetching the required records; and
-   `%ISOPEN` after closing.

The five highest-paid employees were displayed.

`%ROWCOUNT` was used both to number the output and to stop the loop
after five records. The value after the loop represents the number of
rows fetched, not the total number of employees in the table, because
only five rows had been fetched.

------------------------------------------------------------------------

# 6. Section D -- Cursor FOR Loops and Parameterized Cursors

## D1 -- Course Roster

A parameterized cursor was created with `p_course_id` so that the same
cursor could be reused for different courses.

The block generated rosters for:

-   Course 101
-   Course 103
-   Course 110

For each course, the output included:

-   course name;
-   student names;
-   scores;
-   grades;
-   total number of students;
-   number of graded students; and
-   average graded score.

Students with `NULL` scores were displayed as:

Not graded


The cursor FOR loop automatically handled opening, fetching, and closing
the cursor.

The parameterized cursor made the solution reusable because the same
cursor definition could process different course IDs without repeating
the query.

------------------------------------------------------------------------

## D2 -- Employees Above Department Average

This task used nested cursor processing.

An outer cursor FOR loop processed every department. For each
department:

1.  the department's average salary was calculated;
2.  a second parameterized cursor was used;
3.  the department ID and average salary were passed to the inner
    cursor;
4.  employees earning more than the department average were displayed;
    and
5.  the amount by which each employee exceeded the average was
    calculated.

The block also handled departments with no staff and maintained a total
count of employees displayed across all departments.

The testing confirmed that the listed employees earned strictly more
than their department's calculated average.

------------------------------------------------------------------------

# 7. Section E -- Cursor Variables with `SYS_REFCURSOR`

## E1 -- One Cursor, Three Reports

A cursor variable of type `SYS_REFCURSOR` was used to generate different
student reports.

The report type was controlled by the `v_report` variable.

The three supported reports were:

### HONOURS

Students with:

GPA >= 3.7

The results were ordered from highest GPA to lowest GPA.

### PROBATION

Students with:

GPA < 3.0

The results were ordered from lowest GPA to highest GPA.

### NEW_INTAKE

Students whose enrollment date was:

2024-09-01 or later

The most recent enrollment dates were displayed first.

An additional test was performed using an unsupported report type. In
this case, the program displayed:


Unknown report type


without opening the cursor.

The same fetching loop was used after the appropriate query was opened,
demonstrating how one cursor variable can support different reports when
the selected queries return the same column structure.

------------------------------------------------------------------------

# 8. Section F -- `FOR UPDATE` and `WHERE CURRENT OF`

## F1 -- Score Curve for Introduction to Programming

This task used a cursor FOR loop with:

FOR UPDATE OF score, grade


and updated the current row using:

WHERE CURRENT OF


The block processed graded enrollments in course 101 whose score was
below 80.

For every qualifying enrollment:

-   3 points were added to the score;
-   the score was prevented from going above 100;
-   the letter grade was recalculated;
-   the original and new values were displayed; and
-   the number of changed enrollments was counted.

### Testing Result

Two enrollments were curved:

Student 1008: 78.5 (B) -> 81.5 (B)
Student 1046: 75 (C) -> 78 (C)


The block ended with:


Changes rolled back


The rollback restored the original scores and grades.

`FOR UPDATE` locks the selected rows so they are protected while they
are being processed for update. The locks are released when the
transaction is committed or rolled back.

------------------------------------------------------------------------

# 9. Section G -- Combined Challenge

## G1 -- Computer Science Course Performance Report

The final task combined several cursor techniques in one PL/SQL block.

The implementation used:

-   an explicit outer cursor;
-   `OPEN`, `FETCH`, and `CLOSE`;
-   a parameterized inner cursor;
-   a cursor FOR loop;
-   calculations performed inside the loops; and
-   a `CASE` expression for performance classification.

For every Computer Science course, the program calculated and displayed:

-   course code;
-   course name;
-   instructor;
-   enrolled students versus maximum capacity;
-   number of graded students;
-   minimum score;
-   maximum score;
-   average score;
-   performance classification; and
-   students whose scores were below the course average.

The performance classifications were:

  Average Score       Classification
  ------------------- -----------------
  85 or above         Strong
  75 to below 85      Satisfactory
  Below 75            Needs Attention
  No graded results   No results yet

The program also produced a final summary containing:

-   number of courses processed;
-   course with the highest average score; and
-   total number of students found below their course average.

### Testing and Verification

The output was checked to make sure:

-   Computer Science courses appeared in course-code order;
-   enrolled counts matched the enrollment records;
-   `NULL` scores were excluded from the graded count;
-   minimum and maximum scores were calculated correctly;
-   averages were calculated using graded scores only;
-   the performance label matched the calculated average;
-   below-average students had scores strictly below the unrounded
    course average; and
-   the final totals matched the individual course results.

------------------------------------------------------------------------

# 10. How to Run the Assignment

Follow these steps to test the assignment:

### Step 1 -- Open Oracle SQL Developer

Open Oracle SQL Developer and connect to the database/schema used for
the assignment.

### Step 2 -- Select the Correct Database

Use the `XEPDB1` database and the schema containing:


STUDENTS
COURSES
ENROLLMENTS
EMPLOYEES
DEPARTMENTS


### Step 3 -- Open the SQL File

Open:

26091_28242_Assignment3.sql

### Step 4 -- Enable Server Output

Run:


SET SERVEROUTPUT ON;


### Step 5 -- Execute the Required Task

Run each task block separately when checking its output. This makes it
easier to identify errors and compare the output with the expected
result.

For Task E1, change the value of `v_report` when testing:


HONOURS
PROBATION
NEW_INTAKE


and also test an unsupported value to verify the `Unknown report type`
branch.

### Step 6 -- Check the Output

Use the SQL Developer **Script Output** window to verify the results.

### Step 7 -- Verify Data Changes

For tasks that modify data, especially B1, B2, and F1, confirm that the
required `ROLLBACK` is executed after testing so that the database
returns to its original state.

------------------------------------------------------------------------

# 11. Git Submission Workflow

The assignment was completed in a dedicated branch using the required
naming convention:


26091_28242_assignment3


The work was kept inside the `Assignment3` folder.

The folder contains:


Assignment3/
│
├── 26091_28242_Assignment3.sql
├── 26091_28242_Assignment3.pdf
└── README.md


The normal Git workflow used for the assignment is:


git status
git add .
git commit -m "Complete Assignment 3"
git push -u origin 26091_28242_assignment3


The submission should remain on the dedicated assignment branch rather
than being pushed to `main`.

------------------------------------------------------------------------

# 12. Lessons Learned

During this assignment, we improved our understanding of how PL/SQL can
process multiple rows using different types of cursors.

The main lessons learned were:

1.  **Implicit cursors** allow PL/SQL to check the result of SQL
    statements using attributes such as `SQL%FOUND`, `SQL%NOTFOUND`, and
    `SQL%ROWCOUNT`.
2.  **Explicit cursors** give more control over the processing of
    multiple rows through `OPEN`, `FETCH`, and `CLOSE`.
3.  **`%ROWTYPE`** makes it easier to store a complete row returned by a
    cursor without declaring every field separately.
4.  **Cursor FOR loops** simplify cursor processing because Oracle
    automatically manages opening, fetching, and closing.
5.  **Parameterized cursors** make code reusable because the same cursor
    can process different values.
6.  **`SYS_REFCURSOR`** can be used when the query opened by a cursor
    needs to change depending on the report or condition.
7.  **`FOR UPDATE` and `WHERE CURRENT OF`** are useful when rows need to
    be locked and updated while they are being processed.
8.  Combining outer and inner cursors makes it possible to build more
    complex reports without relying on separate aggregate queries.

------------------------------------------------------------------------

# 13. Challenges Faced

Some of the main challenges during the assignment were understanding
when to use each cursor technique and making sure the solution followed
the exact method requested by each task.

Another challenge was handling cursor attributes correctly, especially
understanding the difference between `%FOUND`, `%NOTFOUND`, `%ISOPEN`,
and `%ROWCOUNT`.

The `SYS_REFCURSOR` task also required careful testing because different
report types had to return the same column structure while using
different queries.

For the `FOR UPDATE` and `WHERE CURRENT OF` task, it was important to
make the update correctly target the row currently being processed and
then use `ROLLBACK` so that the original database data was not
permanently changed.

The final combined challenge required several cursor techniques to work
together, so the calculations and counters had to be checked carefully
against the displayed results.

------------------------------------------------------------------------

# 14. Conclusion

Assignment 3 provided practical experience with cursors and advanced
PL/SQL data processing. By completing the tasks, we practiced both
simple and advanced ways of processing multiple database records.

The assignment helped us understand not only how to write cursor-based
PL/SQL code, but also why different cursor techniques are useful in
different situations. Testing the blocks in Oracle SQL Developer and
checking the output helped us verify the correctness of the calculations
and understand how the cursor attributes behave during execution.

Overall, the assignment strengthened our ability to write structured
PL/SQL programs that process, calculate, update, and report data from
multiple database tables.

------------------------------------------------------------------------

## Authors


**MANZI Kevin**\
Student ID: **28242**

**KAJIBWAMI BARAKA Joel**\
Student ID: **26091**

