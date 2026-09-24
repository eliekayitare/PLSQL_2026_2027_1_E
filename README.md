# INSY 8311 – Assignment 1: SQL Mastery
## PostgreSQL 17 / pgAdmin 4

**Student:** Eloge Mugisha  
**Student ID:** 20251SEN009  
**Course:** INSY 8311 – Database Development with PL/SQL  
**Environment:** PostgreSQL 17 using pgAdmin 4

## 1. Project description

The original assignment was prepared for an Oracle-oriented SQL environment. This project adapts the SQL so that it can be executed and handled in PostgreSQL 17 through pgAdmin 4.

The conversion was selective. Standard SQL statements that PostgreSQL already supports were kept, while Oracle-specific or Oracle-oriented syntax was changed where necessary.

The completed SQL file includes the database setup/data and Sections A–F of the assignment.

## 2. Requirements

Install or have access to:

- PostgreSQL 17
- pgAdmin 4

The SQL file should be executed against a PostgreSQL database.

## 3. How to run the project

1. Start the PostgreSQL 17 server.
2. Open pgAdmin 4.
3. Connect to the PostgreSQL 17 server.
4. Create or select the database used for the assignment. The working database used during testing was `insy8311_db`.
5. Open **Query Tool** for that database.
6. Open `27210_Eloge_MUGISHA_Assignment_I_PostgreSQL.sql`.
7. Run the setup statements first so that the required tables, sequences, constraints, and sample data are created.
8. Run the assignment sections in order:
   - Section A – Filtering, Sorting, and Expressions
   - Section B – Aggregation and Grouping
   - Section C – Joins
   - Section D – Subqueries
   - Section E – Data Definition & Manipulation
   - Section F – Bonus
9. After each query, check the **Data Output**, **Messages**, and **Notifications** areas in pgAdmin 4 for the result.
10. For INSERT/UPDATE/DELETE/DDL statements, verify the result before moving to the next task.

## 4. Important execution notes

### Section E – E1

E1 adds `advisor_id` to `students` and creates a foreign key referencing `employees(employee_id)`.

Run both ALTER TABLE statements.

### Section E – E2

E2 increases salaries in the Engineering department by 5%.

The PostgreSQL query is:

```sql
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';

COMMIT;
```

### Section E – E3

E3 is destructive because it deletes rows.

First run the confirmation SELECT:

```sql
SELECT enrollment_id,
       student_id,
       course_id,
       grade,
       score,
       status
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;
```

Check the returned records.

Only after confirming the correct records should the DELETE be executed:

```sql
DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

COMMIT;
```

### Section E – E4

Create the view and then verify it:

```sql
SELECT * FROM honor_roll;
```

### Section F – F1

The bonus question uses:

```sql
DENSE_RANK() OVER (
    PARTITION BY enrollment_date
    ORDER BY gpa DESC
)
```

This ranks students separately inside each enrollment-date cohort.

## 5. Main Oracle-to-PostgreSQL conversions

The project used PostgreSQL-compatible alternatives where needed.

| Oracle-oriented syntax/concept | PostgreSQL version used |
|---|---|
| `NVL(expression, replacement)` | `COALESCE(expression, replacement)` |
| Oracle `NUMBER` for E1 | PostgreSQL `INTEGER` for `advisor_id` |
| `ALTER TABLE ... ADD (...)` style | PostgreSQL `ADD COLUMN` and `ADD CONSTRAINT` statements |
| Standard SELECT/JOIN/GROUP BY/HAVING/CASE/subquery syntax | Retained where PostgreSQL 17 supports it |
| `DENSE_RANK()` window function | Retained because PostgreSQL 17 supports it |

## 6. Notes about verification

The final-stage work was executed in pgAdmin 4 connected to PostgreSQL 17.

E3 was handled by checking the target rows with SELECT before DELETE. E4 was created and checked as a view. F1 was executed with `DENSE_RANK()` and returned the expected result set in pgAdmin.

## 7. Submission files

Recommended folder:

```text
INSY8311_Assignment1/
├── 27210_Eloge_MUGISHA_Assignment_I_PostgreSQL.sql
├── INSY8311_Assignment1_PostgreSQL_Report.pdf
└── README.md
```

The SQL file contains the executable PostgreSQL work. The PDF explains the approach, learning, challenges, and improvements. This README explains how to run the project.
