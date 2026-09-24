# PLSQL_2026_2027_1_E 
# PL/SQL ASSIGNMENT 1

## Student Information

**Student Name:** Dushime Thecle Ragouel Adouel
**Student ID:** 27719
**Course:** PL/SQL / Database Programming
**Assignment:** Assignment 1

---

## Project Description

This repository contains the work completed for **PL/SQL Assignment 1**. The assignment demonstrates practical use of Oracle SQL and PL/SQL for querying data, modifying database structures, updating records, creating database objects, and working with relationships between tables.

The solutions were developed and tested using an Oracle database environment.

---

## Files Included

The project contains the following files:

| File                                                   | Description                                                                 |
| ------------------------------------------------------ | --------------------------------------------------------------------------- |
| `27719_Dushime_Thecle_Ragouel_Adouel_assignment1.docx` | Word document containing the assignment work and solutions                  |
| `27719_Dushime_Thecle_Ragouel_Adouel_assignment1.sql`  | SQL script containing the database commands used to complete the assignment |
| `README`                                               | Documentation describing the assignment and project files                   |

---

## Work Completed

The assignment includes practical database tasks such as:

* Retrieving information from database tables
* Filtering and sorting records
* Updating employee information
* Modifying existing table structures
* Adding columns and foreign-key relationships
* Working with student and enrollment data
* Finding students who have no enrollments
* Creating and querying database views
* Using aggregate functions
* Applying ranking/window functions
* Verifying database changes

---

## Database Objects

The main database objects involved in the assignment include:

* `STUDENTS`
* `EMPLOYEES`
* Enrollment-related tables
* Database views
* Primary-key and foreign-key relationships

---

## Example Database Modification

One of the tasks requires adding an advisor to the `STUDENTS` table and connecting it to the `EMPLOYEES` table.

```sql
ALTER TABLE students
ADD (
    advisor_id NUMBER,
    CONSTRAINT fk_students_advisor
    FOREIGN KEY (advisor_id)
    REFERENCES employees(employee_id)
);
```

---

## Salary Update

The assignment also includes updating salaries for employees belonging to the Engineering department.

```sql
UPDATE employees
SET salary = salary * 1.05
WHERE department_id IN (
    SELECT department_id
    FROM departments
    WHERE department_name = 'Engineering'
);
```

---

## Verification

SQL queries were used to confirm that the required operations were successfully performed.

For example:

```sql
SELECT *
FROM students;
```

The table structure can also be checked with:

```sql
DESC students;
```

---

## Execution Environment

The assignment was designed for an Oracle database environment and can be executed using tools such as:

* Oracle Database
* Oracle SQL Developer

The required database tables and appropriate user privileges must be available before executing the script.

---

## Notes

Database structure modifications such as `ALTER TABLE` may require the table to be free from active locks. If Oracle returns `ORA-00054`, the operation should be retried after releasing the lock or closing the session that is currently using the table.

---

## Submission Package

The complete submission consists of:

**Student:** Dushime Thecle Ragouel Adouel
**ID:** 27719

**Included files:**

1. `27719_Dushime_Thecle_Ragouel_Adouel_assignment1.docx`
2. `27719_Dushime_Thecle_Ragouel_Adouel_assignment1.sql`
3. `README`

---

## Conclusion

This assignment provides hands-on experience with Oracle SQL and PL/SQL operations. The completed work demonstrates the ability to query, modify, organize, and manage relational database information while applying constraints and other database features.

