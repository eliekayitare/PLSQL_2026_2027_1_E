



```markdown

\# Database Development with PL/SQL

\# Course Code: INSY 8311

\# Assignment 3: Cursors and Advanced Data Processing



\*\*Group Members:\*\* ONDO ABESSOLO Diamant Anthony (ID: 26237)  

\*\*Group Members:\*\* Abumukiza Leon Christian (ID: 26478)

\---



\## How to Run and Test the `.sql` File



Follow our steps to execute and test the PL/SQL script in your Oracle database (`XEPDB1`):



1\. \*\*to connect to the Database:\*\* Open Oracle SQL Developer or SQL\*Plus and connect to your lab database user schema on `XEPDB1`

2\. \*\*to enable server output:\*\* Run `set serveroutput on;` so that all `dbms\_output.put\_line` print statements display correctly in your console

3\. \*\*to execute the script:\*\* Open the `26237\_26478\_assignment3.sql` file, check the rubric-compliant section headers, and run the code blocks

4\. \*\*to ensure data safety:\*\* All data-modifying operations such as `UPDATE` and `DELETE` queries conclude with explicit `ROLLBACK` statements to keep the database clean



\---



\## Our explanations for question A1 and A2



\### Question A1: Graded Student Rankings

\* \*\*Student Count:\*\* This query returned \*\*28 students\*\* who met the criteria of having at least one graded course and an average score of 85 or above.



\### Question A2: Course Fill Rates Analysis

\* \*\*Explanation:\*\* This approach runs one query per course because the numeric `FOR` loop evaluates course IDs sequentially from 101 to 115, executing a standalone `SELECT INTO` statement inside every single loop iteration. An \*\*explicit cursor\*\* (or a \*\*cursor `FOR` loop\*\*) would do the same work much more efficiently by retrieving the required dataset in a single batched database round-trip.



```

