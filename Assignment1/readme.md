# Assignment 1: SQL Mastery

**Course:** INSY 8311 - Database Development with PL/SQL
**Student:** Obay Abbas
**Student ID:** 28801
**Branch:** `28801_obay_abbas_assignment1`

## About this assignment

This is my solution for Assignment 1. In this assignment I used plain SQL to filter, sort, group, join and change data. I did not use loops or cursors, because the assignment asks for simple SQL.

I worked in Oracle SQL Developer on the XEPDB1 database. I used these tables: STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES and DEPARTMENTS.

## Files in this folder

| File | What it is |
|---|---|
| `28801_obay_abbas_assignment1.sql` | All my queries, from A1 to F1. Every query has a comment above it that explains the code. |
| `28801_obay_abbas_assignment1.pdf` | My report. For each task it has the code, the screenshot of the result and an explanation. |
| `readme.md` | This file. |

## How to run the file

1. Open Oracle SQL Developer and connect to the XEPDB1 database.
2. Open the file `28801_obay_abbas_assignment1.sql`.
3. Run the queries one by one, in the same order as the file. Select one query and press `Ctrl + Enter`.
4. Do not run the whole file again after you finish. Some tasks change the data (see the notes below).

## Sections

| Section | Topic | Tasks |
|---|---|---|
| A | Filtering, sorting and CASE | A1 to A4 |
| B | Aggregation and grouping (AVG, COUNT, MAX, MIN, GROUP BY, HAVING) | B1 to B5 |
| C | Joins (INNER JOIN, LEFT JOIN and self-join) | C1 to C5 |
| D | Subqueries | D1 to D4 |
| E | ALTER TABLE, UPDATE, DELETE and CREATE VIEW | E1 to E4 |
| F | Bonus: the RANK() function | F1 |

## Notes

- **C3:** I tried `NVL` first to show 'No Manager', but it did not work. In Oracle, two NULL names joined with a space become a space, not NULL. So I used `NVL2` and checked the manager id.
- **C4 and D4:** Both queries return 0 rows. This is correct, because every student and every course has at least one enrollment.
- **E1 and E2 change the data.** E1 adds the new column `advisor_id`. E2 adds 5% to the salary of the Engineering employees. Run each one only one time. If you run E1 again, you get an error. If you run E2 again, the salaries go up again.
- **E3:** First I ran a SELECT and it showed 5 rows. Then the DELETE removed the same 5 rows. The ENROLLMENTS table had 75 rows before E3 and has 70 rows after it.
- **COMMIT:** I ran `COMMIT;` after E4 to save the changes.

## Git

I cloned the class repository and made my own branch with the name above. I made small commits and pushed only my branch. I did not push to `main` and I did not open a pull request.
