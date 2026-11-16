# Assignment 4 - PL/SQL Procedures and Functions

**Student:** Ngarambe Owen Bruno  
**Student ID:** 28038  
**Database:** Oracle XE 21c, XEPDB1, LECTURER account

## Files

- `01_setup_and_baseline.sql` - Creates the log objects and runs the baseline queries
- `02_functions.sql` - Contains the five helper functions
- `03_procedures.sql` - Contains the main registration procedures
- `04_batch_and_reports.sql` - Contains the GPA batch and course report procedures
- `05_registration_day_test.sql` - Runs the complete integration test and rollback
- `28038_ngarambe_owen_bruno_assignment4.pdf` - Report with the code and test screenshots

## Setup

I connected to the LECTURER account in XEPDB1. I enabled server output before running the PL/SQL tests:

```sql
SET SERVEROUTPUT ON SIZE UNLIMITED;
```

## How to run the work

1. Open the five SQL files in Oracle SQL Developer.
2. Select the LECTURER connection.
3. Run the files in number order, starting with `01_setup_and_baseline.sql`.
4. Use F5 when running a full script and check the Script Output window.
5. Run `05_registration_day_test.sql` last because it depends on all the other objects.
6. The final test uses ROLLBACK, so the temporary test changes are not saved.

## How the module is organised

The first file prepares the log table and records the starting state of the database. The second and third files create the functions and procedures used by the Registrar Module. The fourth file handles batch GPA processing and reports, while the last file tests everything together.

## Design decisions

- `fn_can_enroll` returns `VARCHAR2` instead of `BOOLEAN` so that it can be called from a SQL statement and return a clear reason.
- The helper functions only read data and do not make changes.
- The procedures return messages through OUT parameters so the result can be displayed during testing.
- Logging is kept in one procedure to avoid repeating the same INSERT code.
- The integration test uses ROLLBACK to leave the database in its original state.

## What I tested

- The five helper functions returned the expected student, grade, average and enrollment information.
- The procedures enrolled students, recorded scores and recalculated GPA values.
- Invalid students, courses, scores and enrollment requests were rejected with clear messages.
- The batch procedures processed several students and produced department course reports.
- All five functions and seven procedures had a VALID status.
- After ROLLBACK, the enrollment count returned to 75 and the test log contained zero rows.

## What I learned

- Functions can be used directly inside SQL when they return an SQL data type.
- Procedures can use IN, OUT and IN OUT parameters for different purposes.
- Cursor loops are useful when several rows need the same processing.
- Transactions make it possible to test changes and undo them safely.

## Challenge I faced

The main challenge was running the correct section in SQL Developer because some tests depended on objects created earlier. I solved it by running the files in number order and checking every output before continuing. I also had to make sure the complete PL/SQL block and its final slash were included when I used F5.
