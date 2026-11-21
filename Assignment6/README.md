# Assignment 6: Guarding the Registrar Data (Triggers)

**Student:** Ikaze Regis | **ID:** 28757
**Course:** INSY 8311 - Database Development with PL/SQL

## How the Triggers Work Together

The triggers are organised into four layers:

1. **Validation Triggers (Phase 2):** These fire BEFORE INSERT or UPDATE to clean and validate data (`trg_students_validate`, `trg_enrollments_before_insert`, `trg_enrollments_score`). They rely on the `trg_support_pkg` to throw standardized errors.
2. **Protection Triggers (Phase 2):** `trg_courses_protect` prevents the deletion of a course that has enrollments.
3. **Audit and Cascade Triggers (Phase 3):** `trg_enrollments_audit` logs every change to the `ENROLLMENT_AUDIT` table. `trg_students_status_cascade` automatically drops a student's active enrollments if their status is changed to anything other than 'Active'.
4. **Statement-Level Triggers (Phase 3):** `trg_enrollments_capacity` and `trg_enrollments_maintenance`. The capacity trigger solves the mutating-table problem, and the maintenance trigger halts all changes if the Registrar turns on maintenance mode.

## Order of Firing for an INSERT on ENROLLMENTS

When a row is inserted into `ENROLLMENTS`, the triggers fire in this order:
1. **`trg_enrollments_maintenance`** (BEFORE STATEMENT) — checks if maintenance mode is on.
2. **`trg_enrollments_before_insert`** (BEFORE ROW) — checks the student status and 500-level GPA requirements.
3. **`trg_enrollments_score`** (BEFORE ROW) — validates and rounds the score, and derives the grade.
4. The row is inserted.
5. **`trg_enrollments_audit`** (AFTER ROW) — writes a record to the audit table.
6. **`trg_enrollments_capacity`** (AFTER STATEMENT) — checks if any course exceeded its capacity.

## README Question 1: Why statement-level trigger for capacity?
I first tried to put the capacity check inside `trg_enrollments_before_insert`. However, this caused the **`ORA-04091: table is mutating`** error because the trigger was trying to query `ENROLLMENTS` while the INSERT was still modifying it. The statement-level trigger (`trg_enrollments_capacity`) solves this because it fires *after* the entire statement has finished, so the table is no longer mutating.

## README Question 2: ALTER TRIGGER and uncommitted changes
`ALTER TRIGGER` is a DDL statement. In Oracle, running a DDL statement implicitly commits any open transaction in your session. This means if you run `ALTER TRIGGER` during the Go-Live test, it will commit all the inserts, updates, and deletes you've done so far, making it impossible to `ROLLBACK` and clean up. That is why trigger management is kept in `07_trigger_management.sql` and is completely separate from the Go-Live test script.

## README Question 3: Redundant checks in Assignment 5
Now that the triggers enforce R3 (student active), R4 (course capacity), and R11 (500-level GPA), the checks inside `registrar_pkg.enroll_student` (Assignment 5) have become redundant.
I would **keep** those checks in the package for two reasons:
1. **Performance:** The package checks the rules *before* attempting the INSERT, avoiding the overhead of a failed trigger.
2. **User Experience:** The package provides friendly error messages (e.g., 'Rejected: COURSE FULL'), whereas the trigger errors are more generic.
The triggers act as a "last line of defence" for anyone bypassing the package.

## Lessons Learned and Challenges Faced

- **Challenge:** The mutating-table error (`ORA-04091`) during the capacity check was the biggest challenge. I solved it by moving the check from a row-level trigger to a statement-level trigger.
- **Challenge:** I had to carefully handle the `INSERTING`, `UPDATING`, and `DELETING` predicates inside the triggers to make sure the right logic ran at the right time.
- **Lesson:** I learned that triggers are best used for enforcing rules, but they must be carefully designed so they do not create infinite loops (e.g., a trigger on `ENROLLMENTS` that updates `ENROLLMENTS`) or mutating-table issues.