# Assignment 6: Guarding the Registrar Data with Triggers

[View the Assignment 6 instructions](./PLSQL-Assignment6.pdf)

| Report detail | Value |
| --- | --- |
| Student Name | Leon Christian |
| Student ID | 26478 |
| Branch | `26478_Leon_Christian_Assignment6` |
| Course | INSY 8311 - Database Development with PL/SQL |

---

## Assignment Overview

Assignment 6 applies database triggers to protect and maintain registrar data.
The implementation centralizes application errors and maintenance-mode state,
validates student and enrollment changes, derives grades from scores, records
enrollment changes in an audit table, cascades student status changes to
enrollments, enforces course capacity rules, and adds an audit-reporting
procedure.

The scripts are organized as a setup and baseline step followed by package,
trigger, reporting, go-live, and trigger-management work. They are intended to
be run in order against the registrar schema.

## Implementation and Script Order

1. [`01_setup_and_baseline.sql`](./26478_Leon_Christian_Asssignment6/01_setup_and_baseline.sql)
   creates or verifies the enrollment audit table and sequence, then captures
   baseline grade-mismatch, capacity, and student-formatting results.
2. [`02_trg_support_pkg.sql`](./26478_Leon_Christian_Asssignment6/02_trg_support_pkg.sql)
   defines shared application error codes, error messaging, and maintenance
   mode controls.
3. [`03_validation_triggers.sql`](./26478_Leon_Christian_Asssignment6/03_validation_triggers.sql)
   normalizes and validates student data, fills enrollment defaults, checks
   student status and GPA, derives grades, and protects courses from invalid
   deletion or capacity reductions.
4. [`04_audit_cascade_triggers.sql`](./26478_Leon_Christian_Asssignment6/04_audit_cascade_triggers.sql)
   records enrollment inserts, updates, and deletes; drops active enrollments
   when a student's status changes; checks capacity; and blocks enrollment
   changes during maintenance mode.
5. [`05_report_pkg_audit.sql`](./26478_Leon_Christian_Asssignment6/05_report_pkg_audit.sql)
   adds an enrollment audit report to `REPORT_PKG` while retaining the
   existing tuition, transcript, and course-report routines.
6. [`06_go_live_test.sql`](./26478_Leon_Christian_Asssignment6/06_go_live_test.sql)
   exercises the rules with direct SQL operations, reports audit activity, and
   checks the database state after rollback.
7. [`07_trigger_management.sql`](./26478_Leon_Christian_Asssignment6/07_trigger_management.sql)
   lists triggers, tests disabling and re-enabling the audit trigger, checks
   object statuses, and reruns the baseline queries.

## Design and Testing Approach

- **Shared error handling:** `TRG_SUPPORT_PKG` defines the application error
  codes used by the triggers, keeping rule violations recognizable in the
  output.
- **Row-level validation:** Before-row triggers normalize student values,
  assign enrollment defaults, validate scores, and derive grades before a row
  is stored.
- **Statement-level checks:** Capacity is evaluated after enrollment DML so
  that the check can query the set of affected rows without querying the
  mutating table from a row-level trigger.
- **Audit and cascade behavior:** The enrollment audit trigger records old and
  new values. The student status trigger changes active enrollments to
  `Dropped` when the student's status is no longer `Active`.
- **Rollback-based testing:** Test blocks roll back transactional test data.
  Trigger enable/disable operations use DDL, which commits implicitly, so the
  trigger-management script should be run without unrelated uncommitted
  changes.
- **Evidence-based reporting:** Results below are transcribed from the
  screenshots included with this report. A `PASS` shown by an individual test
  does not imply that the entire phase passed; known failures and inconsistent
  checks are called out explicitly.

## Execution Results and Screenshot Evidence

### Phase 0 - Setup and baseline

The captured run created the audit table and sequence. Its baseline query
returned 13 grade mismatches, with no capacity violations and no student
formatting issues. These results establish the starting values visible in the
Phase 0 output.

![Phase 0: audit objects and baseline queries](./image/26478_Leon_Christian_Asssignment6/P0.png)

### Phase 1 - Support package

The captured output shows the package and package body compiled. The error
code checks and the calls to the existing grade and score utility functions
reported success.

![Phase 1: support package tests](./image/26478_Leon_Christian_Asssignment6/P1.png)

### Phase 2 - Validation triggers

The four validation triggers compiled. The tests for student normalization,
invalid email rejection, score rounding, and grade-only update rejection
reported success. The enrollment-default test did **not** pass: T3 reported a
unique-constraint violation. The screenshot therefore does not demonstrate a
successful enrollment insert/default test in this run.

![Phase 2: validation trigger output, including the T3 failure](./image/26478_Leon_Christian_Asssignment6/P2.png)

### Phase 3 - Audit, cascade, and statement-level triggers

The captured output shows all four triggers compiled. Insert, update, and
delete audit checks passed; the student-status cascade check passed; and
maintenance mode blocked an enrollment insert as expected. The test block
reported that its changes were rolled back.

![Phase 3: audit, cascade, capacity, and maintenance trigger tests](./image/26478_Leon_Christian_Asssignment6/P4.png)

### Phase 4 - Audit reporting package

The package and package body compiled in the captured run. The audit-report
procedure completed and showed zero inserts, updates, or deletes for its
requested time window. This verifies the report's empty-result output for that
run; it does not demonstrate a populated audit report.

![Phase 4: audit-report package test](./image/26478_Leon_Christian_Asssignment6/P5.png)

### Phase 5 - Go-live test

The captured Go-Live output contains successful checks for several rules:
student cleanup, invalid email and status rejection, enrollment defaults,
low-GPA rejection, the student-status cascade, suspended-student rejection,
capacity reduction, capacity-too-low rejection, score rounding, invalid-score
rejection, grade-only change rejection, course deletion protection, and
maintenance-mode blocking.

The run was **not fully successful**:

- G10 expected the course-full error `-20103`, but instead reported an
  `ORA-06502` numeric/value conversion error from
  `TRG_ENROLLMENTS_BEFORE_INSERT`.
- The post-rollback check reported 70 enrollments where the script expected
  75. It reported 50 students, course 115 capacity 35, and zero audit rows.
  The script consequently printed `CLEANUP FAILED`. The captured Phase 0
  output includes enrollment IDs through 75, but does not establish a total
  count of 75; the expected count should be checked against the actual
  pre-test row count.
- Although G1 reported 66 rows updated, the later baseline screenshot still
  shows 13 grade mismatches. The screenshots do not demonstrate that this
  baseline issue was resolved.

The screenshots show the beginning and continuation of the same Go-Live
output:

![Go-Live tests G1-G16 and start of audit report](./image/26478_Leon_Christian_Asssignment6/P6.png)

![Go-Live audit-report summary and post-rollback verification](./image/26478_Leon_Christian_Asssignment6/P6%20-%20CONTINUI.png)

### Trigger management and post-trigger baselines

The trigger inventory screenshot lists 10 triggers, including existing
employee triggers. The audit-trigger disable/enable test reported that no
audit row was created while the trigger was disabled. The continuation shows
the listed triggers enabled and valid, followed by post-trigger counts of 13
grade mismatches, zero capacity violations, and zero formatting issues.

The matching mismatch count is consistent with the Phase 0 baseline, but it
also confirms that the captured run did not eliminate those mismatches.

![Trigger inventory and audit-trigger disable/enable test](./image/26478_Leon_Christian_Asssignment6/P7.png)

![Trigger status validation and post-trigger baseline counts](./image/26478_Leon_Christian_Asssignment6/P7-%20CONTUNUI.png)

## Challenges and Follow-up

- **Enrollment test data:** Phase 2 T3 hit a unique constraint, so the test
  should use a known available student/course combination or a test record
  created within the block before asserting enrollment defaults.
- **Course-code parsing:** Go-Live G10 raised a numeric conversion error before
  returning the expected course-capacity error. The course-level check should
  avoid assuming every course code suffix is numeric, or validate the code
  format before converting it.
- **Baseline and cleanup expectations:** The captured post-trigger mismatch
  count remains 13, and the Go-Live cleanup check expects 75 enrollments while
  observing 70. Compare the before-and-after values from the same database
  session, then update the test expectation or fix the underlying behavior as
  appropriate.
- **Evidence status:** The screenshots document the execution results as
  captured, including failures. Retake evidence after correcting and rerunning
  the failing checks if the final submission is expected to show a clean
  end-to-end pass.

## Lessons Learned

1. Trigger timing matters: row-level triggers are suitable for validating or
   deriving values in `:NEW`, while statement-level triggers are appropriate
   when a rule must query the table being changed.
2. Database state should be measured rather than assumed. Rollback checks
   should compare against counts captured before test changes, not a hard-coded
   total that may not match the current schema data.
3. Test output should distinguish individual successful assertions from an
   overall successful run; a later failure can invalidate a phase's final
   status.
4. Reusable packages keep error codes and business utility calls consistent
   between triggers, reports, and test blocks.

## Files Submitted

1. [Assignment 6 instructions](./PLSQL-Assignment6.pdf)
2. [Setup and baseline script](./26478_Leon_Christian_Asssignment6/01_setup_and_baseline.sql)
3. [Support package script](./26478_Leon_Christian_Asssignment6/02_trg_support_pkg.sql)
4. [Validation triggers script](./26478_Leon_Christian_Asssignment6/03_validation_triggers.sql)
5. [Audit, cascade, and statement-level triggers script](./26478_Leon_Christian_Asssignment6/04_audit_cascade_triggers.sql)
6. [Audit reporting package script](./26478_Leon_Christian_Asssignment6/05_report_pkg_audit.sql)
7. [Go-Live test script](./26478_Leon_Christian_Asssignment6/06_go_live_test.sql)
8. [Trigger management script](./26478_Leon_Christian_Asssignment6/07_trigger_management.sql)
9. [Execution screenshots](./image/26478_Leon_Christian_Asssignment6/)
