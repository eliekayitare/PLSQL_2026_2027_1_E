
Name: Kavumbagu Kenny David
Student ID: 28305

** Introduction **

Assignment 6 adds triggers to the registrar database. The rules now hold against direct SQL, so a staff member who never calls the Assignment 5 packages still cannot write a bad row.

** How to run **

01_setup_and_baseline.sql: creates the audit table, repairs the sequence, records the starting data.
02_trg_support_pkg.sql: creates the shared error codes, messages and maintenance controls.
03_validation_triggers.sql: creates the student, enrollment and course validation triggers.
04_audit_cascade_triggers.sql: creates the audit, status cascade and capacity triggers.
05_report_pkg_audit.sql: adds audit reporting to REPORT_PKG.
06_go_live_test.sql: runs the 17 tests.
07_trigger_management.sql: checks the triggers, disables and enables them, verifies their status.

** Baseline results **

The grade check found 13 incorrect grades. The capacity query returned nothing, so no course had more enrollments than seats, and the formatting checks returned nothing either. The 13 grades are wrong again at the end of the run because the G1 corrections were rolled back: a trigger repairs an old grade only when that enrollment is next changed.

** How the triggers work together **

Student records, enrollment rules, course capacity and the audit history are each handled by one or two of the eight triggers. They take their error codes and messages from trg_support_pkg and reuse reg_util_pkg for score rounding and grading. The status cascade is the link between them: when it writes Dropped into a student's enrollments, the audit trigger records those changes and the capacity trigger re-checks the affected courses.

** Firing order for an enrollment INSERT **

The maintenance trigger fires BEFORE STATEMENT. Both validation triggers fire BEFORE ROW, then Oracle writes the row and evaluates the constraints. The audit trigger fires AFTER ROW and the capacity trigger fires AFTER STATEMENT. An error anywhere in that sequence cancels the whole INSERT. Neither BEFORE ROW trigger declares FOLLOWS, so Oracle may run them in either order, which is why their checks do not rely on each other's results.

** Design decisions **

Error codes, message text and action values sit in trg_support_pkg, so no trigger carries its own copy of -20103. The course protection trigger counts enrollments with its own query rather than calling a function that reads COURSES, which is what keeps it clear of the mutating-table error. The cascade compares against the literal 'Active' because a WHEN clause cannot read a package constant. Missing student and course IDs are left to the foreign keys, and the sequence block keeps generated IDs ahead of the highest stored one.

** question 1: capacity check inside a row trigger **

My first attempt counted capacity inside a row-level trigger and Oracle answered with ORA-04091. The enrollment row was still being written, so the trigger could not read the table it was firing on. Moving the check into an AFTER STATEMENT trigger fixed it: the statement has completed by then, and the capacity query sees a stable table.

** question 2: ALTER TRIGGER is DDL **

DDL commits whatever the session has pending, and I hit this during setup when CREATE TABLE made earlier Assignment 5 test data permanent. Trigger management therefore lives in its own script, 07, away from the Go-Live tests, so disabling and enabling triggers cannot commit test changes along the way.

** question 3: redundant checks in registrar_pkg **

can_enroll already tests active student status, course capacity and the advanced-course GPA, and the triggers now enforce the same three rules. I would keep both layers. The package check fails early with a message a user can act on, while the trigger catches the same mistake from someone who never went through the package. Removing the package checks would trade a clear message for a raw trigger error.

** Lessons learned **

The useful part of this assignment was watching a statement get rejected by something other than the code that issued it. Writing the capacity check twice, once at row level and once at statement level, made the difference between the two levels concrete rather than something I had only read about. The other surprise was how much damage a stray CREATE TABLE can do to test data that was supposed to be temporary.

** Challenges faced **

ORA-00001 came from the enrollment sequence lagging behind the IDs already in the table, fixed by moving it past the maximum. Setup commands committed test data that I had meant to roll back, which is why setup and testing are now separate scripts. The mutating-table experiment left a modified trigger behind, so I restored the original afterwards. Some SQL header lines had no leading -- and ran as statements, giving "Unknown Command"; they are comments now.

** Conclusion **

Assignment 6 makes the registrar database safer. The rules apply whether or not anyone calls the packages, every enrollment change is recorded, and invalid data is rejected at the point of the statement rather than in a review afterwards.
