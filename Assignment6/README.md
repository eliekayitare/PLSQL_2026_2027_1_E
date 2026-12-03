# Assignment 6 – Guarding the Registrar Data: Triggers

**SEBATWARE Bonny** | ID: 28321 | Group: E

---

## Files in this folder

| File | Phase | What it does |
|------|:-----:|--------------|
| `01_setup_and_baseline.sql` | 0 | Creates the ENROLLMENT_AUDIT table and ENROLLMENT_AUDIT_SEQ (only if they do not exist yet) and runs the three baseline queries: grade mismatches, courses over capacity, formatting problems. |
| `02_trg_support_pkg.sql` | 1 | Package with the error-code constants (-20101 to -20109), `raise_error` and maintenance mode, followed by a short test block. |
| `03_validation_triggers.sql` | 2 | The four BEFORE row-level triggers that check and clean data on STUDENTS, ENROLLMENTS and COURSES. |
| `04_audit_cascade_triggers.sql` | 3 | The audit trigger, the student status cascade, the capacity check (statement level) and the maintenance-mode trigger. |
| `05_report_pkg_audit.sql` | 4 | Re-creates `report_pkg` from Assignment 5 with the new `audit_report` procedure, followed by a short test. |
| `06_go_live_test.sql` | 5 | Go-Live test G1 to G18 using plain INSERT, UPDATE and DELETE. Ends with ROLLBACK, so the data is not changed. |
| `07_trigger_management.sql` | 5 | Lists the triggers, disables and enables the audit trigger, checks that everything is VALID and ENABLED, and runs the baseline queries again. |
| `28321_bonny_sebatware_assignment6.pdf` | – | Report with the code, screenshots and the Go-Live test results. |

## How to run

1. Connect to the database in SQL Developer or VS Code (Oracle Developer Tools) as the `lecturer` user, Service Name `XEPDB1`.
2. The STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES and DEPARTMENTS tables must exist, and the Assignment 5 packages (`reg_constants_pkg`, `reg_util_pkg`, `registrar_pkg`, `report_pkg`) must be VALID, because the triggers use them.
3. Open the files **in order, 01 to 07**, and press **F5** (Run Script) in each one. The order matters: the triggers in 03 and 04 need the package from 02.
4. Read the results in the **Script Output** tab. To run one query only, click inside it and press **Ctrl + Enter**; the result appears in the **Query Result** tab.
5. `06_go_live_test.sql` ends with ROLLBACK and can be run again. Do not add a COMMIT, otherwise the next run will give different results.
6. Run `07_trigger_management.sql` only after the Go-Live test, never in the middle of it (see Question 2).

If the data was changed by earlier tests, reset it with `Assignment1/Additional SETUPS/28321_bonny_sebatware_reset.sql` and `28321_bonny_sebatware_setup.sql`, then run the Assignment 5 packages and files 01 to 05 again. It also helped me when I got some errors.

---

## README Questions

### Question 1 – Phase 3: Mutating Table Problem

I first tried to check course capacity inside `trg_enrollments_before_insert`. When I tested it using an INSERT ... SELECT statement, Oracle returned ORA-04091: table ENROLLMENTS is mutating.

This happened because the row-level trigger was trying to read the same table while Oracle was still inserting records into it. I solved this by moving the capacity check to an AFTER STATEMENT trigger. It runs after the entire statement finishes, allowing Oracle to safely check the final number of active enrollments.

### Question 2 – Phase 5: ALTER TRIGGER and DDL

ALTER TRIGGER is a DDL statement because it changes a database object. Oracle automatically commits the current transaction before executing DDL and commits again afterward.

This means any uncommitted changes would become permanent and could no longer be undone using ROLLBACK. I therefore kept trigger management in a separate script (`07_trigger_management.sql`) instead of including it in the Go-Live test. This allows all test changes to remain within one transaction and be properly rolled back at the end.

### Question 3 – Phase 5: Redundant Checks in registrar_pkg

In my Assignment 5 `registrar_pkg`, the `can_enroll` function checks whether a student is Active (R3), whether a course has available seats (R4), and whether a student meets the minimum GPA for 500-level courses (R11).

These checks are now also handled by database triggers. Although they are technically redundant for data protection, I decided to keep them. They allow the application to reject invalid enrollment requests early, record them in REGISTRAR_LOG, and update session counters.

The triggers provide an additional layer of protection when someone changes the tables directly without using the package.

The only disadvantage is maintaining the same rules in two places, but this approach provides both application-level validation and database-level security.
