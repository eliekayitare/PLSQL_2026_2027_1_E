PL/SQL Assignment 2

Student: Dushime Thecle Ragouel Adouel  
Student ID: 27719  
Assignment: PL/SQL Assignment 2  
Database: Oracle Database / PL/SQL

Overview

This assignment takes you through the core SQL and PL/SQL concepts using a university database—tables for departments, employees, courses, students, and enrollments. It mixes straight-up SQL to fetch and summarize data with PL/SQL blocks that get a bit more hands-on, cycling through records, making decisions, and pulling together simple reports.

You'll see Oracle SQL and PL/SQL tools in action: joins, aggregates, subqueries, variables, `%TYPE`, `%ROWTYPE`, `IF` statements, `CASE`, loops, cursors, and good old `DBMS_OUTPUT`.

Approach Used

Section A: SQL Recap

We kick things off with some basic SQL. Here, queries round up info about each department and employee:

-   `LEFT JOIN` ensures no department gets left out, even if there's no one working there.
-   `COUNT(e.employee_id)` tallies up actual employees.
-   Salary totals and averages? That’s `SUM`, `AVG`, `ROUND`, and `NVL` handling the math (and any missing numbers).
-   To count courses without double-counting through joins, a correlated subquery does the trick.
-   Then, a grouped query with `HAVING` flags departments whose salary spending shoots past their budgets.

It's all about letting SQL do the heavy lifting—summarizing right from the database.

Section B: Variables, `%TYPE`, `%ROWTYPE`, and `DBMS_OUTPUT`

Next up are anonymous PL/SQL blocks. Here, you pull up and display individual records:

-   Simple variables take care of values like course name, credits, or dates.
-   `%TYPE` helps match variable types straight from the table, so you won’t trip over datatype mismatches.
-   `%ROWTYPE` lets you scoop up entire rows and refer to every column in one shot.
-   `SELECT ... INTO` grabs database values for your PL/SQL variables.
-   Output gets displayed with `DBMS_OUTPUT.PUT_LINE`. Formatting? `TO_CHAR` helps, and `CASE` turns Booleans into something a bit more readable.

Section C: IF / ELSIF / ELSE

Now for some decision-making. PL/SQL blocks use `IF`, `ELSIF`, and `ELSE` logic to sort people and records into categories:

-   Employee commission and salary get checked for profiles and possible bonus calculations—with `NVL` filling any commission blanks.
-   Courses are checked for how full they are; “full” checks come first to keep things neat.
-   For students, it starts with calculating age, then slotting them into categories. There’s also a bit to mark their enrollment cohort.

The basic idea? Business rules, clear order, and storing in-between results for later.

Section D: CASE Statements and Expressions

Sometimes you want tidy classification—`CASE` handles that:

-   Scores become grades, with special care for missing (`NULL`) values.
-   Building labels for departments use a simple `CASE`, while budgets get more flexible searched `CASE` clauses.
-   Matching job titles (with and without `LIKE`) helps assign staff ranks and roles. Promotions get flagged with an extra condition.

With `CASE`, it’s easier to organize lots of rules and make the output clear.

Section E: Loops

Here’s where PL/SQL shines for row-by-row stuff. Three main examples:

-   The plain `LOOP` cycles through course IDs, adding up credits and working out tuition costs, stopping when the total’s high enough or the list runs out.
-   A `WHILE` loop, plus a cursor, walks through Computer Science department employees. Counts up employees, sums salaries, tracks the top and bottom earners, and names the highest-paid one.
-   The numeric `FOR` loop covers a set of student IDs, checks GPA and course load, sorts students into performance groups, and totals them up.

So, whether you need to process one, some, or all records—PL/SQL loops fit the bill.

Section F: Combined Challenge

Here’s where it all comes together—the Employee Profile Report:

1.  Grab an employee with `%ROWTYPE`.
2.  Work out years of service and their service status.
3.  Slot salary into pay grades.
4.  Decide if they’re up for a raise, and if so, suggest a new salary.
5.  Loop through colleagues in their department—count them up, find the top earner, and see how many earn more.
6.  Print out all this in clear, formatted lines.

It’s a mix of data retrieval, calculations, decisions, loops, and clear output—pretty much everything in one program.

Section G: Plain-SQL Equivalent

Finally, you see how to produce the Computer Science salary report in a single SQL statement (no loops). Aggregate functions—`COUNT`, `SUM`, `AVG`, `MAX`—do the summary work, and `COUNT(CASE WHEN ...)` handles conditional counts. To grab the top-paid name, it uses `KEEP(DENSE_RANK FIRST ORDER BY salary DESC)`.

So you can see: when it's just summaries, SQL is faster and more direct—but if you need per-record logic, PL/SQL takes over.

General Workflow

Here’s the overall flow:

1.  Figure out what you need and which tables matter.
2.  Run `SELECT` queries—straight or with joins, subqueries, or cursors—to get it.
3.  Store those values in PL/SQL variables or record types that fit.
4.  Calculate or apply rules—using SQL functions, `IF`, or `CASE`.
5.  Use loops for row-by-row stuff.
6.  Present the output, formatted for people, with `DBMS_OUTPUT.PUT_LINE`.
7.  Whenever it helps, show both PL/SQL and pure SQL approaches.

Technologies and Concepts

-   Oracle SQL: joins, subqueries, aggregation, `HAVING`, conditional aggregation.
-   PL/SQL: anonymous blocks, variable declarations and assignments, control flow.
-   Data typing: `%TYPE` and `%ROWTYPE`.
-   Decision-making: `IF / ELSIF / ELSE`, `CASE`.
-   Iteration: basic `LOOP`, `WHILE`, numeric `FOR`, explicit cursors.
-   Output and formatting: `DBMS_OUTPUT.PUT_LINE`, `TO_CHAR`, `NVL`, `ROUND`, `TRUNC`, `EXTRACT`, `MONTHS_BETWEEN`.

Conclusion

This assignment steps from SQL (quick, direct queries and summaries) into PL/SQL (typed variables, decision-making, control flow, and real reports). Typed variables keep things safe; loops and cursors handle repeated work; `IF` and `CASE` apply rules; formatting turns raw data into readable output. At the end, a pure SQL solution is there as a kind of mirror—showing where set-based queries are concise, and where you need PL/SQL’s flexibility.

Notes

-   All examples use tables like `departments`, `employees`, `courses`, `students`, and `enrollments`.
-   Everything here assumes the database and its tables (and data) exist as described.
-   This write-up explains the thought process and structure, but doesn’t guarantee the code was run or tested firsthand.