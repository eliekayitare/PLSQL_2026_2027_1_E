
**Student:** Manzi Kevin  
**Student ID:** 28242  
**Group:** E

---

## 1. Introduction

This assignment focuses on the fundamentals of PL/SQL programming using the Oracle database environment. The work builds on the SQL knowledge from Assignment 1 and introduces procedural programming concepts such as variables, `%TYPE`, `%ROWTYPE`, `SELECT INTO`, conditional statements, CASE expressions, and loops.

I completed the assignment using Oracle SQL Developer and tested the SQL and PL/SQL statements against the provided AUCA database schema. The results were checked through SQL Developer output before preparing the final report.

---

## 2. Objectives

The main objectives of this assignment were to:

- Review and apply SQL queries.
- Declare and initialize PL/SQL variables.
- Use `%TYPE` and `%ROWTYPE` for variables based on database columns and rows.
- Retrieve database values using `SELECT INTO`.
- Use `DBMS_OUTPUT.PUT_LINE` to display results.
- Apply `IF`, `ELSIF`, and `ELSE` conditions.
- Use simple and searched `CASE` statements.
- Implement `LOOP`, `WHILE`, and `FOR` loops.
- Combine different PL/SQL concepts in a practical challenge.
- Verify results using plain SQL.

---

## 3. Assignment Structure

The assignment was completed in the following sections:

### Section A – SQL Recap

This section revisited SQL concepts required for working with PL/SQL. I worked with:

- Department summary information.
- Employee counts and salary calculations.
- Department budgets.
- `GROUP BY` and `HAVING`.
- Aggregate functions such as `COUNT`, `SUM`, and `AVG`.

The queries were tested in Oracle SQL Developer and the resulting outputs were captured for the final report.

### Section B – Variables, `%TYPE`, `%ROWTYPE` and `DBMS_OUTPUT`

This section introduced PL/SQL variable handling.

I practiced:

- Declaring variables.
- Initializing variables.
- Using `VARCHAR2`, `NUMBER`, `DATE`, and `BOOLEAN`.
- Using `%TYPE` to derive variable data types from database columns.
- Using `%ROWTYPE` to represent complete database rows.
- Retrieving database information with `SELECT INTO`.
- Displaying results using `DBMS_OUTPUT.PUT_LINE`.

### Section C – IF / ELSIF / ELSE Conditions

This section focused on decision-making in PL/SQL.

I used conditional statements to:

- Classify employee commission profiles.
- Determine course enrollment status.
- Classify students according to age and enrollment information.
- Produce different messages depending on database values.

### Section D – CASE Statements and Expressions

This section focused on the use of CASE statements and expressions.

The tasks included:

- Converting numerical scores into letter grades.
- Comparing computed grades with stored grades.
- Classifying department funding status.
- Determining academic staff rank and promotion eligibility.

### Section E – Loops

This section introduced iterative processing in PL/SQL.

I practiced different loop structures to:

- Process multiple course registrations.
- Generate an employee salary report.
- Process student records and classify academic performance.
- Maintain counters and calculate totals and averages during processing.

### Section F – Combined Challenge

This section combined several PL/SQL concepts into one practical employee analysis.

The program retrieved employee information and used variables, calculations, conditions, and database queries to produce a detailed employee profile, including salary information, years of service, staff classification, proposed salary adjustment, and comparison with colleagues.

### Section G – SQL Verification

The final section used plain SQL to verify the salary analysis performed earlier.

The results were compared with the corresponding PL/SQL processing to confirm that the calculations were consistent.

---

## 4. Approach Used

I followed a step-by-step approach when completing the assignment.

First, I reviewed the requirements for each section and identified the PL/SQL construct that was required. I then wrote each query or anonymous PL/SQL block separately rather than combining unrelated tasks.

For database values, I used `SELECT INTO` where required and used `%TYPE` or `%ROWTYPE` when variables needed to be based on database columns or complete rows.

For conditional tasks, I used `IF`, `ELSIF`, and `ELSE` according to the required decision logic. For grading and classification tasks, I used CASE expressions where appropriate.

For loop-based tasks, I used the loop type requested by the assignment and displayed the required results using `DBMS_OUTPUT.PUT_LINE`.

After writing each task, I executed it in Oracle SQL Developer and checked the output. When the result was correct, I captured the output screenshot and included it in the PDF report.

---

## 5. Testing and Verification

All SQL and PL/SQL tasks were tested using Oracle SQL Developer.

Before executing the PL/SQL blocks, I enabled server output using:

```sql
SET SERVEROUTPUT ON