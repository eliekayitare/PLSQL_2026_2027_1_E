# Assignment 6 – Guarding the Registrar Data: Triggers

**Student:** Yousif AbuAlgasim  
**Student ID:** 27260  
**Course:** INSY 8311 – Database Development with PL/SQL  
**University:** Adventist University of Central Africa  
**Branch:** `27260_yousif_abualgasim_assignment6`

## Project overview

This assignment adds database-level protection to the AUCA Registrar schema. The triggers validate student and enrollment data, enforce course capacity and GPA rules, maintain an enrollment audit trail, cascade student status changes, and support maintenance mode.

## Files

| File | Purpose |
|---|---|
| `01_setup_and_baseline.sql` | Creates `ENROLLMENT_AUDIT` and its sequence; runs the three baseline queries. |
| `02_trg_support_pkg.sql` | Creates `TRG_SUPPORT_PKG` and tests its error codes and maintenance-mode state. |
| `03_validation_triggers.sql` | Creates the four BEFORE row-level validation triggers. |
| `04_audit_cascade_triggers.sql` | Creates audit, status-cascade, capacity and maintenance triggers. |
| `05_report_pkg_audit.sql` | Recreates `REPORT_PKG` with the public `AUDIT_REPORT` procedure. |
| `06_go_live_test.sql` | Runs the Go-Live tests in one transaction and rolls the changes back. |
| `07_trigger_management.sql` | Lists triggers, tests disabling/re-enabling the audit trigger, checks validity and reruns baseline queries. |

## Execution order

Run the SQL files in numerical order in the lecturer schema on `XEPDB1`. Use **Run Script (F5)**. Run the Go-Live script as one script because its tests share a transaction and finish with `ROLLBACK`.

## Observed Phase 0 baseline

- `ENROLLMENT_AUDIT` created successfully.
- `ENROLLMENT_AUDIT_SEQ` created successfully.
- Grade mismatch query: **13 rows**.
- Course capacity violations: **0 rows**.
- Student formatting issues: **0 rows**.

## Observed package and trigger compilation

- `TRG_SUPPORT_PKG` specification and body: **VALID**.
- `REPORT_PKG` specification and body: **VALID**.
- Four Phase 2 validation triggers: **VALID** and **ENABLED**.
- Four Phase 3 audit/cascade/statement-level triggers: **VALID** and **ENABLED**.
- Phase 5 management check showed all eight triggers **VALID** and **ENABLED**.

## Go-Live test results

All tests G1–G16 printed **PASS** in the observed run.

| Test | Observed result |
|---|---|
| G1 | 71 graded enrollment rows updated. |
| G2 | Name and email normalized to `Jane / Doe / jane.doe@email.com`; missing status defaulted to `Active`. |
| G3–G4 | Invalid student email/status rejected with `-20101`. |
| G5 | Enrollment created with current date and status `Active`. |
| G6 | 500-level enrollment with insufficient GPA rejected with `-20109`. |
| G7 | Student 1049 changed to Suspended; one Active enrollment changed to Dropped. |
| G8 | Enrollment for inactive student rejected with `-20102`. |
| G9 | Course 115 capacity changed to 3. |
| G10 | Over-capacity enrollment rejected with `-20103`. |
| G11 | Capacity below current Active enrollment count rejected with `-20107`. |
| G12 | Score 87.3 stored as 87.5 and grade B. |
| G13 | Score 105 rejected with `-20104`. |
| G14 | Direct grade-only change rejected with `-20105`. |
| G15 | Deleting a course with enrollments rejected with `-20106`. |
| G16 | Enrollment deletion during maintenance mode rejected with `-20108`. |
| G17 | Audit totals: **I = 1, U = 73, D = 0**. |
| G18 | After rollback: **75 enrollments**, **50 students**, course 115 capacity **35**, audit rows **0**, student 1049 **Active**. |

## Trigger management results

- Eight triggers were listed and all were enabled.
- `TRG_ENROLLMENTS_AUDIT` was disabled successfully.
- Updating enrollment 1 while the audit trigger was disabled wrote no audit row.
- The transaction was rolled back and the audit trigger was enabled again.
- The final object check showed the package and all eight triggers as VALID; all triggers were ENABLED.
- The three Phase 0 baseline queries returned 13 grade mismatches, no capacity violations and no formatting issues.

## README questions

### Question 1 – Why the capacity check belongs in a statement-level trigger

A row-level trigger runs while Oracle is changing individual rows. If it queries `ENROLLMENTS` to count rows being changed by the same statement, Oracle can raise a mutating-table error (`ORA-04091`). A statement-level trigger runs after the statement has finished, so it can query the completed set of enrollment rows and use `GROUP BY` and `HAVING` to detect a course whose Active count exceeds `MAX_STUDENTS`.

**Evidence to add before submission:** The lecturer also requires a first attempt using an `INSERT ... SELECT` with the capacity check inside the row trigger, together with a screenshot of the actual Oracle error. That experiment was not present in the execution output supplied for this report. Run and capture it if it has not already been done; do not claim it was tested otherwise.

### Question 2 – Why trigger management is kept out of the Go-Live transaction

`ALTER TRIGGER` is DDL (Data Definition Language), because it changes a database object's state rather than changing table rows. Oracle issues implicit commits around DDL. Therefore, putting `ALTER TRIGGER` inside the Go-Live transaction could commit earlier DML and prevent the final `ROLLBACK` from undoing it. Trigger management is kept in a separate script so the Go-Live tests can remain one transaction.

### Question 3 – Which Assignment 5 checks are redundant?

The trigger layer now enforces student Active status, course capacity, and the 500-level GPA requirement even when a caller bypasses `REGISTRAR_PKG`. Corresponding checks inside `REGISTRAR_PKG` overlap with the trigger checks. They can be kept as early, clearer application-level validation and user-friendly messages, while the triggers remain the final database-level safeguard for every SQL client. If the package checks are removed, the trigger errors still protect the data, but callers may receive errors later in the operation.

## Student completion checklist

- [ ] Add the actual screenshot and result for the failed row-trigger `INSERT ... SELECT` capacity experiment in README Question 1.
- [ ] Review and rewrite the README explanations in your own words as required by the lecturer.
- [ ] Confirm each SQL file in this folder is the final version executed successfully.
- [ ] Add/replace the PDF report with your completed student-authored report and evidence.
- [ ] Commit and push this `Assignment6/` folder to the dedicated class-repository branch. Do not push to `main` and do not open a pull request.
