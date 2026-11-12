# PLSQL_2026_2027_1_E 

## Phase 1: Helper Functions

Created and tested five helper functions:

1. fn_letter_grade
2. fn_student_name
3. fn_seats_left
4. fn_student_average
5. fn_can_enroll

All five functions were tested using a SELECT statement with real database records.

### Why fn_can_enroll returns VARCHAR2 instead of BOOLEAN

The function returns VARCHAR2 because it must provide readable results such as 'OK', 'STUDENT NOT FOUND', and 'COURSE FULL'.

In the Oracle SQL environment used for this assignment, a PL/SQL BOOLEAN function cannot be directly called in a SQL SELECT statement. Using VARCHAR2 allows the function to be called and tested directly in SQL.


If we tried to use a BOOLEAN-returning function in a SELECT statement, Oracle would reject the SQL statement because BOOLEAN is not supported as a SQL return type in the database environment used for this assignment.

