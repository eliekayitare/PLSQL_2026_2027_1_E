NAMES: MUHIRE Daddy 29637
       HIRWA IMANZI Kelly 29567

PL/SQL ASSIGNMENT 3 Cursors and Advanced Data Processing



Below are some steps we found that are more important when you're running our queries:


Step 1: Prep your workspace
Open your database software (like Oracle SQL Developer), connect to your specific database account, and open a blank SQL worksheet.

Step 2: Turn on the console output
Before doing anything else, type set serveroutput on ; and run it. If you skip this, none of the text messages from the PL/SQL blocks will actually print to your screen.

Step 3: Run the plain SQL (Task A1)
Task A1 is just a standard SQL query. Highlight the whole SELECT statement, hit the "Run" play button, and look at the standard data grid at the bottom to see your ranked students.

Step 4: Run the PL/SQL blocks (Tasks A2 through G1)
For all the other tasks, highlight the entire chunk of code starting from DECLARE or BEGIN all the way down to the / at the very end. Hit run, and then open your "Script Output" or "DBMS Output" panel to read the formatted reports and messages.

Step 5: Watch out for data changes
Tasks B1, B2, and F1 actually modify or delete data. We safely put a ROLLBACK; command at the end of those scripts so they automatically undo their own changes. This lets you test them safely without permanently messing up your lab data. 

And the most important thing to remember when you start to run the sql queries you have to set serveroutput on first 



For those who are new to this do these first :

## How to Run
1. Connect to XEPDB1 as the lecturer user in SQL Developer (or sqlplus).
2. Run: SET SERVEROUTPUT ON;
3. Open 29567_29637_assignment3.sql.
4. Run each block individually (Cmd+Enter), in order, Task A1 through G1.
5. For Section E (E1), change the v_report variable value and re-run to see all four cases (HONOURS, PROBATION, NEW_INTAKE, and an invalid value).
6. Tasks B1, B2, and F1 modify data temporarily but end in ROLLBACK, so the database is unchanged after running them.
 That's all in few 