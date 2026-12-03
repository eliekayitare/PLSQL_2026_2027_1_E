Hirwa Kelly | ID 29567 | INSY 8311 Assignment 6

Q1 — ORA-04091 Mutating Table Error: A row-level trigger cannot query the same table it is modifying (ENROLLMENTS), causing ORA-04091. Moving the course capacity check to an AFTER STATEMENT trigger (trg_enrollments_capacity) solves this because statement triggers run once after row changes are applied.


Q2 — ALTER TRIGGER & Implicit Commit: Enabling or disabling a trigger is DDL, which automatically commits uncommitted changes in your session. Keep trigger management (07_trigger_management.sql) separate from 06_go_live_test.sql so ROLLBACK can cleanly undo test data.

Q3 — Overlapping Checks in registrar_pkg: Rules for active students, 500-level GPA, course capacity, and score/grade handling appear in both registrar_pkg and the triggers. Keeping both gives user-friendly messages/logs through the package while triggers protect against direct table edits.


Trigger Firing Order on INSERT into ENROLLMENTS: trg_enrollments_maintenance (BEFORE STATEMENT) runs first, followed per row by trg_enrollments_before_insert (BEFORE ROW), trg_enrollments_score (BEFORE ROW), and trg_enrollments_audit (AFTER ROW), ending with trg_enrollments_capacity (AFTER STATEMENT).

Design, Lessons & Challenges: Error codes and maintenance mode are centralized in trg_support_pkg, grades are derived from scores rather than stored grades, and test scripts (G1–G18) use relative timestamps and ROLLBACK so baseline counts stay intact across runs.