# Assignment 4: The AUCA Registrar Module

[View Assignment 4 on GitHub](https://github.com/eliekayitare/PLSQL_2026_2027_1_E/tree/26478_Leon_Christian_Assignment4/26478_Leon_Christian_Assignment4)

| Report detail | Value |
| --- | --- |
| Student Name | Leon Christian |
| Student ID | 26478 |
| Branch | `26478_Leon_Christian_Assignment4` |
| Course | INSY 8311 - Database Development with PL/SQL |

---

## Assignment Overview

Assignment 4 develops a PL/SQL registrar module for the AUCA database. The
module validates student enrollment requests, records and grades scores,
recalculates GPAs, writes audit logs, and reports course performance.

The implementation demonstrates:

- Helper functions for enrollment rules, grades, seat availability, and student
  data.
- Procedures for enrollment, score recording, score rounding, and GPA updates.
- Audit logging through `REGISTRAR_LOG` and `REGISTRAR_LOG_SEQ`.
- Cursor-based batch GPA processing and course performance reporting.
- Transaction-safe integration testing with rollback verification.

## Approach and Testing Process

The work is divided into five scripts, executed in order:

1. `01_setup_and_baseline.sql` creates the audit table and sequence and runs
   baseline queries.
2. `02_functions.sql` creates and verifies the helper functions.
3. `03_procedures.sql` creates and tests the core procedures.
4. `04_batch_and_reports.sql` creates and tests the batch GPA and course
   reporting procedures.
5. `05_registration_day_test.sql` runs the registration-day simulation.

The integration test records enrollment and log counts before it makes test
changes. At the end, it rolls back the transaction and compares the resulting
counts with those captured baselines. This avoids assuming a fixed number of
rows in the database.

## Challenges Faced

- **Missing course handling:** A course lookup can raise `NO_DATA_FOUND`.
  `fn_can_enroll` handles this case and returns `COURSE NOT FOUND` so the
  enrollment procedure can report a clear rejection.
- **Baseline count mismatch:** An earlier test expected 75 enrollments even
  though the database contained 70. The integration test now captures the
  starting count and checks rollback against that value.
- **Consistent test evidence:** Captured runs showed different outcomes for
  course 115 and the missing-course request. The final screenshots and results
  should come from one run of the current scripts.

## Lessons Learned

1. **SQL and PL/SQL types:** Returning a `VARCHAR2` status from
   `fn_can_enroll` allows it to be used in SQL queries; PL/SQL `BOOLEAN` values
   cannot be returned to a SQL query.
2. **Transaction ownership:** The calling block should control commit and
   rollback, rather than committing inside reusable procedures.
3. **Cursor choice:** Cursor `FOR` loops simplify ordinary iteration, while
   explicit cursors provide more control over fetch operations.
4. **Code reuse:** Shared functions such as `fn_seats_left` and
   `fn_letter_grade` keep business rules consistent across procedures.

## Files Submitted

1. [Assignment 4 PDF report](./26478_Leon_Christian_Assignment4/26478_Leon_Christian_assignment4.pdf)
2. [Setup and baseline script](./26478_Leon_Christian_Assignment4/01_setup_and_baseline.sql)
3. [Helper functions script](./26478_Leon_Christian_Assignment4/02_functions.sql)
4. [Core procedures script](./26478_Leon_Christian_Assignment4/03_procedures.sql)
5. [Batch processing and reports script](./26478_Leon_Christian_Assignment4/04_batch_and_reports.sql)
6. [Registration day test script](./26478_Leon_Christian_Assignment4/05_registration_day_test.sql)
7. [Screenshots](./26478_Leon_Christian_Assignment4/image/26478_Leon_Christian_assignment4/)