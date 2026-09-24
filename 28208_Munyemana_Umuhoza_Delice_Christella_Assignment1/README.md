# How to Run These Queries

This file contains all my answers for Sections A through F. Here's how I ran them, step by step.

## 1. What you need

- Access to an Oracle database (I used SQL Developer)
- The following tables already created and populated: `students`, `courses`, `enrollments`, `employees`, `departments`

## 2. Before running anything

Run a quick `describe` on each table first, just to confirm the column names actually match what the queries expect:

```sql
describe students;
describe courses;
describe enrollments;
describe employees;
describe departments;
```

If any column name is different in your version of the database, the queries will throw an `ORA-00904: invalid identifier` error. If that happens, just swap in the real column name in that one query.

## 3. Running order

Go through the file **top to bottom, in order**, since some sections build on earlier ones:

- **Sections A - D** are all plain `SELECT` statements. These are completely safe to run as many times as you want, in any order, since they don't change any data.
- **Section E** changes actual data, so it needs more care:
  - **E1** adds a new column (`advisor_id`) to `students`. Run this once.
  - **E2** raises salaries by 5%. **Only run this once.** Running it more than once will keep adding another 5% on top each time, which will give the wrong result. If you're not sure whether you already ran it, check with a plain `SELECT` first before running the `UPDATE` again.
  - **E3** has two parts: a `SELECT` to check which rows would be affected, then the matching `DELETE`. Always run the `SELECT` first to see what will be removed before running the `DELETE`.
  - **E4** creates a view (`honor_roll`), then checks it with a `SELECT`. If you need to recreate the view later, drop it first with `drop view honor_roll;`, then run the `create view` again.
- **Section F** is a plain `SELECT` with a window function, safe to run any time.

## 4. If something goes wrong with UPDATE or DELETE

If you accidentally run `E2` or `E3` more than once and the numbers look off:

- If you haven't typed `commit` yet, run:
  ```sql
  rollback;
  ```
  This undoes any changes made in the current session and puts the data back to how it was.
- If you already committed, `rollback` won't help anymore, and the change would need to be fixed manually.

## 5. Quick summary of what each section does

| Section | What it covers |
|---|---|
| A | Filtering, sorting, and CASE expressions |
| B | Aggregates, GROUP BY, and HAVING |
| C | Joins (inner, left, and self joins) |
| D | Subqueries (nested and correlated) |
| E | ALTER TABLE, UPDATE, DELETE, and CREATE VIEW |
| F | Window functions (RANK) |

