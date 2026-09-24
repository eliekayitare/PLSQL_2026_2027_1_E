# PL/SQL Assignment 1

## Overview

This assignment contains SQL queries covering filtering, sorting,
expressions, aggregation, grouping, joins, subqueries, data
definition/manipulation, and a bonus window-function question.

The work was tested in the Oracle environment provided for the
assignment, using the `lecturer` connection and the `XEPDB1`
database/service.

## Requirements

-   Oracle Database / Oracle XE environment
-   Oracle SQL Developer
-   Access to the `lecturer` user and `XEPDB1`
-   The assignment tables:
    -   `STUDENTS`
    -   `COURSES`
    -   `ENROLLMENTS`
    -   `EMPLOYEES`
    -   `DEPARTMENTS`
-   The SQL assignment file

## How to run the SQL file

1.  Open **Oracle SQL Developer**.
2.  Connect using the `lecturer` connection and select/use `XEPDB1`.
3.  Open a SQL Worksheet.
4.  Before running the assignment, verify that the required tables
    exist:

``` sql
SELECT table_name
FROM user_tables
ORDER BY table_name;
```

5.  Open the assignment SQL file.
6.  Run the statements **section by section**, rather than running
    everything blindly at once.
7.  Start with Sections **A--D**. These sections mainly contain SELECT
    statements and are safe for testing because they do not change the
    stored data.
8.  Continue to Section **E** carefully because E1, E2, E3 and E4 can
    affect the database.
9.  For **E1**, first check whether `ADVISOR_ID` and its foreign-key
    constraint already exist. In my testing, they already existed, so
    attempting to add them again produced:
    -   `ORA-01430` because the column already existed.
    -   `ORA-02275` because the referential constraint already existed.

    These errors showed that E1 had already been completed in the
    database, so I did not recreate it.
10. For **E2**, run the UPDATE and COMMIT once.
11. For **E3**, run the SELECT first to inspect the rows that meet the
    DELETE condition. Only after checking the rows should the DELETE and
    COMMIT be executed.
12. For **E4**, create the `HONOR_ROLL` view and then run the
    verification SELECT.
13. Finally, run **F1**, the bonus `RANK()` query.

## Suggested execution order

``` text
A1 → A4
B1 → B5
C1 → C5
D1 → D4
E1 (verify existing objects first)
E2
E3 SELECT → inspect → E3 DELETE
E4 → verification SELECT
F1
```

## Important note about E

The statements in Section E are not all simple read-only queries.
Running UPDATE, DELETE, ALTER TABLE, and CREATE VIEW statements changes
database objects or data.

The E3 DELETE should therefore never be run without first running its
SELECT and checking the rows.

## SQL comments

Each assignment query contains a comment explaining its purpose, as
required by the assignment.

## Testing and reflection

I worked through the assignment section by section instead of assuming
that every statement would run successfully on the first attempt. One of
the main practical challenges was getting a working Oracle/SQL Developer
environment. I also had to deal with the fact that E1 had already been
applied to the database. Rather than treating the Oracle errors as a
completely new problem, I checked what was already present and continued
with the remaining work.

With more time, I would test every query against a clean copy of the
database, record the exact row counts/results for every question, and
add more verification queries for the statements that change database
objects or data.
