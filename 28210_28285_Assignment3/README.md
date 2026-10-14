# PL/SQL Assignment 3

**Student 1:** IZERE UMWALI Christa | ID: 28285  
**Student 2:** RWANGABWOBA IGIRANEZA Marie Paul | ID: 28210  
**Branch:** 28285_28210_assignment3

## Steps to Run the .sql File
1. Open Oracle SQL Developer and connect to the XEPDB1 database as the `lecturer` user.
2. Open a new worksheet.
3. Run `SET SERVEROUTPUT ON;` to enable the output display.
4. Copy and paste each task block (A1 to G1) into the worksheet.
5. Highlight the block you want to test and press `Ctrl + Enter` (or F5) to run it.
6. Check the "Script Output" tab to see the `DBMS_OUTPUT` results.

## Approach Used
* **Section A:** We started by writing a plain SQL query and a PL/SQL block using a numeric FOR loop to handle aggregates and fill rates.
* **Section B:** We used implicit cursors with SQL attributes (`SQL%FOUND`, `SQL%ROWCOUNT`, `SQL%NOTFOUND`) for tasks B1 and B2.
* **Section C:** We implemented explicit cursors with the classic `OPEN-FETCH-CLOSE` cycle for tasks C1 and C2 to monitor states like `%ISOPEN` and `%ROWCOUNT`.
* **Section D:** We utilized cursor FOR loops with parameters for tasks D1 and D2 to handle course rosters and department cross-references.
* **Section E:** We used a `SYS_REFCURSOR` variable for task E1 to run different report types dynamically through a single loop structure.
* **Section F:** We applied the `FOR UPDATE` clause with `WHERE CURRENT OF` for task F1 to securely lock and modify data inside a loop.
* **Section G:** We combined all these core cursor concepts into a single comprehensive performance report for task G1.
* *Note:* We made sure to use `ROLLBACK` for all data-changing tasks (B1, B2, F1) as required by the ground rules.