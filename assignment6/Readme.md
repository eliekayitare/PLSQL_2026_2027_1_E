Names: BYIRINGIRO FRED 
ID: 20251IMA024
Course: INSY 8311 – Database Development with PL/SQL
Assignment 6: Guarding the Registrar Data

01. Project description 

This project uses Oracle PL/SQL triggers to protect registrar data, check student registration, calculate grades automatically, control the number of students in a course, and record database changes. Its main goal is to keep data correct and apply registrar rules automatically.

2. The structure of project
-- 01_setup_and_baseline.sql – Database setup
-- 02_trg_support_pkg.sql – Error handling
-- 03_validation_triggers.sql – Data validation
-- 04_audit_cascade_triggers.sql – Audit and cascade
-- 05_report_pkg_audit.sql – Audit reporting
-- 06_go_live_test.sql – System test
-- 07_trigger_management.sql – Trigger management

03. Part of Execution in project.

Run the SQL files from phase 1 to phase 7 in Oracle
SQL Developer with SERVEROUTPUT ON.

04. Baseline Results

- Grade mismatches: [Actual count]
- Capacity violations: [Actual count]
- Formatting issues: [Actual count]

05. Trigger Firing Order
  Check maintenance mode.
  Validate student registration and scores.
  Record registration changes.
  Check course capacity.

06. result of design 

Row-level triggers check each record, while statement-level triggers manage course capacity and maintenance mode. The trg_support_pkg package handles errors, and the reg_util_pkg package rounds scores and calculates grades automatically.

07. Questions

Question 1: Mutating-table error

ORA-04091 happens when a row-level trigger tries to read the same table that is being changed. Using an AFTER statement-level trigger fixes this by checking course capacity after all row changes are completed.

Question 2: ALTER TRIGGER

ALTER TRIGGER is a command used to change a trigger's settings. It causes an automatic commit, so trigger changes should be done separately from Go-Live testing to avoid accidentally saving test data.
Question 3: Redundant checks

Student status, course capacity and GPA validation are now handled by triggers. Keeping these checks in the registrar package can provide earlier error messages, while triggers protect direct database operations.

08. Challenges Faced

error for Mutating-table
Debugging
Trigger execution order

09.Lessons gain

validation of data: Check data automatically.
Audit trails: Track data changes.
Error handling: Handle errors.
Transaction management: Save or cancel changes.



10. InConclusion

This project uses PL/SQL triggers and packages to keep data correct, apply registrar rules automatically, and track changes in student registration.