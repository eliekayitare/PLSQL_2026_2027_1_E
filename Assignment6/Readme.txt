# Assignment 6: Guarding the Registrar Data

Names: Dukuze Hubert Tobi
ID: 29673
Course: INSY 8311 – Database Development with PL/SQL

## 1. Project Overview

This project uses Oracle PL/SQL triggers to protect registrar data, validate student enrollments, automate grade calculations, control course capacity and track database changes. Its main goal is to improve data integrity and enforce registrar rules automatically.

## 2. Project Structure
- 01_setup_and_baseline.sql – Database setup
- 02_trg_support_pkg.sql – Error handling
- 03_validation_triggers.sql – Data validation
- 04_audit_cascade_triggers.sql – Audit and cascade
- 05_report_pkg_audit.sql – Audit reporting
- 06_go_live_test.sql – System testing
- 07_trigger_management.sql – Trigger management

## 3. Execution

Run the SQL files from 01 to 07 in Oracle
SQL Developer with SERVEROUTPUT enabled.

## 4. Baseline Results

- Grade mismatches: [Actual count]
- Capacity violations: [Actual count]
- Formatting issues: [Actual count]

## 5. Trigger Firing Order

Maintenance mode check.
Enrollment and score validation.
Enrollment audit recording.
Course capacity verification.

## 6. Design Decisions

Row-level triggers validate individual records, while statement-level triggers handle course capacity and maintenance mode. The trg_support_pkg centralizes error handling, and reg_util_pkg handles score rounding and grade calculation

## 7. Required Questions

Question 1: Mutating-table error

ORA-04091 occurs when a row-level trigger queries its own table while it is being modified. Using an AFTER statement-level trigger solves this problem by checking capacity after the row modifications.

Question 2: ALTER TRIGGER

ALTER TRIGGER is a DDL command that causes implicit commits. Therefore, trigger management must be separated from Go-Live testing to avoid committing test data.

Question 3: Redundant checks

Student status, course capacity and GPA validation are now handled by triggers. Keeping these checks in the registrar package can provide earlier error messages, while triggers protect direct database operations.

## 8. Lessons Learned

automatic data validation
audit trails
exception handling and transaction management.

## 9. Challenges Faced

Transaction management
Mutating-table error
Debugging
Trigger execution orde

## 10. Conclusion

The project is designed to improve data integrity, automate registrar rules and track enrollment changes using PL/SQL triggers and packages.