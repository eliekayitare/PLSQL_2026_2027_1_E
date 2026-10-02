NAMES: SHEMA CEDRIC
ID 29545

## Prerequisites & Database Setup
1. Check whether the **Oracle Database (XE / XEPDB1)** is running on your computer.
2. Start **Oracle SQL Developer** and log in to your database using the `lecturer` user (local system connection).
3. Check whether all the required sample schema tables (`STUDENTS`, `COURSES`, `ENROLLMENTS`, `EMPLOYEES`, `DEPARTMENTS`) are created and records are inserted into them.



## Technical Implementation & Design
* **Procedure-Based Control Flow & Iterations (Task E):** Employed a wide array of PL/SQL loop constructs (indefinite `LOOP` combined with `EXIT WHEN`, explicit cursor loops with `%FOUND`, and numerical `FOR` range loops) to accommodate business rules and iterative logic.
* **Advanced Exception Management:** Used local sub-blocks along with custom exception handlers (`NO_DATA_FOUND`, `ZERO_DIVIDE`, and validation-related exceptions) to trap and log run-time exceptions without stopping the batch script flow.
* **Data Structures & Fetching (Task F):** Leveraged record variables (%ROWTYPE) along with Oracle’s built-in date and string handling routines (`MONTHS_BETWEEN`, `CASE` statements), and implicit cursor processing to dynamically process executive employee summary profiles.
* **Improved Declarative SQL Queries (Task G):** Redesigned procedure-based cursor processing code into declarative SQL using conditional aggregation (CASE-WHEN) and other advanced SQL features.

---
## How to Run the SQL Script

### Technique #1: Running Statements Separately (For Testing Purpose)
1. Start **Oracle SQL Developer**.
2. Open the file `Assignment2/29545_SHEMA_CEDRIC_assignment2.sql`.
3. Choose your database connection from the connection drop-down menu in the top right part of the worksheet.
4. Make sure the DBMS Output is turned on by going to **View** -> **DBMS Output** and connecting your session by clicking the green `+` icon.
5. Highlight or put your cursor inside one of the PL/SQL blocks or SQL queries.
6. Execute your code using the keyboard shortcut `Ctrl + Enter` (or `Cmd + Enter` for Macs).
7. Look at the **DBMS Output** or **Query Result** window.

### Technique #2: Running the Whole Script At Once
1. Open the file `Assignment2/29545_SHEMA_CEDRIC_assignment2.sql` in Oracle SQL Developer.
2. Make sure there is `SET SERVEROUTPUT ON;` on the top of your script.
3. Hit **`F5`** key (or use the **Run Script** icon in the worksheet toolbar).
4. Watch out for the **Script Output** panel located at the bottom.
---
## Major Difficulties and Resolutions
1. **Unidentified Errors in Cursor State when Iterating through `WHILE` Loop:**
   * *Difficulty:* The need to check for cursor state information such as `%FOUND` prior to running an initial priming fetch resulted in cursor state error messages or skipped iterations.
   * *Resolution:* Applied direct controls on cursor state by ensuring that the cursor was open, ran an initial priming fetch prior to the `WHILE` loop and was refetched inside the loop body.

2. **Processing Missing Information Without Interrupting Execution:**
   * *Difficulty:* Queries on missing student IDs and non-existent zero enrollment course names resulted in default `NO_DATA_FOUND` exceptions which terminated the whole script execution.
   * *Resolution:* Applied `BEGIN...EXCEPTION...END` block in order to trap exceptions and enable further execution of other queries.

3. **Converting Complex Procedures' Output to SQL Output:**
   * *Difficulty:* Repeating the logic from complex procedure (conditional grades calculation and departments' salaries stats calculation for Task E2) in a single declarative SQL query for Task G1 without procedural variables.
   * *Resolution:* Used simple SQL aggregates combined with `CASE` expressions to compute identical statistics directly inside the SQL engine.

---
## Key Points About Execution
* **DBMS Output:** PL/SQL code blocks make use of `DBMS_OUTPUT.PUT_LINE` for generating output. Always ensure that you activate DBMS output prior to executing individual blocks.
* **Task E1 (LOOP):** This task makes use of exception handling explicitly (NO_DATA_FOUND). Please ensure that your test student IDs are present in the `STUDENTS` table.
* **Task E2 (WHILE Loop) & Task G1 (SQL Equivalent):** These two tasks have to perform the same function of retrieving Computer Science Department salary statistics. The output from Task G1 should be the same as the one from Task E2 for validation purposes.
* **Task E3 (FOR Loop):** Exception handling within nested blocks for invalid GPA range and work load of courses without stopping execution of the script.