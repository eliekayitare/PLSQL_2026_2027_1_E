ASSIGNMENT 6: DATABASE TRIGGERS AND AUTOMATED ENFORCEMENT

Course:Database Programming with PL/SQL  
Project :Registrar Management System — Module 2.0  
Student Name: Timee Niwe  
Student ID: 20251SEN047  
Database: Oracle Database  
Schema: Lecturer Schema  
Pluggable Database: XEPDB1  

---

1. PROJECT OVERVIEW

This assignment extends the Registrar Management System developed in Assignment 5 by introducing database triggers and automated enforcement of business rules.

The main objective is to ensure that important registration rules are enforced directly at the database level, regardless of whether data changes originate from application procedures, SQL statements, or other database clients.

The implementation reuses the existing `REG_UTIL_PKG` and `REPORT_PKG` and introduces a trigger support package, validation triggers, audit triggers, cascade operations, and trigger management procedures.

The system provides:

- Automatic student information validation.
- Enrollment validation and protection.
- Course capacity enforcement.
- Automatic score rounding and grade calculation.
- Enrollment auditing.
- Automatic enrollment status changes when a student becomes inactive.
- Maintenance mode protection.
- GPA validation for 500-level courses.
- Audit reporting and trigger management.

---

2. PROJECT OBJECTIVES

The assignment implements the following objectives:

1. Enforce student data formatting and validation.
2. Automatically initialize enrollment dates and statuses.
3. Prevent inactive students from enrolling.
4. Prevent courses from exceeding their enrollment capacity.
5. Validate scores and automatically calculate grades.
6. Prevent independent grade modifications.
7. Maintain an audit trail for enrollment changes.
8. Automatically drop active enrollments when a student becomes inactive.
9. Protect courses from invalid deletion or capacity reduction.
10. Introduce maintenance mode to block enrollment modifications.
11. Enforce minimum GPA requirements for 500-level courses.
12. Provide database-level reporting and trigger management.


3. DATABASE OBJECTS

3.1 Tables

The implementation uses the existing registrar tables:

 Table

 STUDENTS: Stores student information and academic status. 
COURSES :Stores course information and enrollment capacity. 
ENROLLMENTS: Stores student course registrations, scores, grades, and statuses. 
 ENROLLMENT_AUDIT: Stores historical enrollment changes. 

3.2 Sequence
ENROLLMENT_AUDIT_SEQ generates unique audit identifiers for audit records.

3.3 Packages

Package

Responsibility

REG_UTIL_PKG

Reuses utility functions for grades, scores, names, and other registration operations.

REPORT_PKG

Provides registrar reports and the enrollment audit report.

TRG_SUPPORT_PKG

Centralizes trigger error handling and maintenance mode management.

3.4 Triggers

Trigger

Table

Timing

Purpose

TRG_STUDENTS_VALIDATE

STUDENTS

BEFORE EACH ROW

Validates and formats student information.

TRG_ENROLLMENTS_BEFORE_INSERT

ENROLLMENTS

BEFORE EACH ROW

Initializes enrollment information and validates student eligibility and GPA.

TRG_ENROLLMENTS_SCORE

ENROLLMENTS

BEFORE EACH ROW

Validates scores, rounds scores, and derives grades.

TRG_COURSES_PROTECT

COURSES

BEFORE EACH ROW

Prevents invalid course deletion and capacity reduction.

TRG_ENROLLMENTS_AUDIT

ENROLLMENTS

AFTER EACH ROW

Records enrollment inserts, updates, and deletes.

TRG_STUDENTS_STATUS_CASCADE

STUDENTS

AFTER EACH ROW

Drops active enrollments when a student becomes inactive.

TRG_ENROLLMENTS_CAPACITY

ENROLLMENTS

AFTER STATEMENT

Enforces course enrollment capacity.

TRG_ENROLLMENTS_MAINTENANCE

ENROLLMENTS

BEFORE STATEMENT

Blocks enrollment modifications during maintenance mode.

4. BUSINESS RULES IMPLEMENTED

Rule

Description

Error Code

R1

Validate student names, email addresses, and statuses.

-20101

R2

Automatically assign enrollment date and Active status when missing.



R3

Only Active students can enroll.

-20102

R4

Active enrollments cannot exceed course capacity.

-20103

R5

Scores must be between 0 and 100, rounded to the nearest 0.5, with grades automatically derived.

-20104

R6

Grades cannot be changed independently of scores.

-20105

R7

Every enrollment insert, update, and delete must be audited.

-

R8

Active enrollments are dropped when a student's status changes from Active.

-

R9

Courses with enrollments cannot be deleted, and capacity cannot be reduced below active enrollment counts.

-20106 / -20107

R10

Enrollment modifications are blocked during maintenance mode.

-20108

R11

Students enrolling in 500-level courses must have a GPA of at least 3.0.

-20109

5. IMPLEMENTATION STRUCTURE

The assignment contains seven SQL scripts executed in numerical order.

File

Description

01_setup_and_baseline.sql

Creates the audit table and sequence and captures the initial database baseline.

02_trg_support_pkg.sql

Creates the trigger support package and centralized error handling.

03_validation_triggers.sql

Creates student, enrollment, score, and course validation triggers.

04_audit_cascade_triggers.sql

Creates audit, cascade, capacity, and maintenance triggers.

05_report_pkg_audit.sql

Extends REPORT_PKG with enrollment audit reporting.

06_go_live_test.sql

Tests the implemented business rules and verifies rollback.

07_trigger_management.sql

Tests trigger disabling, enabling, and final object status.

Additional documentation:

README.md

20251SEN047_timee_niwe_assignment6.pdf

6. IMPORTANT TECHNICAL DECISIONS AND EXCEPTIONS

6.1 Mutating Table Exception (ORA-04091)

A row-level trigger must not query or modify the same table that is currently being changed.

Doing so can raise the Oracle mutating-table error, ORA-04091.

To avoid this problem, course capacity validation is implemented using the statement-level trigger TRG_ENROLLMENTS_CAPACITY.

This allows the database to evaluate enrollment counts after the triggering SQL statement has completed.

6.2 Centralized Error Handling

Trigger errors are centralized through TRG_SUPPORT_PKG.

The package defines named error constants and provides the RAISE_ERROR procedure.

This avoids scattering hardcoded application error numbers throughout trigger bodies and makes error handling consistent.

6.3 Transaction Management

No COMMIT or ROLLBACK statements are placed inside triggers or procedures called by triggers.

Transaction control remains the responsibility of the calling application or database session.

This ensures that database operations can be rolled back as part of a larger transaction.

6.4 DDL Implicit Commit Exception

Oracle DDL statements, including:

ALTER TRIGGER trigger_name DISABLE;
ALTER TRIGGER trigger_name ENABLE;

cause implicit commits.

Therefore, trigger management is separated from the Go-Live testing transaction.

This prevents trigger-management operations from accidentally committing test data.

6.5 Defense in Depth

Some registration validations may also exist in the existing registrar packages.

These validations are retained where appropriate for early application feedback.

Database triggers provide an additional enforcement layer so that the rules remain protected even when database changes are performed outside the application procedures.

6.6 Maintenance Mode

Maintenance mode is controlled through TRG_SUPPORT_PKG.

When enabled, the enrollment maintenance trigger blocks INSERT, UPDATE, and DELETE statements on ENROLLMENTS.

The mode is disabled again after the maintenance test.

7. TESTING AND VERIFICATION

Testing was performed using Oracle SQL Developer against the lecturer schema.

7.1 Baseline Verification

The initial database checks recorded:

Baseline Check

Initial Result

Grade mismatches

13

Course capacity violations

0

Student formatting violations

0

7.2 Go-Live Testing

The Go-Live test phase covered:

Automatic grade correction.

Student information validation.

Student status validation.

Automatic enrollment initialization.

GPA restrictions.

Student status cascade.

Enrollment capacity enforcement.

Score rounding and grade calculation.

Invalid score rejection.

Independent grade modification rejection.

Course deletion protection.

Maintenance mode.

Enrollment audit reporting.

The score rounding test produced the following verified result:

Enrollment ID

Input Score

Stored Score

Grade

1001

87.3

87.5

B

7.3 Rollback Verification

After the Go-Live tests, a rollback was executed to restore the original database state.

Actual results:

Verification

Expected

Actual

Result

Enrollment count

75

75

PASS

Student count

50

50

PASS

Course 115 capacity

35

35

PASS

Audit records

0

0

PASS

The results confirm that the test transaction was rolled back successfully and the original data was restored.

7.4 Trigger Management Verification

The audit trigger was temporarily disabled to verify that enrollment updates would not generate audit records.

Actual results:

Test

Actual Result

Status

Initial trigger verification

8 enabled

PASS

Audit trigger disabled

DISABLED

PASS

Enrollment update

1 row updated

PASS

Audit records while disabled

0

PASS

Test update rollback

Complete

PASS

Audit trigger re-enabled

ENABLED

PASS

Final trigger verification

8 enabled

PASS

7.5 Package Verification

The following packages and package bodies were verified as VALID:

Database Object

Object Type

Status

REG_UTIL_PKG

PACKAGE

VALID

REG_UTIL_PKG

PACKAGE BODY

VALID

REPORT_PKG

PACKAGE

VALID

REPORT_PKG

PACKAGE BODY

VALID

TRG_SUPPORT_PKG

PACKAGE

VALID

TRG_SUPPORT_PKG

PACKAGE BODY

VALID

All eight assignment triggers were also verified as ENABLED.

8. EXECUTION INSTRUCTIONS

Connect to the lecturer schema using Oracle SQL Developer.

Select the XEPDB1 connection.

Open the Assignment6 folder.

Execute the SQL scripts in numerical order, starting with 01_setup_and_baseline.sql.

Verify that each package and trigger compiles successfully.

Execute the Go-Live tests in 06_go_live_test.sql.

Verify the rollback results.

Execute 07_trigger_management.sql separately.

Confirm that all eight triggers are ENABLED and all supporting packages are VALID.

Important: The scripts must be executed in numerical order because later scripts depend on objects created in earlier scripts.

9. CONCLUSION

Assignment 6 extends the Registrar Management System with database-level validation, auditing, automated status management, course capacity enforcement, maintenance protection, and reporting.

The implementation reuses existing Assignment 5 functionality while introducing additional database triggers and centralized error handling.

The final verification confirmed that all eight assignment triggers were enabled, all supporting packages and package bodies were valid, and the Go-Live rollback restored the original database counts and capacity values.

The assignment demonstrates how Oracle PL/SQL triggers can enforce business rules consistently, maintain data integrity, and provide reliable auditing independently of the application layer.

