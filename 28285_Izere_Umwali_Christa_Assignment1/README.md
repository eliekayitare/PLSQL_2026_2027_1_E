# Assignment 1: SQL Mastery

## Course Details
* **Course Code & Name:** INSY 8311 - Database Development with PL/SQL
* **Names: IZERE UMWALI Christa, ID: 28285

## Environment Setup
* **Database Management System:** Oracle Database 21c Express Edition (XE)
* **Development Tool:** Oracle SQL Developer
* **Schema Entities:** `STUDENTS`, `COURSES`, `ENROLLMENTS`, `EMPLOYEES`, and `DEPARTMENTS`

## Step-by-Step Guide to Run My SQL Queries
If you want to run or test my code, here are the simple steps you need to follow:

1. **Connect to the Database:**
   * Open **Oracle SQL Developer**.
   * Create a new connection using the `lecturer` account connected to the `XEPDB1` pluggable database (`Username: lecturer`, `Password: AUCA2025`, `Hostname: localhost`, `Port: 1521`, `Service name: XEPDB1`).
2. **Open a SQL Worksheet:**
   * Click on the green connection name in SQL Developer, then open a blank SQL worksheet.
3. **Execute the Script:**
   * Load or copy the contents of `28285_Izere_Umwali_Christa_Assignment1.sql` into your worksheet.
   * Highlight the section or queries you want to run, and click the **Run Statement** green play button (or press `Ctrl + Enter`). To run everything sequentially, you can use **Run Script** (`F5`).

## Methodology & Workflow
To complete this assignment, I followed these personal steps:
1. Set up and verified my connection to the Oracle Database using SQL Developer under the `lecturer` account on `XEPDB1`.
2. Ensured all schema tables, sequences, and sample data records were properly initialized.
3. Developed and tested each query section by section (from Section A through Section F) inside SQL Developer to verify correctness.
4. Checked that every query produced the required columns, proper formatting, and exact aliases without hardcoding derived values.
5. Organized all finalized and commented queries into the submission script.

## Structure of the `Assignment1` Folder
* **`28285_Izere_Umwali_Christa_Assignment1.sql`**: Contains all my tested SQL solutions for Sections A through F, with comments explaining each query.
* **`README.md`**: This overview and step-by-step execution guide.
* **`28285_Izere_Umwali_Christa_Assignment1.pdf`**: The testing report documenting my verification and execution results.

## Summary of Completed Tasks
* **Section A:** Filtering, sorting, and conditional expressions (`WHERE`, `ORDER BY`, `LIKE`, and `CASE`).
* **Section B:** Aggregation and group filtering using `GROUP BY`, `HAVING`, and built-in functions (`AVG`, `SUM`, `MIN`, `MAX`, `ROUND`).
* **Section C:** Relational joins including Inner Joins, Left Outer Joins, Self-Joins, and missing-side checks.
* **Section D:** Advanced querying via subqueries, correlated subqueries, and `IN`/`NOT IN` operators.
* **Section E:** Data definition and manipulation operations (`ALTER TABLE`, `UPDATE`, safe `DELETE` with prior `SELECT` verification, and `CREATE VIEW`).
* **Section F (Bonus):** Analytical window functions (`RANK()`) partitioned by enrollment date cohorts.