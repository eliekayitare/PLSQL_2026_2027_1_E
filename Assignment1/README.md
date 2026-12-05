# Assignment 1 – SQL Mastery

**Course:** INSY 8311 – Database Development with PL/SQL
**Student:** Keza Uluat Kendra | ID: 29083
**Branch:** 29083_keza_kendra_assignment1

## Resubmission note

My first submission (September) was on a branch named `29083_KEZA_KENDRA_Assignment_1`, with the files at the top level instead of an `Assignment1` folder, wrong file names and a single commit. The lecturer allowed a resubmission, so I redid the assignment on the correct branch, in the `Assignment1/` folder, with one commit per section.

## Files

| File | Content |
|---|---|
| `29083_keza_kendra_assignment1.sql` | All queries A1–F1, each with a comment explaining it |
| `29083_keza_kendra_assignment1.pdf` | The code of each section and screenshots of every output |
| `README.md` | This file |

## How I worked

I ran every section in SQL Developer as the `lecturer` user on XEPDB1 and checked each result before committing it. Everything is plain SQL: no loops or cursors.

## Results

| Task | Result |
|---|---|
| A1 | 25 students with GPA ≥ 3.5 |
| A2 | 5 Computer Science courses with 4 credits |
| A3 | 50 students with Honors / Good / Probation |
| A4 | 25 students with an email.com address enrolled from 1-JAN-2024 |
| B1 | 5 departments (English has no employees, so it does not appear) |
| B2 | 15 courses with their enrollment counts |
| B3 | 5 courses with more than 5 enrollments |
| B4 | 47 students with at least one score |
| B5 | Highest 3.9, lowest 2.7, average 3.39 |
| C1 | 70 enrollments with student, course and grade |
| C2 | 15 courses with their department budget |
| C3 | 40 employees with their manager or "No Manager" |
| C4 | 3 students without enrollments (1010, 1016, 1040) |
| C5 | 6 departments with manager and number of employees |
| D1 | 9 students enrolled in CS202 |
| D2 | 7 courses with an average score above the overall average |
| D3 | 6 employees with the highest salary in their department |
| D4 | No rows – every course has at least one enrollment (B2 shows the lowest count is 2) |
| E1 | ORA-01430 – the column already exists (I added it in September) |
| E2 | 6 Engineering employees updated (afterwards restored to the original salaries – see Challenges) |
| E3 | The SELECT found no rows, so the DELETE removed 0 rows |
| E4 | View `honor_roll` created, 17 students |
| F1 | 50 students ranked inside 3 cohorts (01-SEP-23, 15-JAN-24, 01-SEP-24) |

## Lessons learned

- `LEFT JOIN` keeps rows with no match, and `COUNT(column)` counts only real matches, so B2 shows courses with few enrollments correctly.
- `HAVING` filters groups after counting, `WHERE` filters rows before.
- A correlated subquery runs once per row of the outer query (D2, D3).
- `NOT IN` with a subquery is unsafe when the subquery can return NULL, so I added `WHERE course_id IS NOT NULL`.
- `RANK()` gives tied rows the same rank and then skips numbers (1, 1, 3).
- `CREATE VIEW` is DDL and commits the transaction automatically. Any UPDATE or DELETE that is still open becomes permanent, so ROLLBACK must run before any DDL.

## Challenges

- **C3 and C5 showed blank manager names.** I first used `NVL(m.first_name || ' ' || m.last_name, 'No Manager')`. In Oracle, `NULL || ' ' || NULL` gives a space, not NULL, so NVL never replaced it. I changed it to `CASE WHEN m.employee_id IS NULL THEN 'No Manager' ...`.
- **E1 failed** because the `advisor_id` column was already added during my first attempt in September. The statement is correct; the error only shows the column exists.
- **E2 became permanent by accident.** E2 and E3 change shared data used by my later assignments, so I wanted to undo them. But I ran E4 (`CREATE VIEW`) before my `ROLLBACK`, and the DDL committed the 5% raise. I checked with `AVG(salary)` for Engineering (113479.67 instead of 108075.87) and restored the original salaries with a flashback query (`SELECT ... AS OF TIMESTAMP`). An old class trigger, `TRG_UPDSALARY`, blocks salary decreases, so I disabled it for the restore and enabled it again. The average is back to 108075.87.
