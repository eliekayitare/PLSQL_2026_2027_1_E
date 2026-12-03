Course Code and Name: INSY 8311 – Database Development with PL/SQL 

Assignment 6 (Project): Guarding the Registrar Data – Triggers 

Names: UMUHOZA Chanisse

ID: 27769







 1. Project Overview

In this assignment, I extended the Registrar Module that I developed in Assignment 4 and reorganized into packages in Assignment 5.

In the previous assignments, I implemented procedures and functions to manage student registration. However, I realized that users 
could bypass those procedures by executing SQL statements directly against the database tables.

To solve this problem, I implemented database triggers that automatically enforce important business rules whenever INSERT, 
UPDATE or DELETE operations are performed, regardless of how users access the database.

Through this project, I worked with:

- BEFORE and AFTER triggers.
- Row-level and statement-level triggers.
- :NEW and :OLD references.
- The WHEN clause.
- INSERTING, UPDATING and DELETING predicates.
- RAISE_APPLICATION_ERROR through a shared package.
- Audit trails and cascading updates.
- The mutating table problem and its solution.
- Trigger management and maintenance mode.
- Explicit and parameterized cursors in audit reporting.

I also reused reg_util_pkg and report_pkg from Assignment 5 and created a new package named trg_support_pkg.

## 2. Project Structure

I organized my Assignment6 folder into the following files:

 File 

01_setup_and_baseline.sql : I created the audit table and sequence and executed the baseline queries. 

02_trg_support_pkg.sql : I created the trigger support package containing error codes and maintenance mode. 

03_validation_triggers.sql : I implemented the BEFORE row-level validation triggers. 

04_audit_cascade_triggers.sql : I implemented the audit, cascade, capacity and maintenance triggers. 

05_report_pkg_audit.sql : I extended report_pkg with the audit reporting procedure. 

06_go_live_test.sql : I test : I implemented trigger management and verification operations. 

27769_chanisse_umuhoza_assignment6.pdf : My assignment report. 

README.md : My project documentation and explanations. 


 3. Implementation of the Database Rules

I implemented triggers to enforce all eleven business rules specified by the lecturer.


 R1 : I clean student names, normalize emails and validate student status. 

 R2 : I supply the current enrollment date and Active status when missing. 

 R3 : I prevent inactive students from enrolling. 

 R4 : I prevent a course from exceeding its maximum number of active enrollments.
 
 R5 : I validate scores, round them to the nearest 0.5 and derive letter grades.

 R6 : I prevent changing a grade without changing its score. 

 R7 : I record enrollment INSERT, UPDATE and DELETE operations. 

 R8 : I automatically drop active enrollments when a student's status changes from Active.

 R9  :I protect courses that have enrollments and prevent insufficient capacity. 

 R10 : I block enrollment changes during maintenance mode. 

 R11 : I require a GPA of at least 3.0 for 500-level courses.
 
 4. Package Design
 4.1 trg_support_pkg

I created trg_support_pkg to provide shared functionality for my database triggers.

I included:

- Error-code constants for the business rules.
- raise_error to raise application errors with standardized messages.
- set_maintenance_mode to switch maintenance mode on or off.
- is_maintenance_mode to check the current maintenance-mode status.

I declared the maintenance-mode flag as a private package variable in the package body and initialized it to FALSE. 
This ensures that I can only change its value through the package procedure.

I also ensured that all errors raised by my triggers pass through trg_support_pkg.raise_error instead of hardcoding error numbers 
inside individual triggers.

 4.2 Reusing Assignment 5 Packages

I reused the packages I developed in Assignment 5:

- I used reg_util_pkg.round_score to round scores to the nearest 0.5.
- I used reg_util_pkg.letter_grade to calculate letter grades from scores.
- I extended report_pkg to include the new audit reporting procedure.

I reused these existing functions to avoid duplicating logic and to keep my trigger implementation shorter and easier to maintain.

 5. Trigger Execution Order for an INSERT on ENROLLMENTS

When I insert a new enrollment, the triggers work together in the following sequence:

1. BEFORE STATEMENT: trg_enrollments_maintenance  checks whether maintenance mode is enabled. If it is enabled, I reject the operation with error -20108.

2. BEFORE EACH ROW: trg_enrollments_before_insert  supplies missing enrollment values and checks the student's status and GPA 
requirements for 500-level courses.

3. BEFORE EACH ROW: trg_enrollments_score validates the score, rounds it to the nearest 0.5 and calculates the correct letter grade.

4. INSERT operation: Oracle inserts the enrollment if the BEFORE triggers allow it.

5. AFTER EACH ROW: trg_enrollments_audit records the enrollment operation in ENROLLMENT_AUDIT.

6. AFTER STATEMENT: trg_enrollments_capacity checks whether any course has exceeded its maximum number of active enrollments.

If the capacity rule is violated, the trigger raises error -20103, and Oracle undoes the entire INSERT statement, including its associated audit changes.



 6. Phase 0: Setup and SQL Baseline

In Phase 0, I created the `ENROLLMENT_AUDIT` table and `ENROLLMENT_AUDIT_SEQ` sequence.

I designed the audit table to store the enrollment ID, student ID, course ID, action performed, old and new enrollment statuses, old and new scores, old and new grades, the database user and the timestamp of each change.

Before implementing my triggers, I executed three baseline SQL queries to identify existing data problems.

 6.1 Grade Mismatches

I wrote a query to identify enrollments whose stored letter grades did not match the grades calculated from their scores using the R5 grading rules.



 6.2 Course Capacity Check

I used GROUP BY and HAVING to identify courses whose number of Active enrollments exceeded their maximum capacity.

 

An empty result meant that no course exceeded its maximum capacity when I performed the baseline check.

 6.3 Student Formatting Check

I used LOWER and INITCAP to identify students whose email addresses or names were not stored in the required format.



I executed these three queries again after implementing the triggers to verify the improvements.

 7. Phase 2: BEFORE Row-Level Validation Triggers

I implemented BEFORE row-level triggers to validate and correct data before Oracle completes each database operation.

 7.1 trg_students_validate

I implemented this trigger to enforce R1.

It:

- Removes unnecessary spaces from student names using TRIM.
- Converts names into proper case using INITCAP.
- Converts email addresses into lowercase using LOWER.
- Assigns Active when a status is not supplied.
- Validates email addresses.
- Checks that the student status belongs to the permitted values.

I used error -20101 to reject invalid student information.

 7.2 trg_enrollments_before_insert

I implemented this trigger to enforce R2, R3 and R11.

I configured it to supply today's date and Active status when these values are missing.

I also added checks to ensure that only Active students can enroll and that students enrolling in 500-level courses have a GPA of at least 3.0.

I used:
- -20102 when a student is not Active.
- -20109 when a student's GPA is below 3.0 for a 500-level course.

 7.3 trg_enrollments_score

I implemented this trigger to enforce R5 and R6.

I validated that scores are between 0 and 100, rounded valid scores using `reg_util_pkg.round_score` and
 calculated letter grades using `reg_util_pkg.letter_grade`.

I also prevented users from changing a letter grade independently of its score.

I used:
- -20104 for invalid scores.
- -20105 for independent grade changes.

 7.4 trg_courses_protect

I implemented this trigger to enforce R9.

I prevented users from deleting courses that still have enrollments and from reducing the maximum capacity below the current number of Active enrollments.

I used:
- -20106 when a course is still in use.
- -20107 when the new capacity is too low.

 8. Phase 3: Audit, Cascade and Statement-Level Triggers

 8.1 trg_enrollments_audit

I implemented this AFTER row-level trigger to enforce R7.

It records every enrollment INSERT, UPDATE and DELETE operation.

I used the INSERTING, UPDATING and DELETING predicates to identify the operation performed.

I also used `:OLD` and `:NEW` to capture the previous and new values of the enrollment status, score and grade.

For INSERT operations, I stored NULL for old values. For DELETE operations, I stored NULL for new values.

 8.2 trg_students_status_cascade

I implemented this AFTER row-level trigger to enforce R8.

I used a WHEN clause to ensure that the trigger body only executes when a student's status changes from Active to another status.

The trigger updates all Active enrollments belonging to that student and changes their status to Dropped.

I used SQL%ROWCOUNT to display the number of enrollments changed.

These updates also activate the relevant ENROLLMENTS triggers, ensuring that the changes are audited.

 8.3 trg_enrollments_capacity

I implemented this AFTER statement-level trigger to enforce R4.

I used GROUP BY and HAVING to check whether any course has more Active enrollments than its maximum capacity.

If a course exceeds its capacity, I raise error -20103 through `trg_support_pkg.raise_error`.

 8.4 README Question 1: Why Does the Capacity Check Belong in a Statement-Level Trigger?

Question: first try to put the capacity check of rule R4 inside trg_enrollments_before_insert, and test it with an 
INSERT ... SELECT statement. Include a screenshot of the error you get, explain what it means, and explain why the statement-level 
trigger solves the problem. 
 
My answer:

When I place the capacity check inside a row-level trigger defined on ENROLLMENTS, the trigger attempts to query the same 
table while Oracle is still processing changes to it.

This causes the mutating-table error, ORA-04091.

A mutating table is a table that is currently being modified by a triggering SQL statement. Oracle does not allow a row-level
 trigger to query or modify that same table during the operation because the data may not yet represent the final result.

An INSERT ... SELECT statement makes this problem particularly important because it can insert multiple rows through one SQL statement.

I solved this problem by moving the capacity check into an AFTER STATEMENT trigger.



 8.5 trg_enrollments_maintenance

I implemented this BEFORE statement-level trigger to enforce R10.

Before any INSERT, UPDATE or DELETE statement on ENROLLMENTS, I check whether maintenance mode is enabled.

If maintenance mode is TRUE, I reject the operation with error -20108.

I selected statement level because maintenance mode applies to the entire SQL statement, not to individual enrollment rows.
 This allows me to reject the operation before Oracle processes the affected rows.

 9. Phase 4: Audit Report

I extended my existing `report_pkg` by adding the public procedure `audit_report`.

I used:

- An explicit outer cursor to retrieve distinct enrollments with audit records since the specified timestamp.
- An inner parameterized cursor to retrieve the audit history for each enrollment.
- OPEN, FETCH and CLOSE for the outer cursor.
- A cursor FOR loop for the inner cursor.
- CASE expressions to count INSERT, UPDATE and DELETE operations.

For each enrollment, I display the student name, course code, operation performed, old and new values, database user and timestamp.

At the end, I display the total number of INSERT, UPDATE and DELETE operations.

This procedure allows me to review the history of changes made to enrollment records.

 10. Phase 5: Go-Live Testing

I tested my triggers using plain SQL statements instead of calling the procedures inside `registrar_pkg`.

I placed each test in its own inner PL/SQL block.

For tests that expected errors, I used a WHEN OTHERS exception handler to compare SQLCODE with the corresponding error constant in `trg_support_pkg`.

When the expected error occurred, I printed PASS. If a different error occurred, I printed FAIL together with SQLERRM.

I performed the following tests:

- G1: Correcting existing grade mismatches.
- G2: Student name and email normalization.
- G3: Invalid email rejection.
- G4: Invalid student status rejection.
- G5: Default enrollment date and status.
- G6: GPA restriction for 500-level courses.
- G7: Automatic dropping of active enrollments.
- G8: Rejection of enrollment by an inactive student.
- G9: Valid course capacity update.
- G10: Course capacity enforcement.
- G11: Prevention of reducing capacity below active enrollments.
- G12: Score rounding and automatic grade calculation.
- G13: Invalid score rejection.
- G14: Independent grade change rejection.
- G15: Course deletion protection.
- G16: Maintenance mode enforcement.
- G17: Audit counts by action.
- G18: Transaction rollback and database restoration.



 Transaction Management

I performed all Go-Live tests within one transaction.

I executed `report_pkg.audit_report` before ending the transaction so that I could review the audit records generated by my tests.

After completing the tests and report, I executed ROLLBACK to restore the database to its original state.

I then used SQL queries to verify that the original number of students and enrollments had been restored, course 115 had returned to its original capacity, and no audit records from the test transaction remained.


 11. README Question 2: Why Is Trigger Management Kept Out of the Go-Live Test?

Question: ALTER TRIGGER is a DDL statement. Explain what that means for any uncommitted changes in your session, 
and why trigger management is therefore kept out of the Go-Live test script.


My answer:

DDL stands for Data Definition Language. It includes statements used to create, modify and remove database objects, such as CREATE, ALTER and DROP.

In Oracle, DDL statements cause implicit commits. This means that Oracle commits pending transactions before executing DDL and commits the DDL operation itself.

Therefore, if I execute ALTER TRIGGER while my Go-Live test transaction contains uncommitted changes, those changes may be committed unexpectedly.

This would prevent me from using ROLLBACK to restore the original database state as intended.

For this reason, I kept trigger management in a separate script named `07_trigger_management.sql`.

This separation allows me to perform the Go-Live tests, generate the audit report and roll back the transaction without trigger-management DDL interfering with my tests.

 12. README Question 3: Which registrar_pkg Checks Have Become Redundant?

Question:  now that the triggers enforce rules R3, R4 and R11, which checks inside your Assignment 5 registrar_pkg have become redundant? 
Explain whether you would remove them or keep them, and why. 



My answer:

The checks that have become redundant inside my `registrar_pkg` are:

1. 3 – Student Active Status: My `trg_enrollments_before_insert` trigger already prevents students whose status is not Active from being enrolled.

2. R4 – Course Capacity: My `trg_enrollments_capacity` statement-level trigger checks that the number of Active enrollments does not exceed the course's maximum capacity.

3. R11 – GPA Requirement: My `trg_enrollments_before_insert` trigger ensures that students enrolling in 500-level courses have a GPA of at least 3.0.

Although these checks are now enforced by database triggers, I would keep them inside `registrar_pkg`.

I made this decision because keeping the checks provides defense in depth. The package gives users immediate feedback before attempting an operation, while the triggers provide a final layer of protection when someone bypasses the package and executes SQL statements directly.

This makes my database safer and ensures that the business rules remain enforced regardless of how users access the database.

 13. Design Decisions

During implementation, I made several design decisions:

- I centralized error handling in `trg_support_pkg.raise_error` to maintain consistent error messages.
- I reused `reg_util_pkg.round_score` and `reg_util_pkg.letter_grade` instead of duplicating existing functionality.
- I used BEFORE row-level triggers for individual record validation and automatic value assignment.
- I used an AFTER statement-level trigger for capacity checking to avoid the mutating-table problem.
- I used AFTER row-level triggers to capture enrollment changes in the audit table.
- I implemented cascading updates to automatically drop enrollments when a student becomes inactive.
- I used a private package variable to control maintenance mode.
- I avoided COMMIT and ROLLBACK inside triggers and procedures called by triggers.

 14. Lessons Learned and Challenges Faced

 Lessons Learned

Through this assignment, I learned:

1. How database triggers automatically enforce business rules regardless of whether users access tables through application procedures or direct SQL.
2. The difference between row-level and statement-level triggers and when to use each.
3. How `:NEW` and `:OLD` allow me to access values before and after database changes.
4. How the WHEN clause and DML predicates help control trigger execution.
5. How to create an audit trail that records database changes.
6. Why the mutating-table problem occurs and how statement-level triggers can solve it.
7. How packages help me centralize reusable functionality and error handling.
8. How explicit and parameterized cursors can produce detailed audit reports.
9. Why transaction management is important when testing database triggers.



 Challenges Faced

Some of the main challenges I faced included:

- Understanding when to use BEFORE and AFTER triggers.
- Choosing the correct trigger level for each business rule.
- Avoiding the mutating-table error when checking course capacity.
- Ensuring that automatic cascading updates also generate audit records.
- Handling multiple SQL operations within a single statement.
- Maintaining consistent error codes and messages across triggers.
- Testing expected errors without stopping the entire Go-Live test.
- Understanding the effect of DDL implicit commits on transaction rollback.

Working through these challenges improved my understanding of PL/SQL, database triggers, packages, exception handling and transaction management.

 15. Conclusion

In this assignment, I extended my Registrar Module by moving important business rules into the database using triggers.

I implemented centralized error handling, student and enrollment validation, automatic grade calculation, audit logging, cascading updates, course 
capacity protection and maintenance mode.

Through the Go-Live tests, I demonstrated how database triggers can enforce business rules even when users bypass the original Registrar Module 
and execute SQL statements directly.

This assignment strengthened my practical understanding of PL/SQL programming, database integrity, trigger execution, cursor processing and 
transaction management.



Author : UMUHOZA Chanisse

Student ID: 27769