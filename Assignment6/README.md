# Assignment 6 – Database Triggers

**Student ID:** 29204  
**Student Name:** Uwanyana Ornella

## 1. Project Description

This assignment is about using PL/SQL triggers to protect student, course and enrollment data. The triggers check information before it is saved, prevent invalid changes and record enrollment activities.

## 2. Files and Execution Order

Run the SQL files in this order:

1. `01_setup_and_baseline.sql`
2. `02_trg_support_pkg.sql`
3. `03_validation_triggers.sql`
4. `04_audit_cascade_triggers.sql`
5. `05_report_pkg_audit.sql`
6. `06_go_live_test.sql`
7. `07_trigger_management.sql`

## 3. What I Learned

I learned how triggers can validate data, prevent invalid operations, update related records and keep an audit history. I also learned how to test triggers and manage them in Oracle SQL Developer.

## 4. Questions

**Question 1: Why is a statement-level trigger used for the capacity check?**

A statement-level trigger checks the enrollments after the whole statement finishes. This helps avoid the mutating-table problem that can happen when a row-level trigger checks the same table being changed.

**Question 2: What happens when ALTER TRIGGER is used?**

ALTER TRIGGER is a DDL command. DDL commands cause an automatic commit of pending changes. That is why trigger management is kept separate from the Go-Live test.

**Question 3: Which checks in Assignment 5 are now also handled by triggers?**

The checks for active students, course capacity and course eligibility are now enforced by triggers. Some checks can still be kept in the package to give users clear messages before they try an operation.

## 5. Test Results

The Go-Live tests were run and rolled back. The final database showed:

- Students: 50
- Enrollments: 76
- Audit records: 0
- Course 115 maximum students: 3

The audit report showed 0 inserts, 73 updates and 0 deletes. Some starting database values were different from the expected assignment results, so the actual results were recorded.