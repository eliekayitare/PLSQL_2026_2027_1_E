# ASSIGNMENT 6: GUARDING THE REGISTRAR DATA – TRIGGERS

**Course:** INSY 8311  
**Student:** MANZI KEVIN  
**Student ID:** 28242  
**Branch:** `28242_kevin_manzi_assignment6`

---

## 1. Introduction

This project focuses on protecting the Registrar Database using Oracle PL/SQL triggers. The main purpose is to enforce data integrity, prevent invalid database operations, maintain accurate audit records, and ensure that important registration rules are followed automatically.

Triggers are used to monitor database activities and respond whenever specific operations occur. Through this assignment, different types of triggers were implemented to validate student information, control course enrollment, validate scores, maintain audit records, and manage enrollment operations.

## 2. Project Objectives

The main objectives of this assignment were to:

- Implement triggers to protect the Registrar Database.
- Validate student and enrollment information before database changes.
- Prevent invalid scores and unauthorized grade modifications.
- Enforce course capacity and student eligibility rules.
- Automatically record enrollment changes for auditing.
- Maintain enrollment status when a student's status changes.
- Generate audit reports showing database changes.
- Test and manage triggers to ensure they remain valid and enabled.

## 3. Project Implementation

### Phase 0: Setup and SQL Baseline

The initial database environment was prepared, and the `ENROLLMENT_AUDIT` table and its sequence were created.

Baseline checks were performed to identify existing data problems before implementing the triggers.

The baseline results included:
- 13 grade mismatches.
- 0 course capacity violations.
- 0 student formatting problems.

### Phase 1: Trigger Support Package

The `TRG_SUPPORT_PKG` package was created to provide reusable support for the triggers.

It includes:
- Error-code constants.
- A reusable error-raising procedure.
- Maintenance-mode control.
- A function to check whether maintenance mode is enabled.

This package helps maintain consistent error handling across the triggers.

### Phase 2: Row-Level Validation Triggers

Row-level triggers were implemented to enforce database rules automatically.

The main validations included:
- Student data validation.
- Verification that students are active before enrollment.
- GPA eligibility checks for specified courses.
- Score validation and rounding.
- Automatic grade calculation.
- Protection against unauthorized course deletion or capacity reduction.

### Phase 3: Audit, Cascade and Statement-Level Triggers

This phase introduced additional triggers to monitor and control database operations.

The implemented functionality included:

- **Enrollment audit:** Records INSERT, UPDATE, and DELETE operations in `ENROLLMENT_AUDIT`.
- **Student status cascade:** Automatically changes active enrollments to Dropped when a student's status changes from Active to a non-Active status.
- **Course capacity validation:** Prevents active enrollments from exceeding the maximum course capacity.
- **Maintenance mode protection:** Prevents enrollment changes when maintenance mode is enabled.

The capacity validation uses a statement-level trigger to inspect the final state of enrollment data after a DML statement.

### Phase 4: Audit Report

The existing `REPORT_PKG` was extended with an `audit_report` procedure.

The report displays:
- Enrollment ID.
- Student name.
- Course code.
- Recorded enrollment changes.
- Old and new scores.
- Old and new grades.
- Old and new statuses.
- User responsible for each change.
- Date and time of each change.

The report also provides a summary of INSERT, UPDATE, and DELETE operations.

### Phase 5: Go-Live Testing and Trigger Management

The final phase involved testing the database rules and verifying trigger management.

**Go-Live Testing**

The required test cases were executed to verify database behavior. The tests included validation, enrollment operations, score changes, audit generation, and rollback verification.

The rollback verification confirmed that the original database state was restored:
- Students: 50.
- Enrollments: 75.
- Course 115 capacity: 35.
- Audit records: 2.

The two existing audit records from Phase 4 were preserved.

**Trigger Management**

Trigger management was tested by:
1. Checking the initial trigger status.
2. Disabling `TRG_ENROLLMENTS_SCORE`.
3. Performing a controlled score update.
4. Re-enabling the score trigger.
5. Checking the final trigger status and compilation validity.

The final verification showed:
- Disabled triggers: 0.
- Invalid triggers: 0.
- All triggers were ENABLED and VALID.

## 4. Challenges Encountered and Solutions

During implementation, several challenges were encountered:

- **Trigger validation:** Some database rules required careful implementation to avoid invalid data changes. This was addressed using validation triggers and the support package.
- **Mutating-table problem:** Querying the same table being modified from a row-level trigger can cause the Oracle mutating-table error. A statement-level trigger was used for capacity validation so that the table could be checked after the DML statement.
- **Audit tracking:** Recording old and new values required careful use of `:OLD` and `:NEW` trigger references. This was addressed through the enrollment audit trigger.
- **Trigger management:** Disabling and re-enabling triggers required verification to ensure that no trigger remained disabled or invalid.
- **Testing and rollback:** The tests had to preserve the original database records. ROLLBACK was used to restore the original data after the Go-Live tests.

## 5. Lessons Learned

Through this assignment, I learned how to:

- Create and manage different types of PL/SQL triggers.
- Enforce database rules automatically.
- Use `:OLD` and `:NEW` to monitor data changes.
- Maintain audit records.
- Understand the mutating-table problem.
- Use statement-level triggers for database-wide validation.
- Test database operations using transactions and rollback.
- Manage trigger status and compilation validity.

## 6. Conclusion

Assignment 6 provided practical experience in protecting database information through PL/SQL triggers. The implementation improved data integrity, enforced Registrar Database rules, maintained audit records, and demonstrated how triggers can control database operations.

The successful testing and final trigger verification showed that the implemented trigger management procedures worked as expected. Overall, this assignment strengthened my understanding of database automation, validation, auditing, and transaction management.