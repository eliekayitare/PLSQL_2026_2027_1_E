


Student Name:  UMUTONIWASE Sonia 
Student ID: 20251IMA013  
ASSIGNMENT 6: DATABASE TRIGGERS
README


 1. Project Overview

This assignment focuses on using Oracle PL/SQL triggers to enforce business rules automatically, protect database information, maintain data accuracy, and record changes made to enrollment records.

The project continues from Assignment 5 and uses the existing student registration database, which contains students, courses, enrollments, and other related objects.

The main purpose is to make sure that important database rules are enforced even when users perform SQL operations directly instead of using the procedures in the registration package.

 2. Project Objectives

The objectives of this assignment are:

- To create triggers that automatically validate student and enrollment information.
- To enforce business rules during INSERT, UPDATE, and DELETE operations.
- To prevent invalid scores and grades.
- To protect course capacity.
- To record changes made to enrollment records.
- To manage enrollment operations during maintenance mode.
- To generate reports using PL/SQL packages.
- To test and manage the triggers.

3. Project Files and Implementation

 Phase 0: Setup and Baseline Checks

In this phase, I created the `ENROLLMENT_AUDIT` table to store changes made to enrollment records. I also created a sequence to generate unique audit IDs.

I wrote three baseline queries:

1. A query to identify grade mismatches between scores and stored grades.
2. A query to identify courses whose active enrollments exceed their maximum capacity.
3. A query to identify student names and email addresses that do not follow the required format.

These queries helped me check the existing database before implementing the triggers.

Phase 1: Trigger Support Package

I created the `TRG_SUPPORT_PKG` package to provide shared functions and procedures for the triggers.

The package contains:

- Error constants for the database rules.
- The `RAISE_ERROR` procedure for displaying standard error messages.
- The `ERROR_TEXT` function for retrieving error messages.
- Maintenance mode procedures and a function for checking its current status.

The package helps keep error handling consistent and allows different triggers to use the same maintenance mode logic.

 Phase 2: Data Validation and Protection Triggers

I created four triggers in this phase.

1. `TRG_STUDENTS_VALIDATE`

This trigger formats student names, converts email addresses to lowercase, assigns a default status, and checks whether the email and status values are valid.

2. `TRG_ENROLLMENTS_BEFORE_INSERT`

This trigger assigns default enrollment values, checks whether the student exists and is Active, and verifies the GPA requirement for advanced courses.

3. `TRG_ENROLLMENTS_SCORE`

This trigger validates scores, rounds them to the nearest 0.5, and automatically calculates the correct letter grade. It also prevents users from changing grades directly without changing the score.

4. `TRG_COURSES_PROTECT`

This trigger prevents courses from being deleted while they have enrollments and prevents course capacity from being reduced below the number of active enrollments.

Phase 3: Audit, Cascade, Capacity, and Maintenance Triggers

I created four additional triggers.

1. `TRG_ENROLLMENTS_AUDIT`

This trigger records INSERT, UPDATE, and DELETE operations on enrollments. It stores the old and new values, enrollment details, the database user, and the time of the change.

2. `TRG_STUDENTS_STATUS_CASCADE`

This trigger automatically changes a student's active enrollments to Dropped when the student's status changes from Active to a non-Active status.

3. `TRG_ENROLLMENTS_CAPACITY`

This statement-level trigger checks the number of active enrollments after enrollment changes. It prevents the number of active enrollments from exceeding the course's maximum capacity.

4. `TRG_ENROLLMENTS_MAINTENANCE`

This trigger prevents INSERT, UPDATE, and DELETE operations on enrollments when maintenance mode is enabled.

I also created a temporary row-level trigger called `TRG_CAPACITY_ROW_TRY` to demonstrate the mutating-table problem. After demonstrating the problem, I removed the temporary trigger.

Phase 4: Reporting Package

I created and updated the `REPORT_PKG` package to provide reports about students, courses, tuition, and enrollment changes.

The package contains the following procedures and functions:

- TUITION_FOR_CREDITS: Calculates tuition based on the number of credits.
- TUITION_FOR_STUDENT: Calculates tuition for a student based on active enrolled credits.
- STUDENT_TRANSCRIPT: Displays a student's courses, scores, grades, GPA, active credits, and tuition.
- COURSE_REPORT: Displays course information, grade counts, and available seats.
- AUDIT_REPORT: Displays enrollment changes recorded in the audit table.

This package makes it easier to retrieve useful information from the database.

 Phase 5: Go-Live Testing and Trigger Management

This phase contains the Go-Live test script and the trigger management script.

Go-Live Testing

The Go-Live script tests the triggers using different INSERT, UPDATE, and DELETE operations.

It checks student validation, enrollment rules, GPA requirements, course capacity, score validation, automatic grade calculation, audit records, and maintenance mode.

The script displays PASS when the expected result occurs and FAIL when it does not. It also uses ROLLBACK to undo the test changes and restore the original database records.

During the first test run, G14 did not raise an error because the test attempted to change a grade to a value that was already stored. I corrected the test so that it attempts to change the grade to a different value. The corrected test must be run again to confirm the final result.

Trigger Management

The trigger management script is designed for the database administrator and is run after the Go-Live test.

It displays all project triggers and their status. It temporarily disables `TRG_ENROLLMENTS_AUDIT` and checks whether an enrollment update creates an audit record. It then enables the audit trigger again.

The script also checks the validity of the triggers and support package and runs the three baseline queries again.



 4. How the Triggers Work Together

The triggers work together to protect the database at different stages of a transaction.

For example, when a user inserts a new record into the `ENROLLMENTS` table, the triggers perform different checks and actions.

The maintenance trigger first checks whether enrollment operations are allowed. The validation trigger then checks the student and enrollment information. The score trigger validates the score and calculates the correct grade. After the record is inserted, the audit trigger records the change. Finally, the capacity trigger checks whether the course has exceeded its maximum number of active enrollments.

This means that the triggers do not all perform the same task. Each trigger is responsible for a specific database rule.

 Order of Trigger Execution for an INSERT on ENROLLMENTS

The following is the execution order for a normal INSERT statement:

1. BEFORE STATEMENT:TRG_ENROLLMENTS_MAINTENANCE` checks whether maintenance mode is enabled. If it is enabled, the operation is rejected.

2. BEFORE ROW:TRG_ENROLLMENTS_BEFORE_INSERT` assigns default values, checks whether the student exists and is Active, and verifies the GPA requirement for advanced courses.

3. BEFORE ROW:TRG_ENROLLMENTS_SCORE` validates and rounds the score and calculates the correct letter grade. The `FOLLOWS` clause makes it execute after `TRG_ENROLLMENTS_BEFORE_INSERT`.

4. INSERT: If the checks succeed, Oracle inserts the enrollment record.

5. AFTER ROW:TRG_ENROLLMENTS_AUDIT` records the new enrollment in the audit table.

6. AFTER STATEMENT:TRG_ENROLLMENTS_CAPACITY` checks whether the number of active enrollments exceeds the course capacity. If the rule is violated, the operation is rejected.

If any trigger raises an error, the operation is stopped and Oracle rolls back the failed statement.

Note:TRG_STUDENTS_STATUS_CASCADE` does not fire during an enrollment INSERT. It fires when a student's status is updated.

---

 5. Design Decisions

I made several design decisions when developing the triggers.

1. Using a support package

I created `TRG_SUPPORT_PKG` to centralize error messages and maintenance mode operations. This avoids repeating the same error-handling logic in different triggers.

2. Using row-level triggers

I used row-level triggers when the operation needs to check or change individual records. For example, student validation, enrollment validation, score calculation, and audit recording require access to individual row values.

3. Using statement-level triggers for course capacity

I used a statement-level trigger for the capacity check because checking the same table from a row-level trigger can cause a mutating-table error. The statement-level trigger checks the data after the statement has finished modifying the rows.

4. Using an audit table

I created the `ENROLLMENT_AUDIT` table to keep a record of changes made to enrollment information. This helps the database administrator track what happened, who made the change, and when it happened.

5. Keeping trigger management separate

I separated trigger management from Go-Live testing because `ALTER TRIGGER` is a DDL statement that causes an implicit commit. This prevents trigger management operations from committing or interfering with uncommitted test changes.

---

 6. Required Questions and Answers

 Question 1: Why does checking course capacity inside a row-level trigger cause a mutating-table error when using INSERT ... SELECT, and how does a statement-level trigger solve the problem?

Answer:

A mutating-table error occurs when a row-level trigger tries to query or read the same table that is currently being modified by the SQL statement.

For example, if a row-level trigger checks the number of active enrollments in the `ENROLLMENTS` table while an `INSERT ... SELECT` statement is inserting several records into that same table, Oracle may raise the error ORA-04091.

This happens because Oracle does not allow the row-level trigger to read the table while it is being changed by the same statement.

I solved this problem by using a statement-level trigger called `TRG_ENROLLMENTS_CAPACITY`.

The statement-level trigger runs after the INSERT or UPDATE statement has finished processing its rows. It can then query the `ENROLLMENTS` table and compare the active enrollment count with the course capacity.

This avoids the mutating-table error and allows the database to check course capacity after the complete statement.

Question 2: What does it mean that ALTER TRIGGER is DDL, how does it affect uncommitted changes, and why is trigger management separate from the Go-Live test?

Answer:

`ALTER TRIGGER` is a Data Definition Language (DDL) statement because it changes the definition or status of a database object.

In Oracle, DDL statements perform an implicit commit. This means that when I execute `ALTER TRIGGER`, Oracle commits any pending uncommitted changes before executing the DDL operation.

For example, if I update enrollment records without committing them and then execute `ALTER TRIGGER`, those changes may be committed automatically.

I separated trigger management from the Go-Live test because the Go-Live test uses ROLLBACK to undo its test changes and restore the original database records.

If I executed `ALTER TRIGGER` while test changes were still uncommitted, those changes could be committed instead of rolled back.

Therefore, the trigger management script is run after the Go-Live test has completed and rolled back its changes.

Question 3: Which checks in the Assignment 5 registrar_pkg became redundant after triggers started enforcing R3, R4, and R11? Should those checks be removed or kept, and why?

Answer:

In Assignment 5, the `REGISTRAR_PKG` package already contained checks for some registration rules.

After implementing the triggers in Assignment 6, the following checks became repeated:

- R3: Only Active students can enroll. This is enforced by `TRG_ENROLLMENTS_BEFORE_INSERT`.
- R4: Active enrollments cannot exceed the maximum course capacity. This is enforced by `TRG_ENROLLMENTS_CAPACITY`.
- R11: Students registering for 500-level courses must have a GPA of at least 3.0. This is enforced by `TRG_ENROLLMENTS_BEFORE_INSERT`.

These checks became redundant because the triggers now enforce the same rules directly in the database.

However, I would keep the checks in `REGISTRAR_PKG` because they can reject invalid requests early and provide useful messages to users before attempting an INSERT.

The triggers remain important because they protect the database even when users insert or update records directly without using `REGISTRAR_PKG`.

Therefore, keeping both provides better validation and database protection.

---

 7. Lessons Learned and Challenges

 Lessons Learned

During this assignment, I learned that:

- Triggers can enforce database rules automatically whenever data is inserted, updated, or deleted.
- BEFORE triggers are useful for validating and modifying values before they are saved.
- AFTER triggers are useful for recording changes and checking the results of database operations.
- Row-level and statement-level triggers have different purposes.
- Audit tables help track changes made to important database records.
- PL/SQL packages can provide shared functions and procedures for triggers.
- DDL statements such as `ALTER TRIGGER` can affect pending transactions because of implicit commits.

 Challenges Faced

1. Mutating-table error

I experienced the mutating-table problem when demonstrating a row-level capacity check. I solved it by using a statement-level trigger for the final capacity validation.

2. Trigger compilation errors

Some triggers initially failed to compile because of incorrect constant names and trigger logic. I checked the package specifications and corrected the references before compiling the triggers again.

3. Audit trigger testing

I had to correct the audit trigger implementation because the initial version used INSERTING, UPDATING, and DELETING incorrectly inside SQL expressions. I changed the logic to use PL/SQL variables and conditional statements.

4. Go-Live test issues**

Some tests depended on existing enrollment records and available course capacity. I adjusted the test script to select suitable records and avoid duplicate enrollment errors.

The G14 test also needed correction because it attempted to assign the same grade already stored in the record. I changed it to attempt a different grade so that the trigger could reject the direct grade change.

5. Transaction management**

I learned that DDL statements can commit pending changes. I therefore kept trigger management separate from the Go-Live test to protect the rollback process.

---

8. Testing and Verification

The project was tested using Oracle SQL Developer.

The triggers were compiled and checked to confirm that they were valid. The Go-Live test script was used to test the different database rules.

The first Go-Live run confirmed that the student validation, enrollment validation, GPA requirement, course capacity, score validation, maintenance mode, audit recording, and course protection tests were working as expected.

The first run also identified the G14 test issue and an additional audit update caused by that test. The test script was corrected so that it attempts to change a grade to a different value.

The corrected Go-Live script must be executed again before recording the final test results.

The trigger management script is also used to check trigger status, verify audit trigger disabling and enabling, and rerun the baseline queries.

---

9. How to Run the Project

Run the scripts in the following order:

1. Phase 0: Setup and baseline checks.
2. Phase 1: Create the trigger support package.
3. Phase 2: Create validation and protection triggers.
4. Phase 3: Create audit, cascade, capacity, and maintenance triggers.
5. Phase 4: Create and compile the reporting package.
6. Phase 5: Run the Go-Live test script.
7. Phase 5.2: Run the trigger management script after the Go-Live test has completed and rolled back its changes.

Important: Before running the trigger management script, make sure there are no uncommitted changes that should be rolled back. The `ALTER TRIGGER` statements perform implicit commits.

---

10. Conclusion

This assignment helped me understand how Oracle PL/SQL triggers can be used to enforce business rules and protect database information automatically.

I created triggers for student validation, enrollment validation, score calculation, course protection, auditing, course capacity, and maintenance mode.

I also created packages for shared error handling and reporting. Finally, I used testing scripts to verify the triggers and a management script to help the database administrator check their status.

Through this assignment, I improved my understanding of trigger execution order, row-level and statement-level triggers, mutating-table errors, auditing, and transaction management.