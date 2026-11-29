# ASSIGNMENT 6: GUARDING THE REGISTRAR DATA – TRIGGERS

Course: INSY 8311  Database Development with PL/SQL  
Student: Gisele Ihimbazwe  
Student ID: 28390  


---

## 1. Project Overview

This project focuses on improving the security, consistency, and reliability of a university Registrar database using Oracle PL/SQL triggers.

The Registrar database stores important information about students, courses, and enrollments. In a normal database system, users can interact with the database through stored procedures, but they may also execute SQL statements directly. This creates a possible problem: someone could bypass the procedures and make changes that do not follow the university's registration rules.

To solve this problem, I implemented database triggers. Triggers are special PL/SQL programs that execute automatically when specific database events occur, such as inserting, updating, or deleting records.

The main purpose of this project was to move important business rules closer to the data so that they are enforced automatically, regardless of how a user accesses the database.

The project uses the existing `STUDENTS`, `COURSES`, and `ENROLLMENTS` tables. It also introduces an audit table to keep track of changes made to enrollment records.

## 2. Project Objectives

The main objectives were to:

- Validate student information before it is stored.
- Automatically format student names and email addresses.
- Check student eligibility before allowing enrollment.
- Enforce GPA requirements for selected courses.
- Validate scores and calculate grades automatically.
- Prevent courses from exceeding their enrollment capacity.
- Prevent deletion of courses that still have enrollments.
- Automatically update enrollments when a student's status changes.
- Record enrollment changes for auditing purposes.
- Prevent enrollment changes while maintenance mode is active.
- Test the triggers using direct SQL statements.
- Verify that the database returns to its original state after testing.

## 3. Implementation Phases

### Phase 0: Database Setup and Baseline Verification

The first phase prepared the database for the trigger implementation.

I created an audit table called `ENROLLMENT_AUDIT`. Its purpose is to store a history of changes made to enrollment records. It captures information such as the enrollment ID, student ID, course ID, operation performed, old and new values, database user, and date of the operation.

I also created a sequence called `ENROLLMENT_AUDIT_SEQ`. The sequence generates unique identifiers for audit records.

Before implementing the triggers, I ran three baseline queries to understand the existing condition of the database.

**The three baseline checks were:**

1. **Grade consistency:** Checked whether stored letter grades matched the grades that should be calculated from students' scores.
2. **Course capacity:** Checked whether the number of Active enrollments exceeded the maximum capacity of a course.
3. **Student information formatting:** Checked whether student names and email addresses followed the required formatting rules.

These checks were important because they provided a starting point for comparing the database before and after trigger implementation.

### Phase 1: Trigger Support Package

In this phase, I created the `TRG_SUPPORT_PKG` package.

The purpose of this package is to provide common functionality that can be reused by different triggers. Instead of repeating error codes and error messages in several places, the package centralizes them.

The package includes:

- Constants representing the required error codes.
- A `raise_error` procedure for raising standardized application errors.
- A `set_maintenance_mode` procedure for enabling or disabling maintenance mode.
- An `is_maintenance_mode` function for checking the current maintenance mode.

I also reused the existing `REG_UTIL_PKG` functionality from Assignment 5, particularly the functions for rounding scores and calculating letter grades.

This approach makes the trigger implementation more organized and reduces repeated code.

### Phase 2: Validation Triggers

The second phase introduced triggers responsible for validating data before it is stored or modified.

The triggers in this phase mainly use the BEFORE timing because the database must check or correct the information before completing the operation.

**1. `TRG_STUDENTS_VALIDATE`**

This trigger validates student information before an INSERT or UPDATE.

It performs several tasks:
- Removes unnecessary spaces from names.
- Formats first and last names using proper capitalization.
- Converts email addresses to lowercase.
- Checks whether the email address follows the required format.
- Validates student status.
- Assigns Active as the default status when one is not supplied.

This helps maintain consistent student information throughout the database.

**2. `TRG_ENROLLMENTS_BEFORE_INSERT`**

This trigger runs before a new enrollment is inserted.

It supplies default values for enrollment date and status when they are missing. It also checks whether the student is eligible to register for the selected course.

For example, students must have an Active status, and students registering for courses that require a minimum GPA must satisfy that requirement.

**3. `TRG_ENROLLMENTS_SCORE`**

This trigger protects score and grade information.

It prevents scores outside the accepted range of 0 to 100. Valid scores are rounded to the nearest 0.5 using the existing utility function, and the corresponding letter grade is calculated automatically.

It also prevents users from changing a letter grade independently of its score. This ensures that the stored score and grade remain consistent.

**4. `TRG_COURSES_PROTECT`**

This trigger protects course information.

It prevents the deletion of a course when enrollment records still exist. It also prevents the maximum course capacity from being reduced below the current number of Active enrollments.

Together, these validation triggers help ensure that invalid or inconsistent information does not enter the database.

### Phase 3: Audit, Cascade, and Statement-Level Triggers

This phase introduced additional triggers to handle auditing, automatic updates, course capacity, and maintenance mode.

**1. `TRG_ENROLLMENTS_AUDIT`**

This is an AFTER row-level trigger that records INSERT, UPDATE, and DELETE operations performed on the ENROLLMENTS table.

Whenever an enrollment record is changed, the trigger automatically inserts an audit record into `ENROLLMENT_AUDIT`.

For an update, it can preserve the old and new values. For an insertion or deletion, it records the relevant information about the operation.

This is useful because the Registrar can review changes without depending only on the current contents of the ENROLLMENTS table.

**2. `TRG_STUDENTS_STATUS_CASCADE`**

This trigger handles changes to student status.

When a student's status changes from Active to another status, the trigger automatically changes that student's Active enrollments to Dropped.

This prevents a student who is no longer Active from keeping enrollments that should no longer remain active.

**3. `TRG_ENROLLMENTS_CAPACITY`**

This is an AFTER statement-level trigger.

Its responsibility is to check the number of Active enrollments in a course after an INSERT or an update affecting enrollment status.

If a course exceeds its maximum capacity, the trigger raises an application error and prevents the operation from completing.

A statement-level trigger is important here because a row-level trigger that queries the same table currently being modified can cause Oracle's mutating-table error, ORA-04091.

By checking the table after the statement has finished processing its rows, the capacity rule can be evaluated safely.

**4. `TRG_ENROLLMENTS_MAINTENANCE`**

This is a BEFORE statement-level trigger.

It checks whether maintenance mode is active before allowing INSERT, UPDATE, or DELETE operations on ENROLLMENTS.

If maintenance mode is enabled, the trigger rejects the operation using the standardized error-handling package.

This is useful when database maintenance is being performed and enrollment records should temporarily remain unchanged.

### Phase 4: Audit Reporting

In this phase, I extended the existing `REPORT_PKG` package from Assignment 5 by adding an `AUDIT_REPORT` procedure.

The purpose of the procedure is to display the history of enrollment changes recorded in the audit table.

The report retrieves audit records from a specified date or time and organizes the information by enrollment.

It uses different cursor techniques:
- An explicit outer cursor retrieves the enrollments that have audit records.
- A parameterized inner cursor retrieves the audit history for a particular enrollment.
- Cursor FOR loops process the records.
- CASE expressions count the different operations, including INSERT, UPDATE, and DELETE.

The report makes it easier to understand what happened to an enrollment, when the change happened, and which database user performed the operation.

Instead of manually searching through audit records, the Registrar can use the procedure to obtain a more organized report.

### Phase 5: Go-Live Testing and Trigger Management

This was the final implementation and verification phase.

#### 5.1 Go-Live Testing

The purpose of this phase was to test whether the triggers enforce the required rules when users execute normal SQL statements directly.

I used direct INSERT, UPDATE, and DELETE statements rather than relying on the procedures in `REGISTRAR_PKG`.

This was important because the main purpose of triggers is to protect the database even when users bypass application procedures.

The Go-Live test script contains individual tests for the different business rules.

The tests cover:

- Correcting student names and email formatting.
- Rejecting invalid email addresses and student statuses.
- Assigning default enrollment dates and statuses.
- Checking student eligibility and GPA requirements.
- Preventing course over-enrollment.
- Preventing course capacity from being reduced below existing Active enrollments.
- Rounding scores and calculating grades automatically.
- Rejecting invalid scores and independent grade changes.
- Preventing the deletion of courses with enrollments.
- Blocking enrollment changes during maintenance mode.
- Recording enrollment changes in the audit table.

Each test is placed in its own PL/SQL block. This allows an expected error to be caught and checked without stopping the remaining tests.

The script also checks the audit report and finally rolls back the test transaction.

The rollback is important because the tests temporarily change database records. After testing, the database should return to its original state rather than keeping the temporary test data.

#### 5.2 Trigger Management

The final script focuses on managing and verifying the triggers.

It uses Oracle's data dictionary views, especially `USER_TRIGGERS` and `USER_OBJECTS`, to inspect the database objects.

The script performs the following operations:

1. Lists the triggers and displays their names, associated tables, types, events, and statuses.
2. Checks the existing audit records for a selected enrollment.
3. Temporarily disables `TRG_ENROLLMENTS_AUDIT`.
4. Performs an update on an enrollment while the audit trigger is disabled.
5. Checks whether a new audit record was created.
6. Rolls back the test update.
7. Enables the audit trigger again.
8. Verifies that the triggers are enabled and that the support package and trigger objects are valid.
9. Executes the three baseline queries again.

This final verification helps confirm that the database objects are in the expected state and that the original data checks can be performed after implementation.

## 4. How the Triggers Work Together

The triggers are designed to work as different layers of database protection.

For example, when a new record is inserted into ENROLLMENTS, the maintenance trigger first checks whether enrollment operations are allowed.

The BEFORE row-level validation triggers then handle the enrollment information, including defaults and eligibility checks. The score and grade trigger also validates score information when applicable.

After a row is successfully inserted, the audit trigger records the operation.

Once the INSERT statement has finished processing, the statement-level capacity trigger checks whether the course still respects its maximum number of Active enrollments.

This means that one database operation can activate several triggers, with each trigger responsible for a particular rule.

The exact order of triggers sharing the same timing point should not be assumed unless an explicit ordering relationship has been defined.

The overall design separates responsibilities so that validation, auditing, capacity protection, and maintenance control do not all have to be written inside one large trigger.

## 5. Important Design Decisions

Several design decisions were important during this implementation.

**Centralized error handling:**  
I used `TRG_SUPPORT_PKG` to keep error codes and messages in one place. This makes the code easier to maintain and ensures that triggers use consistent application errors.

**Reuse of existing packages:**  
I reused the utility functions developed in Assignment 5 instead of creating duplicate grade-calculation and score-rounding logic.

**Statement-level capacity checking:**  
The capacity rule was implemented using a statement-level trigger to avoid the mutating-table problem that can occur when a row-level trigger queries its own changing table.

**Automatic auditing:**  
The audit trigger records changes automatically, so users do not need to remember to insert audit records manually.

**Transaction safety:**  
The triggers and procedures called by triggers do not contain COMMIT or ROLLBACK statements. Transaction control remains with the calling operation so that the database can maintain proper transaction behavior.

**Separate testing and trigger management:**  
The Go-Live test and trigger-management scripts are separate. This is important because `ALTER TRIGGER` is a DDL statement, and DDL causes implicit commits. Separating these activities prevents trigger-management operations from interfering with the transaction rollback used in the Go-Live tests.

## 6. Challenges and Solutions

The implementation of database triggers involves several technical challenges. The following were important considerations in this project.


 1 Understanding Trigger Timing

One challenge in working with triggers is understanding when each trigger should execute.

A BEFORE trigger is useful when information must be checked or modified before it is stored. An AFTER trigger is useful when an operation has completed and another action, such as recording an audit entry, must take place.

Choosing the wrong timing could cause a rule to be checked too early or too late.

Solution: I separated the triggers according to their responsibilities and selected the timing that matched each operation.

2 The Mutating-Table Problem

Another important challenge is the Oracle mutating-table restriction.

A row-level trigger cannot safely query or modify the same table that is currently being changed in certain circumstances. Attempting this can result in ORA-04091.

This is especially important when checking the total number of enrollments in a course.

Solution:I used a statement-level trigger for the capacity check so that the check happens after the SQL statement has processed its rows.
3 Maintaining Consistent Error Messages

When several triggers enforce different rules, writing separate error-handling code in every trigger can make the implementation difficult to maintain.

It can also lead to inconsistent error numbers or messages.

Solution: I centralized the error constants and error-raising procedure in `TRG_SUPPORT_PKG`.

4 Maintaining Consistent Scores and Grades

Scores and letter grades are related. If users can change them independently, the database may contain incorrect academic results.

Solution: I reused the existing utility functions for score rounding and grade calculation and implemented validation to keep the two values consistent.

5 Testing Triggers Without Keeping Temporary Changes

Go-Live testing requires inserting, updating, and deleting records. However, these operations should not permanently change the original database used for the assignment.

Solution:I organized the tests inside individual PL/SQL blocks, checked expected errors, reviewed the audit report, and used ROLLBACK to restore the test transaction.

6 Understanding DDL and Transaction Boundaries

Trigger management requires enabling and disabling triggers using `ALTER TRIGGER`. This is different from ordinary INSERT, UPDATE, and DELETE statements because DDL causes implicit commits.

**Solution:** I placed trigger management in a separate script rather than mixing it with the Go-Live transaction tests.

These design considerations helped make the implementation more organized and reliable.

# 7. Answers to the Assignment Questions

### Question 1: Why is a statement-level trigger required for the course-capacity rule?

A row-level trigger executes once for every affected row. If it attempts to query the same table that is currently being modified, Oracle may raise ORA-04091, known as the mutating-table error.

A statement-level trigger avoids this problem by performing the capacity check after the SQL statement has finished processing its rows.

This is particularly important for operations that affect multiple enrollment records at once. The trigger can evaluate the final number of Active enrollments instead of checking the table while individual rows are still being changed.

# Question 2: Why is ALTER TRIGGER considered DDL, and why is trigger management separate from Go-Live testing?

`ALTER TRIGGER` is a Data Definition Language statement because it changes the definition or operational state of a database object. In this project, it is used to enable or disable triggers.

Oracle performs implicit commits around DDL operations. This means that pending transaction changes can be committed when DDL is executed.

The Go-Live tests depend on a transaction that can be rolled back after testing. Mixing DDL operations into that transaction could affect the expected rollback behavior.

For this reason, trigger management is handled separately from the Go-Live testing script.

# Question 3: Which checks in REGISTRAR_PKG become redundant after implementing the triggers for R3, R4, and R11?

Once the triggers enforce these rules directly in the database, some validation checks inside `REGISTRAR_PKG` become duplicated.

For example, checks for student eligibility, course capacity, and GPA requirements may already be enforced by the triggers.

However, keeping some of these checks inside the package can still be useful. The package can provide an early and understandable message to the application user before attempting the database operation.

The triggers remain important because they provide the final protection even when someone accesses the tables directly without using the package.

Therefore, application-level validation and database-level validation can work together. The package improves the user experience, while the triggers protect the integrity of the database.

# 8. Possible Future Improvements

Although the project implements the required trigger functionality, the system could be improved further with additional development time and more advanced skills.

Some possible improvements include:

**1. A Registrar Management Application**

A graphical application could be developed to allow authorized staff to register students, manage courses, view enrollments, and generate reports without writing SQL statements manually.

**2. More Advanced Access Control**

Different database roles could be created for registrars, lecturers, and administrators. Each role would receive only the permissions needed to perform its responsibilities.

**3. Improved Audit Information**

The audit system could be extended to capture more session information, application details, and additional information about who performed each operation.

**4. Monitoring Dashboard**

A dashboard could be developed to display course capacity, enrollment trends, student performance, and recent database changes.

**5. More Extensive Testing**

The system could be tested with larger datasets, multiple users, and simultaneous enrollment operations to evaluate how it behaves under heavier workloads.

**6. Automated Notifications**

The system could be extended to notify authorized staff when a course is approaching its maximum capacity or when important student-status changes occur.

These improvements would help transform the current database implementation into a more complete Registrar management solution.

## 9. Conclusion

This assignment provided practical experience in using Oracle PL/SQL triggers to enforce business rules directly within a database.

Through the different phases, I implemented validation triggers, audit triggers, statement-level triggers, cascading updates, maintenance-mode protection, and audit reporting.

I also learned the importance of choosing the correct trigger timing and level, reusing existing packages, handling application errors consistently, and understanding Oracle transaction behavior.

The most important lesson from this project is that database integrity should not depend only on users following the correct procedures. Important business rules should be enforced at the database level so that the data remains protected even when users execute SQL statements directly.

Overall, the project demonstrates how triggers and PL/SQL packages can work together to make a university Registrar database more reliable, consistent, and easier to monitor.


## 10. Project Files

The project is organized into the following SQL scripts:

| File | Description |
|---|---|
| `01_setup_and_baseline.sql` | Creates the audit objects and performs initial database checks. |
| `02_trg_support_pkg.sql` | Creates the shared trigger support package. |
| `03_validation_triggers.sql` | Creates the triggers responsible for validating student, course, and enrollment data. |
| `04_audit_cascade_triggers.sql` | Creates the audit, cascade, capacity, and maintenance triggers. |
| `05_report_pkg_audit.sql` | Adds the audit reporting procedure to the report package. |
| `06_go_live_test.sql` | Runs the Go-Live tests using direct SQL statements. |
| `07_trigger_management.sql` | Tests trigger disabling, enabling, and final object verification. |
| `README.md` | Explains the project, implementation phases, design decisions, and lessons learned. |
| `<student_branch_name>.pdf` | Contains the assignment report, SQL object code, and test evidence. |

## 11. Execution Order

For a fresh database setup, the scripts should be executed in the following order:

1. `01_setup_and_baseline.sql`
2. `02_trg_support_pkg.sql`
3. `03_validation_triggers.sql`
4. `04_audit_cascade_triggers.sql`
5. `05_report_pkg_audit.sql`
6. `06_go_live_test.sql`
7. `07_trigger_management.sql`



