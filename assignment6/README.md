# Assignment 6 - Guarding the Registrar Data (Triggers)


## 1. How the project is organised
Run the scripts in order on the lecturer schema (XEPDB1), with SET SERVEROUTPUT ON, using F5.
The Assignment 5 packages (reg_constants_pkg, reg_util_pkg, report_pkg) must be VALID first.

 Script                                   Phase                          Conten

01_setup_and_baseline.sql                 0                       ENROLLMENT_AUDIT, ENROLLMENT_AUDIT_SEQ, three baseline queries 
02_trg_support_pkg.sql                    1                       trg_support_pkg: error codes, raise_error, maintenance mode, and its test 
03_validation_triggers.sql                2                       four BEFORE row triggers 
04_audit_cascade_triggers.sql             3                       audit, cascade, capacity and maintenance triggers, and the mutating-table experiment 
05_report_pkg_audit.sql                   4                       report_pkg with the new audit_report 
06_go_live_test.sql                       5                       Go-Live test G1 to G18, ends with ROLLBACK 
07_trigger_management.sql                 5                       trigger management for the administrator 

## 2. How the triggers work together

Trigger                            Table        Timing / level              Events                            Rules 

trg_students_validate              STUDENTS     BEFORE row                 INSERT or UPDATE                   R1 
trg_enrollments_before_insert      ENROLLMENTS  BEFORE row                 INSERT                            R2, R3, R11 
trg_enrollments_score              ENROLLMENTS  BEFORE row                 INSERT or UPDATE OF score, grade   R5, R6 
trg_courses_protect                COURSES      BEFORE row                 DELETE or UPDATE OF max_students     R9 
trg_enrollments_audit             ENROLLMENTS   AFTER row                  INSERT, UPDATE, DELETE               R7 
trg_students_status_cascade       STUDENTS      AFTER row, with WHEN       UPDATE OF status                     R8 
trg_enrollments_capacity          ENROLLMENTS   AFTER statement            INSERT or UPDATE OF status           R4 
trg_enrollments_maintenance       ENROLLMENTS   BEFORE statement |         INSERT, UPDATE, DELETE              R10 

- The BEFORE row triggers clean and check one row by changing :NEW or raising an error.
- The AFTER row triggers record or cascade the change.
- The statement triggers check things that are about the whole statement.
- The cascade trigger changes ENROLLMENTS, so the ENROLLMENTS triggers fire again for those updates
  (maintenance, audit and capacity).
- Every error goes through trg_support_pkg.raise_error with a constant, so all messages have the same format.

**Order in which the triggers fire for an INSERT on ENROLLMENTS**
1. BEFORE statement: trg_enrollments_maintenance (R10).
2. BEFORE row, for each row: trg_enrollments_before_insert (R2, R3, R11), then trg_enrollments_score (R5, R6).
   The second one has FOLLOWS, so this order is certain.
3. The row is written and the primary key and foreign keys are checked.
4. AFTER row, for each row: trg_enrollments_audit (R7).
5. AFTER statement: trg_enrollments_capacity (R4).

## 3. Design decisions
- Error messages and the maintenance flag are in trg_support_pkg, so the triggers stay short and never type an error number.
  The flag is a private package variable, changed only through set_maintenance_mode.
- Rules about one row are row-level. Rules that need other rows of the same table (R4) are statement-level.
- The triggers reuse reg_util_pkg.letter_grade and reg_util_pkg.round_score and the constants of reg_constants_pkg.
- Some literals remain on purpose: 'Active' in the WHEN clause of the cascade trigger (plain SQL cannot use a package
  constant), 'Dropped' in the cascade trigger, and 'Inactive', 'Suspended' and 'Graduated' in trg_students_validate,
  because reg_constants_pkg has no constants for them.
- trg_enrollments_before_insert reads the student and the course with MAX(), which returns one row even when nothing matches.
  Unknown IDs are rejected by the foreign keys, as the task says, so that check is not repeated.
- ENROLLMENT_AUDIT is created with CREATE TABLE AS SELECT, so its columns have exactly the data types of ENROLLMENTS.
- No trigger and no procedure called by a trigger uses COMMIT or ROLLBACK. The Go-Live test decides, with its final ROLLBACK.
- The maintenance trigger is statement-level because the rule is about the whole statement: the check runs once, before any
  row is touched, and it also stops statements that would change zero rows.

## 4. Package of this project
trg_support_pkg is new. It uses no other package. The triggers use trg_support_pkg, reg_util_pkg and reg_constants_pkg, and
report_pkg (with the new audit_report) uses reg_util_pkg and reads ENROLLMENT_AUDIT.

## 5. Approach for each task

**Task 0.1, audit table.** ENROLLMENT_AUDIT is created only if it is missing, with CREATE TABLE AS SELECT so the columns have the
data types of ENROLLMENTS, then audit_id, action (CHAR(1) with a CHECK for 'I', 'U', 'D'), changed_by (default USER) and
changed_at (default SYSTIMESTAMP) are added. The sequence ENROLLMENT_AUDIT_SEQ is created in the same way.

**Task 0.2, SQL baseline.** Three plain queries before any trigger exists: the grade mismatches (correct grade calculated
with CASE), the capacity check (GROUP BY and HAVING, where an empty result is a valid answer), and the formatting check
(LOWER and INITCAP compared with the stored values). I run the same three queries again in script 07.

**Task 1, trg_support_pkg.** Nine error-code constants of type PLS_INTEGER. raise_error builds the message from a private
function with the standard text and the detail, and calls RAISE_APPLICATION_ERROR. The maintenance flag is a private variable
(FALSE at the start) changed only through set_maintenance_mode and read with is_maintenance_mode. A test block calls
raise_error with two codes, each in its own inner block, and compares SQLCODE with the constant.

**Task 2.1, trg_students_validate.** Assigns TRIM, INITCAP and LOWER to :NEW, gives a missing status the value 'Active',
and rejects a bad e-mail (no '@', or no '.' after it) or a status outside the four allowed values with -20101.

**Task 2.2, trg_enrollments_before_insert.** Fills a missing date and status, reads the student's status and GPA and the course
code, rejects a student who is not Active with -20102, and rejects a 500-level course with a GPA below 3.0 with -20109.

**Task 2.3, trg_enrollments_score.** Uses INSERTING and UPDATING('GRADE') and UPDATING('SCORE'). It rejects a grade change
without a score change (-20105), rejects a score outside 0 to 100 (-20104), then rounds the score with
reg_util_pkg.round_score and sets the grade with reg_util_pkg.letter_grade.

**Task 2.4, trg_courses_protect.** Uses DELETING and UPDATING. It rejects the deletion of a course that has any enrollment
(-20106) and a max_students lower than the Active enrollments (-20107).

**Task 3.1, trg_enrollments_audit.** Uses the predicates to set action to 'I', 'U' or 'D' and stores the :OLD and :NEW values
of status, score and grade.

**Task 3.2, trg_students_status_cascade.** A WHEN clause makes the body run only when a student changes from 'Active' to another
status. It sets the Active enrollments of that student to 'Dropped' and prints how many with SQL%ROWCOUNT.

**Task 3.3, trg_enrollments_capacity.** After the statement, one GROUP BY and HAVING query looks for a course with more Active
enrollments than max_students. If one is found, it calls raise_error with c_err_course_full, and the whole statement is undone.

**Task 3.4, trg_enrollments_maintenance.** Before any insert, update or delete, it checks is_maintenance_mode and rejects the
statement with -20108.

**Task 4.1, audit_report.** An explicit outer cursor (OPEN, FETCH, CLOSE) over the distinct enrollments with audit rows since
p_since, and an inner cursor with a parameter over their audit rows in the order they happened, processed with a cursor FOR loop.
A CASE inside the loop counts the inserts, updates and deletes, and the report prints the student name and course code first.

**Task 5.1, Go-Live test.** Tests G1 to G18 use plain INSERT, UPDATE and DELETE statements, each in its own inner block. A test that
expects an error compares SQLCODE with the constant and prints PASS, and anything else prints FAIL with SQLERRM. The IDs are found
with SQL or RETURNING. The block calls report_pkg.audit_report, ends with ROLLBACK, and proves with SQL that the data is back.

**Task 5.2, trigger management.** Lists the triggers from USER_TRIGGERS, disables trg_enrollments_audit, updates a row, shows
that no audit row was written, rolls back and enables the trigger again, then shows that everything is VALID and ENABLED and runs
the three baseline queries again.

## 6. README questions

**Question 1 (Phase 3): the capacity check inside trg_enrollments_before_insert**
When I put the check in a row-level trigger and tested it with INSERT ... SELECT, I got ORA-04091: table LECTURER.ENROLLMENTS
is mutating, trigger/function may not see it (the screenshot is in my report). It means that Oracle does not allow a row-level
trigger to read the table that the statement is still changing. While the INSERT ... SELECT is running, the table is half
changed, so a query inside the trigger would give a different answer for each row. The statement-level trigger solves the
problem because it runs once, after the whole statement has finished, when the table is stable. One GROUP BY and HAVING query
can then check all the courses at once.

**Question 2 (Phase 5): ALTER TRIGGER is DDL**
Oracle commits the current transaction before and after every DDL statement. So any uncommitted change in my session is saved
for ever when ALTER TRIGGER runs, and it can no longer be rolled back. The Go-Live test needs one transaction that ends with
ROLLBACK to put the data back. If it contained ALTER TRIGGER, everything before it would be committed, and the final ROLLBACK
would not restore the data. That is why trigger management is in a separate script (07), where nothing is pending when
ALTER TRIGGER runs.

**Question 3 (Phase 5): which checks in registrar_pkg are now redundant?**
In can_enroll, the checks for a student who is not Active (R3), a full course (R4) and a low GPA for a 500-level course (R11)
are now also done by the triggers. The checks for an unknown student or course are covered by the foreign keys, and
'ALREADY ENROLLED' is only in the procedure. I would keep all of them. The procedure reports a problem with a message in an
OUT parameter and writes ENROLL_REJECTED in the log (R8), while a trigger raises an error that stops the program and writes
nothing to the log. Checking first also avoids inserting a row only to have it undone. The triggers stay as the last safety
for people who bypass the module. Both use the same constants, so the rules are not written twice.

## 7. Lessons learned
- **Task 0:** a baseline measured before the triggers exist shows how clean the data is, and the same queries after the project
  show what the triggers changed.
- **Task 1:** one package for error codes and maintenance mode keeps the triggers short, and a private flag can only be changed
  through a procedure.
- **Task 2.1 and 2.3:** assigning to :NEW in a BEFORE trigger cleans the data before it is stored, and INSERTING, UPDATING and
  DELETING let one trigger handle several cases.
- **Task 2.2 and 2.4:** a BEFORE row trigger may read other tables, and a clear message is better than ORA-02292.
- **Task 3.1:** :OLD and :NEW give both sides of a change, and an INSERT has no old values and a DELETE has no new values.
- **Task 3.2:** a WHEN clause stops the trigger from running when it is not needed, and a trigger can start other triggers.
- **Task 3.3 and README question 1:** a row-level trigger cannot read its own table (ORA-04091), so such rules belong in a
  statement-level trigger.
- **Task 3.4:** a statement-level trigger is right for a rule about the whole statement.
- **Task 4.1:** an outer and an inner cursor with a parameter print a clean report of changes in order.
- **Task 5.1:** plain SQL tests prove that the rules hold even when the module is bypassed, and one transaction ending with
  ROLLBACK makes the test repeatable.
- **Task 5.2 and README question 2:** ALTER TRIGGER is DDL and commits, so trigger management stays out of the test.
- **Git:** I work on my own branch, commit one phase at a time, push, and check my branch on GitHub, not main.

## 8. Challenges
- **Task 0.1:** the audit table must have exactly the data types of ENROLLMENTS, and its old and new columns must accept NULL.
- **Task 1:** every error must go through raise_error with a constant, and never with a typed number.
- **Task 2.2:** the trigger may not query ENROLLMENTS (its own table), so it only reads STUDENTS and COURSES.
- **Task 2.3:** the order of the checks (grade without score, then range, then rounding) and the order of the two triggers
  on ENROLLMENTS, which I fixed with FOLLOWS.
- **Task 3.2:** the WHEN clause cannot use package constants, and the cascade update fires the ENROLLMENTS triggers again
  (including the maintenance trigger).
- **Task 3.3:** the statement-level trigger has no :NEW and :OLD, so it looks at the whole table after the statement.
- **Task 4.1:** printing the audit rows in the order they happened, and counting insert, update and delete with CASE.
- **Task 5.1:** each test is in its own inner block, so one failure does not stop the others, and tests that expect an error
  must compare SQLCODE with the constant.
- **Task 5.2:** the audit trigger must be enabled again after the test, even if something fails.
- **Git (real problems I met):** cloning gave "Connection was reset" and I fixed it by changing my network. My Desktop is inside
  OneDrive, so my repository was not at the usual path. A new branch starts as a copy of main, so other students' files were
  on my branch and I removed them with git rm.

## 9. What I can do if I have more time
- **Task 0:** add a baseline query for students with a missing status and one for enrollments with a missing date.
- **Task 1:** add constants for the other status names so no literal remains, and a procedure that lists the error codes.
- **Task 2:** move the allowed status values to a table, and check the e-mail format with a regular expression.
- **Task 3:** add an audit trigger for STUDENTS and COURSES, and a compound trigger for the capacity check.
- **Task 4:** add filters to audit_report (by student or by user) and print the report in neat columns.
- **Task 5:** add Go-Live tests with several rows in one statement, with maintenance mode and the cascade together, and
  a script that compares the three baseline queries before and after.

