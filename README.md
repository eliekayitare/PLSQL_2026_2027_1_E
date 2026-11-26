# Assignment 6: Guarding the Registrar Data with Triggers

[View Assignment 6 on GitHub](https://github.com/eliekayitare/PLSQL_2026_2027_1_E/tree/26478_Leon_Christian_Assignment6/26478_Leon_Christian_Asssignment6)

| Report detail | Value                                        |
| ------------- | -------------------------------------------- |
| Student Name  | Leon Christian                               |
| Student ID    | 26478                                        |
| Branch        | `26478_Leon_Christian_Assignment6`         |
| Course        | INSY 8311 - Database Development with PL/SQL |

---

## Assignment Overview

Assignment 6 applies database triggers to protect and maintain AUCA registrar
data. The implementation validates student and enrollment changes, derives
grades from scores, records enrollment changes in an audit table, cascades
student status changes to enrollments, enforces course-capacity rules, and
provides an enrollment audit report.

The work demonstrates:

- Shared application error codes and maintenance-mode controls in
  `TRG_SUPPORT_PKG`.
- Row-level triggers for student validation, enrollment defaults, score and
  grade rules, and course protection.
- Audit, cascade, capacity, and maintenance triggers.
- An audit trail reporting procedure added to `REPORT_PKG`.
- Test blocks that exercise valid and invalid operations and roll back
  transactional test data.

## Approach and Testing Process

Run the seven SQL scripts in order:

1. [`01_setup_and_baseline.sql`](./26478_Leon_Christian_Asssignment6/01_setup_and_baseline.sql)
   creates or verifies the enrollment audit table and sequence and captures
   baseline results.
2. [`02_trg_support_pkg.sql`](./26478_Leon_Christian_Asssignment6/02_trg_support_pkg.sql)
   creates and tests shared application errors and maintenance-mode controls.
3. [`03_validation_triggers.sql`](./26478_Leon_Christian_Asssignment6/03_validation_triggers.sql)
   creates and tests student, enrollment, score, and course-validation
   triggers.
4. [`04_audit_cascade_triggers.sql`](./26478_Leon_Christian_Asssignment6/04_audit_cascade_triggers.sql)
   creates and tests audit, cascade, capacity, and maintenance triggers.
5. [`05_report_pkg_audit.sql`](./26478_Leon_Christian_Asssignment6/05_report_pkg_audit.sql)
   adds and tests the enrollment audit report.
6. [`06_go_live_test.sql`](./26478_Leon_Christian_Asssignment6/06_go_live_test.sql)
   exercises the rules with plain SQL and checks rollback results.
7. [`07_trigger_management.sql`](./26478_Leon_Christian_Asssignment6/07_trigger_management.sql)
   lists triggers, tests disabling and re-enabling the audit trigger, verifies
   object statuses, and reruns the baseline queries.

The scripts should be run against the registrar schema in the listed order.
The trigger-management script uses DDL to disable and enable a trigger; Oracle
implicitly commits around DDL, so run it without unrelated uncommitted changes.

## Challenges and Test Status

The available screenshots document the execution results and are included in
the [Assignment 6 report](./26478_Leon_Christian_Asssignment6.md). The captured
run is **not a complete end-to-end pass**:

- The Phase 2 enrollment-default test reported a unique-constraint error.
- Go-Live test G10 produced an `ORA-06502` numeric conversion error instead of
  the expected course-full application error.
- The Go-Live rollback check observed 70 enrollments but compared that value
  with a hard-coded expectation of 75 and reported cleanup failure.
- The post-trigger baseline still showed 13 grade mismatches, the same count
  shown in the Phase 0 baseline.

These results are called out rather than presented as successful checks. The
affected scenarios should be corrected and rerun if clean verification
evidence is required.

## Lessons Learned

1. Row-level triggers are suitable for validating or deriving `:NEW` values;
   statement-level triggers are useful when a rule needs to query the table
   being modified.
2. Rollback checks should compare against counts captured before a test rather
   than assume a fixed database row count.
3. Individual passing assertions do not make a whole run successful when
   other tests or final-state checks fail.
4. Shared packages keep error codes and business utility calls consistent
   across triggers and reports.

## Files Submitted

1. [Assignment 6 PDF report](./26478_Leon_Christian_Asssignment6.pdf)
2. [Assignment instructions](./PLSQL-Assignment6.pdf)
3. [Setup and baseline script](./26478_Leon_Christian_Asssignment6/01_setup_and_baseline.sql)
4. [Support package script](./26478_Leon_Christian_Asssignment6/02_trg_support_pkg.sql)
5. [Validation triggers script](./26478_Leon_Christian_Asssignment6/03_validation_triggers.sql)
6. [Audit and cascade triggers script](./26478_Leon_Christian_Asssignment6/04_audit_cascade_triggers.sql)
7. [Audit reporting package script](./26478_Leon_Christian_Asssignment6/05_report_pkg_audit.sql)
8. [Go-Live test script](./26478_Leon_Christian_Asssignment6/06_go_live_test.sql)
9. [Trigger management script](./26478_Leon_Christian_Asssignment6/07_trigger_management.sql)
10. [Execution screenshots](./image/26478_Leon_Christian_Asssignment6/)
