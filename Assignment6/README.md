Names: ABIJURU Annabelle Marie Pierre
ID:28929

PL/SQL ASSIGNMENT 6



How the Triggers Work Together

The triggers validate students, protect enrollments, check course capacity, maintain scores and grades, record changes, and protect courses. They also enforce rules when data is changed outside the packages.
Trigger Firing Order

For an INSERT on ENROLLMENTS:

trg_enrollments_maintenance – checks maintenance mode.

trg_enrollments_before_insert and trg_enrollments_score – validate and prepare the row.

Constraints are checked and the row is inserted.

trg_enrollments_audit – records the change.

trg_enrollments_capacity – checks course capacity.

Design Decisions

trg_support_pkg centralizes error codes, messages, and maintenance mode.

The capacity check uses a statement-level trigger to avoid the mutating table error.

The maintenance check runs before the statement to prevent changes during maintenance.

Baseline Queries (Phase 0)

Grade mismatch: 13 rows.

Course capacity violations: 0 rows.

Formatting violations: 0 rows.

THE QUESTIONS OF README:
Question 1: A row-level capacity check caused ORA-04091 because ENROLLMENTS was being changed while the trigger was reading it. I moved the check to a statement-level trigger to avoid this error.

Question 2: ALTER TRIGGER is DDL and causes automatic commits. Therefore, trigger management was placed in a separate script to protect the Go-Live test and its ROLLBACK.

Question 3: Some checks in registrar_pkg are repeated in triggers. I kept them because the package provides logging and rejection counters, while the triggers protect the data if someone bypasses the package.


The lesson i learned is that triggers protect data automatically, row-level triggers can modify :NEW values, statement-level triggers help avoid mutating table errors, and ROLLBACK also undoes audit records.


The challenges i faced is Fixing the ORA-04091 mutating table error.

Managing older triggers without affecting other class exercises.

My database had 70 enrollments instead of 75, causing G1, G17, and G18 to produce different results from the expected output.



