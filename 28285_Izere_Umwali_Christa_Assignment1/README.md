# Assignment 1: SQL Mastery

## Overview
This repository contains the solution for **Assignment 1: SQL Mastery** for the course **INSY 8311 - Database Development with PL/SQL** at the Adventist University of Central Africa (AUCA)[cite: 1]. The objective of this assignment is to demonstrate core relational database management, querying, joining, aggregation, filtering, and data definition/manipulation using plain SQL on an Oracle Database instance[cite: 1].

## Database Environment & Schema
* **Database Management System:** Oracle Database 21c Express Edition (XE)[cite: 1]
* **Client Tool:** Oracle SQL Developer[cite: 2]
* **Schema Entities:** `STUDENTS`, `COURSES`, `ENROLLMENTS`, `EMPLOYEES`, and `DEPARTMENTS`[cite: 1]

## Workflow & Approach
To complete this assignment, I followed a structured, incremental approach:
1. **Environment Verification & Setup:** Connected to the Oracle database using the dedicated `lecturer` user account in SQL Developer and verified the schema tables and sequences[cite: 2].
2. **Step-by-Step Query Development:** Developed and tested each section incrementally from Section A through Section F inside SQL Developer worksheets. 
3. **Validation & Testing:** Executed each query individually, checked the output logs and data grids to ensure that the correct number of columns, aliases, and filters were applied without hardcoding derived values.
4. **Documentation & Script Assembly:** Compiled all tested queries into a single well-commented `.sql` script file following the mandatory naming conventions.

## Structure of the Submission (`Assignment1` Folder)
* **`[student_id]_[firstname]_[lastname]_assignment1.sql`**: Contains all SQL solutions for Sections A to F, with each query preceded by explanatory comments.
* **`README.md`**: This documentation file outlining the methodology and structure.
* **`[student_id]_[firstname]_[lastname]_[assignment1].pdf`**: The testing and verification report capturing the execution steps and results from SQL Developer.

## Summary of Sections Covered
* **Section A:** Filtering, sorting, and conditional expressions using `WHERE`, `ORDER BY`, `LIKE`, and `CASE` statements.
* **Section B:** Data aggregation and group filtering utilizing `GROUP BY`, `HAVING`, and built-in functions like `AVG`, `SUM`, `MIN`, `MAX`, and `ROUND`.
* **Section C:** Multi-table relational queries using Inner Joins, Left Outer Joins, Self-Joins, and missing-side checks.
* **Section D:** Complex querying via subqueries, correlated subqueries, and `IN`/`NOT IN` operators.
* **Section E:** Data definition and manipulation (`ALTER TABLE`, `UPDATE`, `DELETE` with prior `SELECT` checks, and `CREATE VIEW`).
* **Section F (Bonus):** Advanced analytical window functions (`RANK()`) partitioned across enrollment cohorts.