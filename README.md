# PL/SQL Assignment 1 — SQL Queries and Database Operations

**Name:** Mazimpaka Ikirezi Ora Lesly  
**ID:** 27802  
**Date:** 22nd September 2026  
**Course:** Database Development with PL/SQL

## 1. Introduction

This assignment was completed as part of the Database Development with PL/SQL course. It focuses on writing and executing SQL queries using Oracle Database.

The assignment covers filtering and sorting, expressions, aggregation and grouping, joins, subqueries, data definition and manipulation, views, and a bonus window-function question.

I worked through the questions section by section and tested the queries in Oracle SQL Developer. I also paid special attention to the queries in Section E because some of them change the database.

## 2. Database Environment

The assignment was tested using:

- **Database:** Oracle Database
- **Tool:** Oracle SQL Developer
- **Connection:** lecturer
- **Service/PDB:** XEPDB1

The main tables used are `STUDENTS`, `COURSES`, `ENROLLMENTS`, `EMPLOYEES`, and `DEPARTMENTS`.

## 3. How to Run the SQL Queries

1. Open Oracle SQL Developer.
2. Connect using the `lecturer` connection and `XEPDB1`.
3. Open a SQL Worksheet.
4. Verify the tables:

```sql
SELECT table_name
FROM user_tables
ORDER BY table_name;
```

5. Open the assignment SQL file.
6. Run the queries section by section rather than running everything blindly at once.
7. Run Sections A–D first.
8. Handle Section E carefully because it contains commands that can change the database.
9. For E1, check whether `ADVISOR_ID` and its foreign-key constraint already exist. In my testing, they already existed, so Oracle returned ORA-01430 and ORA-02275 when I tried to add them again. I therefore did not recreate them.
10. For E2, run the UPDATE and COMMIT once.
11. For E3, run the SELECT first and check the affected rows before running the DELETE.
12. For E4, create the `HONOR_ROLL` view and then run the verification SELECT.
13. Finally, run F1, the bonus `RANK()` query.

Recommended order:

```text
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

## 4. Sections A–D

### Section A — Filtering, Sorting and Expressions

- **A1:** Filters students with a GPA of 3.5 or higher and sorts them from highest to lowest GPA.
- **A2:** Finds Computer Science courses carrying 4 credits.
- **A3:** Uses `CASE` to classify students according to GPA.
- **A4:** Finds students using the `email.com` domain who enrolled from January 1, 2024 onward.

### Section B — Aggregation and Grouping

- **B1:** Calculates average salary for each department.
- **B2:** Counts enrollments for every course, including courses with zero enrollments.
- **B3:** Uses `HAVING` to find courses with more than five enrollments.
- **B4:** Calculates each student's average enrollment score.
- **B5:** Finds the maximum, minimum and average GPA.

### Section C — Joins

- **C1:** Joins students, enrollments and courses.
- **C2:** Uses a left join to display courses with department budgets.
- **C3:** Uses a self-join to display employees and their managers.
- **C4:** Uses a left join to find students with no enrollments.
- **C5:** Displays departments, managers and employee counts.

### Section D — Subqueries

- **D1:** Uses nested subqueries to find students enrolled in CS202.
- **D2:** Uses a correlated subquery to compare course averages with the overall average.
- **D3:** Uses a correlated subquery to find the highest-paid employee in each department.
- **D4:** Uses `IN` with a subquery and `MINUS` to find courses with no enrollments.

## 5. Section E — Data Definition and Manipulation

Section E should be handled carefully because these commands can change the database.

### E1 — Advisor Column and Foreign Key

The intended operation was to add `advisor_id` to `STUDENTS` and create a foreign key referencing `EMPLOYEES.employee_id`.

When I tested E1, Oracle returned:

```text
ORA-01430: column being added already exists in table
```

and:

```text
ORA-02275: such a referential constraint already exists in the table
```

After checking the errors, I understood that the column and foreign-key constraint had already been created in the database. Therefore, I did not try to create the same objects again.

### E2 — Salary Update

This query increases the salary of employees in Engineering by 5%. It should be run carefully because it changes stored data.

```sql
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';

COMMIT;
```

### E3 — Delete

For E3, the SELECT statement should be run first:

```sql
SELECT *
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;
```

The returned rows should be checked before executing the DELETE.

After verification:

```sql
DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

COMMIT;
```

### E4 — Honor Roll View

The `HONOR_ROLL` view contains students whose GPA is 3.7 or above.

It can be verified with:

```sql
SELECT *
FROM honor_roll
ORDER BY gpa DESC;
```

## 6. Section F — Bonus

The bonus question uses the `RANK()` window function to rank students by GPA within each `enrollment_date` group.

```sql
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date,
       gpa,
       RANK() OVER (
           PARTITION BY enrollment_date
           ORDER BY gpa DESC
       ) AS gpa_rank
FROM students
ORDER BY enrollment_date, gpa_rank;
```

## 7. Important Notes

- Each query in the SQL file has a comment explaining what it does.
- Sections A–D and F are mainly read-only queries.
- Section E contains statements that can modify the database.
- E3 should always be checked with the SELECT statement before running the DELETE.
- E1 should not be repeated if `advisor_id` and its foreign-key constraint already exist.

## 8. Testing Experience

I worked through the assignment section by section instead of assuming every query would work immediately.

One of the challenges I experienced was getting the Oracle environment ready and working correctly. I also had to deal with Oracle errors when I reached E1. At first, the errors looked like a problem with the SQL, but after looking at what Oracle was reporting, I understood that the requested column and foreign-key constraint already existed.

This helped me understand that when working with a database, it is important to check the current database structure before creating or changing objects.

## 9. Conclusion

This assignment helped me improve my understanding of SQL and how different SQL techniques are used to solve database problems.

I gained more experience with filtering, sorting, aggregate functions, grouping, joins, subqueries, views, updates, deletes and window functions. I also learned that database-changing commands need to be handled carefully and that Oracle error messages can provide useful information about the current state of the database.

With more time, I would test every query on a clean copy of the database, record the exact results and row counts for each question, and include screenshots of successful executions. I would also spend more time comparing alternative SQL solutions so that I could understand not only how to write the queries, but also why one approach may be preferable to another.

---

**Student:** Mazimpaka Ikirezi Ora Lesly  
**ID:** 27802  
**Course:** Database Development with PL/SQL  
**Date:** 22nd September 2026
