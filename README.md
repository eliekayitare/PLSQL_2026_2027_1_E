# PLSQL_2026_2027_1_E 
# Assignment 1: SQL Mastery - Submission Report

**Student Name:** Leon Christian  
**Student ID:** 26478  
**Branch:** 26478_leon_christian_assignment1  
**Course:** INSY 8311 – Database Development with PL/SQL  
**Submission Date:** [INSERT DATE YOU SUBMITTED]  
**Deadline:** Sunday, 20 September 2026, 11:59 PM

---

## Overview

This assignment demonstrates my understanding of core SQL concepts including filtering, sorting, aggregation, joins, subqueries, DDL/DML operations, and window functions. All queries were tested against my local Oracle Database XE instance (XEPDB1) using the lecturer account with the schema containing:
- 50 students
- 15 courses
- ~90 enrollments
- 40 employees
- 6 departments

---

## Development Environment

- **Database:** Oracle Database 21c Express Edition (XEPDB1)
- **Client Tool:** VS Code with Database Client extension
- **Connection:** lecturer/AUCA2025@localhost:1521/XEPDB1
- **Operating System:** [INSERT YOUR OS - e.g., Windows 11]

---

## Testing Methodology

### How I Verified Each Query

For every query in this assignment, I followed this process:

1. **Wrote the SQL** in my `26478_leon_christian_assignment1.sql` file with explanatory comments
2. **Executed it in VS Code Database Client** against my lecturer schema
3. **Verified the output** by:
   - Checking the row count matched expectations
   - Spot-checking specific records against the base tables
   - Confirming sorting, filtering, and calculations were correct
4. **Took screenshots** of the results for the PDF report
5. **Documented observations** in my own words

### Example: Testing Query A1

When I tested the first query (students with GPA ≥ 3.5), I:
- Ran the SELECT statement and observed it returned [INSERT NUMBER] students
- Manually verified that Emma Davis appeared at the top with GPA 3.9
- Confirmed the ORDER BY gpa DESC sorted correctly from highest to lowest
- Cross-checked that no student with GPA below 3.5 appeared in the results

[CONTINUE WITH 2-3 MORE SPECIFIC EXAMPLES FROM DIFFERENT SECTIONS]

---

## Challenges Encountered

### Challenge 1: [DESCRIBE A REAL PROBLEM YOU HAD]
**Example:** "When I first wrote Query C3 (self-join for employee-manager), I kept getting duplicate rows. I realized I needed a LEFT JOIN instead of INNER JOIN to include employees with no manager, and I had to use NVL to replace NULL with 'No Manager'."

**How I solved it:** [EXPLAIN YOUR SOLUTION]

### Challenge 2: [ANOTHER REAL PROBLEM]
**Example:** "Query D2 (correlated subquery) was confusing at first because I didn't understand how the outer query's course_id was being passed to the inner query for each row."

**How I solved it:** [EXPLAIN HOW YOU FIGURED IT OUT]

[ADD 1-2 MORE REAL CHALLENGES YOU ACTUALLY FACED]

---

## What I Learned

1. **Aggregation vs. Filtering:** I learned the difference between WHERE (filters rows before grouping) and HAVING (filters after grouping). This was crucial for Query B3.

2. **JOIN Types:** Through testing Query C2 and C4, I understood when to use LEFT JOIN (keep all rows from left table) vs INNER JOIN (only matching rows).

3. **Correlated Subqueries:** Query D3 taught me that correlated subqueries execute once for each row in the outer query, which is different from independent subqueries.

4. **Window Functions:** The bonus query F1 showed me how PARTITION BY creates groups within which RANK() operates, resetting the rank for each partition.

[ADD 1-2 MORE THINGS YOU ACTUALLY LEARNED]

---

## Files Submitted

1. **26478_leon_christian_assignment1.sql** - Contains all SQL queries with comments explaining each approach
2. **26478_leon_christian_assignment1.pdf** - PDF report with screenshots of query results and verification steps
3. **readme.md** - This file describing my testing process and observations

---

## Verification Statement

I, **Leon Christian (Student ID: 26478)**, confirm that:

✓ All SQL queries in this submission are my own work  
✓ I tested each query against my own database instance  
✓ This README.md reflects my actual testing process and observations  
✓ I did not copy code or documentation from other students  
✓ I did not use AI tools to generate this report or SQL code  
✓ I understand the academic integrity policy and have complied with it

**Signature:** [TYPE YOUR NAME]  
**Date:** [INSERT DATE]

---

## Additional Notes

[Any other comments about your work, things you'd do differently, or aspects you're particularly proud of]
