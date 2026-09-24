\# Assignment 1: SQL Mastery Report



\*\*Student Name:\*\* Daddy Muhire  

\*\*Student ID:\*\* 29637  

\*\*Course:\*\* INSY 8311 - Database Development with PL/SQL  

\*\*Branch:\*\* 29637\_daddy\_Muhire\_assignment1  



\---



\## 1. Environment \& Setup

All queries were tested and executed against the Oracle XEPDB1 database instance under the `lecturer` user account. The schema tables utilized include `STUDENTS`, `COURSES`, `ENROLLMENTS`, `EMPLOYEES`, and `DEPARTMENTS`.



\---



\## 2. Testing Process \& Results



\### Section A: Filtering, Sorting, and Expressions

\- \*\*A1:\*\* Filtered students with GPA >= 3.5 ordered by GPA descending.

\- \*\*A2:\*\* Retreived 4-credit courses for the Computer Science department.

\- \*\*A3:\*\* Applied a `CASE` expression categorizing GPAs into 'Honors', 'Good', and 'Probation'.

\- \*\*A4:\*\* Returned students with domain `@email.com` enrolled on or after 01-JAN-2024 sorted by date.



\### Section B: Aggregation and Grouping

\- \*\*B1:\*\* Computed rounded average employee salary per department ordered descending.

\- \*\*B2 \& B3:\*\* Grouped course enrollments using a `LEFT JOIN` for zero-enrollment courses and `HAVING` clause for courses exceeding 5 enrollments.

\- \*\*B4 \& B5:\*\* Summarized non-null enrollment scores per student and calculated overall min/max/average GPA.



\### Section C: Joins

\- \*\*C1 \& C2:\*\* Joined students, enrollments, and courses; performed a `LEFT JOIN` for department budgets.

\- \*\*C3:\*\* Self-joined `EMPLOYEES` to output manager names with `NVL` replacing NULLs with 'No Manager'.

\- \*\*C4 \& C5:\*\* Filtered un-enrolled students via outer join NULL matching and grouped department manager employee counts.



\### Section D: Subqueries

\- \*\*D1 \& D4:\*\* Resolved nested subqueries for CS202 enrollments and zero-enrollment courses using `IN` / `NOT IN`.

\- \*\*D2 \& D3:\*\* Utilized correlated subqueries for above-average course scores and top-paid employees per department.



\### Section E: Data Definition \& Manipulation

\- \*\*E1:\*\* Executed `ALTER TABLE` adding foreign key `advisor\_id` referencing `EMPLOYEES`.

\- \*\*E2:\*\* Executed `UPDATE` increasing Engineering employee salaries by 5%.

\- \*\*E3 Verification:\*\* 

&#x20; - Ran `SELECT \* FROM ENROLLMENTS WHERE status = 'Active' AND grade = 'C' AND score < 73;` to verify affected rows prior to removal.

&#x20; - Executed `DELETE` statement successfully.

\- \*\*E4:\*\* Created the `honor\_roll` view for GPA >= 3.7 and queried it using `SELECT \* FROM honor\_roll;`.



\### Section F: Bonus

\- \*\*F1:\*\* Used `RANK() OVER (PARTITION BY enrollment\_date ORDER BY gpa DESC)` to rank students within enrollment cohorts.

