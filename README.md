# How to Run My SQL Queries — INSY 8311 Assignment 1

## What This Is

I wrote this assignment against the `STUDENTS` / `COURSES` / `ENROLLMENTS` / `EMPLOYEES` / `DEPARTMENTS` schema that we set up earlier in the semester using the Oracle Database XE install guide. All of my queries live in `student_id_firstname_lastname_assignment1.sql`.

## Environment I Used

- Oracle Database XE (21c), pluggable database `XEPDB1`
- SQL Developer 26.2, connected as the `lecturer` user
- Same schema from the install guide: 50 students, 15 courses, ~90 enrollments, 40 employees, 6 departments

## Steps to Run My Queries

1. **Open SQL Developer and connect as `lecturer`.**
   I set this connection up earlier in the semester — hostname `localhost`, port `1521`, SID `XE`. If you're starting fresh, follow Part 1 of the install guide to create the `lecturer` user first, then create a connection with those same details.

2. Confirm the schema is actually there before running anything.**
   Before I touched my queries, I ran a quick sanity check:
   ```sql
   SELECT COUNT(*) FROM students;
   SELECT COUNT(*) FROM courses;
   SELECT COUNT(*) FROM enrollments;
   SELECT COUNT(*) FROM employees;
   SELECT COUNT(*) FROM departments;
   ```
   I expected 50, 15, ~90, 40, and 6 rows respectively — if any of those look way off, the schema didn't load correctly and I'd go back and re-run the install guide's Part 2 before continuing.

3. **Open `student_id_firstname_lastname_assignment1.sql` in a new worksheet.**

4. **Run it section by section, not all at once.**
   I went through Sections A through F one at a time — highlighting each block and running it with F5 — instead of running the whole file in one go. That made it much easier to catch a mistake right where it happened instead of digging through one giant output at the end.

5. **Be careful with Section E — it changes the schema and the data, so it isn't safe to blindly re-run.**
   - **E1** (`ALTER TABLE ... ADD advisor_id`) will throw `ORA-01430: column being added already exists in table` if you run it a second time — this actually happened to me when I accidentally re-ran the whole script. It's not a real error; it just means the column is already there. Running `DESC students;` and seeing `ADVISOR_ID` in the list confirms it's fine.
   - **E3** deletes rows. I ran the `SELECT` first, looked at the 5 rows it returned (all `status = 'Active'`, `grade = 'C'`, scores under 73), and only ran the `DELETE` once I was sure those were the right rows.
   - **E4** creates a view. If you re-run the script and `honor_roll` already exists, you'll need to `DROP VIEW honor_roll;` first, or change the statement to `CREATE OR REPLACE VIEW`.

6. **Run the bonus (F1) last.**
   It's a window function, so I ran it after everything else and double-checked that `RANK()` was grouping students by their enrollment date cohort and not ranking the whole class together.

## If You Want to Start From a Clean Slate

```sql
DROP TABLE enrollments CASCADE CONSTRAINTS;
DROP TABLE students CASCADE CONSTRAINTS;
DROP TABLE courses CASCADE CONSTRAINTS;
DROP TABLE employees CASCADE CONSTRAINTS;
DROP TABLE departments CASCADE CONSTRAINTS;
DROP VIEW honor_roll;
```
Then re-run the table creation script from the original install guide before running my Assignment 1 script again from the top.
