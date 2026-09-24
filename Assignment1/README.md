# Assignment 1 — SQL Queries Run Guide

**Student:** Regis Ikaze (Student ID: 28757)  
**Course:** INSY 8311 — Database Development with PL/SQL  
**Script:** `28757_ikaze_regis_assignment1.sql`

This README explains how to set up the environment and run the SQL script end to end. It assumes Oracle Database 21c XE and Oracle SQL Developer are already installed, and that the `students`, `courses`, `enrollments`, `employees`, and `departments` tables have already been created and populated (that setup was part of a previous practical, not this assignment).

---

## 1. Prerequisites

Before you start, make sure you have:

- **Oracle Database 21c Express Edition** installed and running (the `XEPDB1` pluggable database should be available).
- **Oracle SQL Developer** installed (any recent version — this assignment was tested on 26.2).
- **A database connection** to `XEPDB1` with a user that has permission to run `select`, `insert`, `update`, `delete`, `alter`, `create view`, and `create sequence`.
- **The five tables already populated** — `students`, `courses`, `enrollments`, `employees`, `departments` — with the sample data used in the course.

If any of the above is missing, stop here and set it up first. The script will fail on almost every query without the tables.

---

## 2. Files in this folder

- `28757_ikaze_regis_assignment1.sql` — the full SQL script containing all queries from Sections A through F.
- `README.md` — this file.
- `Assignment1_Report.pdf` (or `.docx`) — the reflective report on the assignment.

---

## 3. Opening the script

1. Launch **Oracle SQL Developer**.
2. In the **Connections** panel on the left, double-click your connection to `XEPDB1`. You should see the schema objects expand underneath — tables, views, and so on.
3. Open the SQL worksheet: **File → Open**, then navigate to `28757_ikaze_regis_assignment1.sql` and open it. It will appear in a new worksheet tab.

---

## 4. How to run the script

There are two ways to run SQL in SQL Developer, and they behave differently with respect to transactions. Read both before choosing.

### Option A — Run statement by statement (recommended)

Place your cursor inside the query you want to run, then press **Ctrl + Enter** (or click the green play arrow).

- This runs *only the statement your cursor is in*.
- The result appears in the **Query Result** panel below.
- Changes from `update` and `delete` are **committed automatically** in this mode.

Use this when you want to run one query at a time and inspect its output — which is how the script is meant to be used for Sections A through D.

### Option B — Run the whole script at once

Press **F5** (or click the Run Script icon).

- This runs *every statement in the file* in order.
- Output goes to the **Script Output** panel.
- In this mode, transactions are **not committed automatically** — you need to run `commit;` explicitly after any `update` or `delete`.

Use this when you want to verify the whole script runs cleanly from top to bottom.

⚠️ **Do not use F5 until you have read Section 6 below.** Running the whole script in one go includes the destructive DML in Section E, and if anything is off you'll want the chance to roll back.

---

## 5. Order of execution matters

Some tasks depend on earlier ones, or on state that earlier tasks change. Run the script **top to bottom, in order**. Specific dependencies to be aware of:

- **E1 (`alter table`) must be run before anything that references `advisor_id`.** Currently no other task references it, but the column must exist before E1's own SELECT checks.
- **E2 (`update`) changes the `employees` table.** If you re-run earlier sections after E2, you'll be working with post-raise salaries. Re-run E2's preview SELECT to see the current state if in doubt.
- **E3 (`delete`) removes 5 enrollment rows.** This affects any subsequent query that counts enrollments — B2, B3, B4, C1, C4, C5, D2, and D4 will all see fewer rows after E3 runs. If you want to reproduce the exact outputs from the report, run Sections A–D **before** E3.
- **E4 (`create or replace view`) must be run before the check query.** It's already in the correct order in the script.

The safest way to reproduce the exact outputs from the report is to run sections in order A → B → C → D → E → F, checking the output of each query against the expected row counts in Section 7 below.

---

## 6. Handling the destructive statements (E2 and E3)

E2 and E3 both change data. To run them safely:

### E2 — UPDATE (raises Engineering salaries by 5%)

1. Run the preview SELECT at the top of E2 first:
   ```sql
   select employee_id, first_name, last_name, salary, salary * 1.05 as new_salary
   from employees
   where department = 'Engineering'
   order by employee_id;
   ```
   You should see 6 rows with the new salary column showing each salary × 1.05.

2. Run the `update` statement.
3. Run the verification SELECT immediately below it — the salaries should now match what the preview showed as `new_salary`.
4. Run `commit;` to make the change permanent.

### E3 — DELETE (removes 5 enrollments)

1. Run the preview SELECT:
   ```sql
   select enrollment_id, student_id, course_id, grade, score, status
   from enrollments
   where status = 'Active'
   and grade = 'C'
   and score < 73;
   ```
   You should see exactly 5 rows.

2. Run the `delete` statement. You should get the message `5 rows deleted.`
3. **Do not commit yet.** Run a count query to confirm the total enrollment count dropped from 75 to 70:
   ```sql
   select count(*) from enrollments;
   ```
4. Only after seeing 70, run `commit;`.

If the delete count is anything other than 5, **run `rollback;` immediately** — the transaction is still open and the change can be reversed.

---

## 7. Expected output per section

If you're running the script to verify it works, here are the expected row counts. If any of these are off, something is wrong — check the preceding section.

| Task | Expected rows | Notes |
|------|---------------|-------|
| A1   | 25            | GPA ≥ 3.5 |
| A2   | 5             | CS courses with 4 credits |
| A3   | 50            | One per student |
| A4   | 25            | email.com domain, enrolled ≥ 2024-01-01 |
| B1   | 6             | One extra group due to the `'ComputerScience'` data quirk (see Section 8) |
| B2   | 15            | One per course |
| B3   | 5             | Courses with > 5 enrollments |
| B4   | 50            | One per student |
| B5   | 1             | Single summary row |
| C1   | 75            | One per enrollment (before E3 runs) |
| C2   | 15            | One per course |
| C3   | 40            | One per employee |
| C4   | 0             | Every student has at least one enrollment — empty result is correct |
| C5   | 6             | One per department |
| D1   | 10            | Students enrolled in CS202 |
| D2   | 9             | Courses above the global average score |
| D3   | 6             | One extra row due to the `'ComputerScience'` quirk |
| D4   | 0             | Every course has at least one enrollment — empty result is correct |
| E1   | —             | DDL statement — check for `Table STUDENTS altered.` |
| E2   | —             | DML — check for `6 rows updated.` |
| E3   | —             | DML — check for `5 rows deleted.` |
| E4   | 17            | View `honor_roll` — students with GPA ≥ 3.7 |
| F1   | 50            | Every student, with rank |

---

## 8. Known data quirks

Two things to be aware of when reading the output:

### The `'ComputerScience'` (no space) row

One row in `employees.department` reads `'ComputerScience'` — no space — while everywhere else uses `'Computer Science'` with a space. Because Oracle string comparison is exact, this value behaves as a distinct department.

Effects:
- **B1** returns 6 groups instead of 5 — the mismatched value forms its own group.
- **C5** shows Computer Science with a count of 15 instead of 16 — the mismatched row doesn't match `departments.department_name` and is excluded from the join.
- **D3** returns 6 rows instead of 5 — the mismatched row becomes its own single-person "department" for the correlated max check.

Per the lecturer's instruction, the data is intentionally left as-is. This is documented in the report as a demonstration of SQL's exact-match behaviour rather than a bug in the queries.

### Empty result sets in C4 and D4

Both C4 and D4 return 0 rows, which is the **correct** answer, not a query failure:

- **C4** finds students with no enrollments — none exist in the data.
- **D4** finds courses with no enrollments — none exist in the data.

To verify this on your own, run:
```sql
select count(distinct student_id) from enrollments;   -- should return 50
select count(*) from students;                        -- should return 50

select count(distinct course_id) from enrollments;    -- should return 15
select count(*) from courses;                         -- should return 15
```

If both pairs match, the empty results are correct.

---

## 9. Reverting changes

If you need to reset the database to its pre-assignment state:

- **E1's `alter table`** cannot be easily undone without dropping the column (`alter table students drop column advisor_id;`), which would require `advisor_id` to be unused elsewhere. Simply leaving the column in place is usually fine.
- **E2's `update`** can be reversed by running the inverse:
  ```sql
  update employees set salary = salary / 1.05 where department = 'Engineering';
  commit;
  ```
- **E3's `delete`** cannot be undone with SQL — the deleted rows would need to be re-inserted manually. This is why the preview-and-verify workflow in Section 6 matters.
- **E4's view** can be dropped with `drop view honor_roll;` if needed.

---

## 10. Contact

If anything in this guide is unclear or doesn't match what you see when running the script, contact the student at their AUCA email address. The report PDF that accompanies this file documents the reasoning and observations behind each query.
