# Assignment 3 - Cursors

INSY 8311 - Database Development with PL/SQL

Name: Obay Eljinaid

ID: 28801

## Files

- `28801_assignment3.sql` - my code for all tasks (A1 to G1)
- `28801_assignment3.pdf` - my report with the code and screenshots
- `README.md` - this file

## What you need

- Oracle XE with the XEPDB1 database
- The lab tables: STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, DEPARTMENTS
- SQL Developer

## How to run the file

1. Open SQL Developer.
2. Connect to XEPDB1 with the user that has the lab tables.
3. Click File > Open and choose `28801_assignment3.sql`.
4. Run this line first:

   ```sql
   SET SERVEROUTPUT ON
   ```

5. Press F5 to run all the file.
6. Look at the results in the Script Output tab.

To run only one task, select the block with the mouse and press F5.

## Notes

- B1, B2 and F1 change the data, but they end with ROLLBACK. So the tables do not change after you run the file.
- B2 is in the file two times. One time with course 999 and one time with course 105.
- E1 must be run 4 times. Change the word in this line each time:

  ```sql
  v_report   VARCHAR2(20) := 'HONOURS';
  ```

  Use `HONOURS`, then `PROBATION`, then `NEW_INTAKE`, then any other word like `XYZ`.

## A1 result

My query returned **28 students**.

## A2 answer

SELECT INTO can read only one row. So the loop must run a new query for every course from 101 to 115. This means many small queries, and that is slow.

A cursor FOR loop is better for this work. It runs one query for all the courses, and then the loop reads the rows one by one.
