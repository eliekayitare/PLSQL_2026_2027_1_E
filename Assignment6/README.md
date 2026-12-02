# Assignment 6: Guarding the Registrar Data – Triggers
**Course:** INSY 8311 – Database Development with PL/SQL  
**Institution:** Adventist University of Central Africa(AUCA)  
**Database:** Oracle Database / PL/SQL
**Name:** KAJIBWAMI BARAKA Joel
**ID:** 26091
**Branch:** 26091_kajibwami_baraka_joel_assignment6

## 1. Project Overview
This project focuses on implementing database triggers to protect the Registrar database, enforce academic business rules, maintain data consistency and monitor changes to student enrollment records.
The implementation uses PL/SQL packages, row-level triggers, statement-level triggers and an audit mechanism.

## 2. Implementation Phases
### Phase 0: Setup and Baseline
- Created `enrollment_audit` table.
- Created `enrollment_audit_seq` sequence.
- Executed three baseline queries to identify grade mismatches, course capacity violations and student formatting problems.

### Phase 1: Trigger Support Package
Created `trg_support_pkg` to centralize nine application error codes, standardize error messages and manage database maintenance mode.

### Phase 2: Row-Level Validation Triggers
Implemented four triggers:
- `trg_students_validate`
- `trg_enrollments_before_insert`
- `trg_enrollments_score`
- `trg_courses_protect`
These triggers validate student information, enrollment eligibility, GPA requirements, scores, grades and course capacity.

### Phase 3: Audit, Cascade and Statement-Level Triggers
Implemented four triggers:
- `trg_enrollments_audit`
- `trg_students_status_cascade`
- `trg_enrollments_capacity`
- `trg_enrollments_maintenance`
These triggers provide automatic auditing, enrollment status updates, capacity enforcement and maintenance protection.

### Phase 4: Audit Reporting
The objective was to extend the existing `report_pkg` with an `audit_report` procedure to display enrollment changes, previous and updated values, responsible users and operation summaries.
**Implementation challenge:** Integrating the new procedure into the existing `report_pkg` specification and package body presented compilation difficulties. This phase requires further debugging and successful compilation before it can be considered complete.

### Phase 5: Go-Live Testing and Trigger Management
Prepared 18 Go-Live tests to evaluate the database business rules using ordinary SQL statements.
Also implemented trigger management operations to inspect, disable, enable and verify database triggers.

## 3. Technologies Used
- Oracle Database
- SQL
- PL/SQL
- Database Triggers
- PL/SQL Packages
- SQL Developer

## 4. Key Database Rules
The system enforces the following essential rules:
- Student names and email addresses are automatically normalized.
- Only Active students can register for courses.
- Students enrolling in 500-level courses must have a GPA of at least 3.0.
- Scores must be between 0 and 100.
- Letter grades are automatically calculated from scores.
- Course capacity cannot be exceeded.
- Courses with enrollments cannot be deleted.
- Enrollment changes are automatically recorded.
- Active enrollments are dropped when a student's status becomes inactive.
- Enrollment modifications are blocked during maintenance mode.

## 5. Challenges and Lessons Learned
The main challenges involved integrating the audit reporting procedure into an existing package, understanding Oracle's mutating-table restriction, managing trigger execution levels and handling application errors.
This project improved my understanding of database automation, transaction management, exception handling, auditing and data integrity enforcement using PL/SQL.

## 6. Conclusion
This assignment demonstrates how database triggers and PL/SQL packages can enforce business rules directly within an Oracle database. The implemented mechanisms improve data consistency, academic record protection, accountability and administrative control.
