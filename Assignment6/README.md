# PL/SQL Assignment 6 — GUARDING THE REGISTRAR'S DATA : TRIGGERS

NAMES: Ghislaine Isimbi  
ID: 28036  
INSY 8311 — Database Development with PL/SQL  

## 1. Project overview

I added triggers to the AUCA Registrar Module so the same rules apply when someone runs SQL directly in SQL Developer. For example, the database rejects an enrollment when a course is full. If a student is suspended, it drops their Active enrollments and records the changes in the audit table.

## 2. How to run the scripts

Use Oracle SQL Developer and connect to the assignment schema in `XEPDB1`. The assignment uses `LECTURER`. I ran the tests below under `SYSTEM` in my local `XEPDB1` database. The target schema needs the lab tables and data plus the Assignment 5 packages, including `REG_CONSTANTS_PKG`, `REG_UTIL_PKG`, and `REPORT_PKG`.
 
Run the SQL files in the following order using **F5 (Run Script)**

1. `01_setup_and_baseline.sql` - Creates the audit table and sequence and runs the three baseline queries. 
2. `02_trg_support_pkg.sql` - Defines shared error codes and the session-level maintenance flag. 
3. `03_validation_triggers.sql` - Installs checks for student details, enrollment eligibility, scores, grades, and course changes. 
4. `04_audit_cascade_triggers.sql` - Installs auditing, the status cascade, the capacity check, and maintenance protection. 
5. `05_report_pkg_audit.sql` - audit_report to the existing report package. 
6. `06_go_live_test.sql` - Runs G1–G17 in one transaction, prints the audit report, rolls back, and verifies the restored data in G18. 
7. `07_trigger_management.sql` - Tests disabling and re-enabling auditing, checks object status, and reruns the baseline queries. 

## 3. Trigger firing order for an enrollment insert

- 1  Before the statement `TRG_ENROLLMENTS_MAINTENANCE` blocks the statement if maintenance is on in the session. 
- 2  Before each row `TRG_ENROLLMENTS_BEFORE_INSERT` sets defaults and checks student status and GPA. `TRG_ENROLLMENTS_SCORE` validates and rounds the score and derives the grade. Their relative order is unspecified. 
- 3  After each row `TRG_ENROLLMENTS_AUDIT` records the stored values, database user, and time.
- 4  After the statement `TRG_ENROLLMENTS_CAPACITY` checks Active enrollment totals. If it raises an error, Oracle undoes the insert and its audit entries.

The score trigger reuses the Assignment 5 rounding and letter-grade functions. The validation triggers use the error constants and messages in `TRG_SUPPORT_PKG`. Audit entries share the enrollment transaction, so they roll back with the changes they record.

## 4. What I saw in SQL Developer


1. Phase 0 baseline - 13 grade mismatches, 0 courses over capacity, 0 student formatting issues 
2. G1 - 71 scored enrollments updated and 0 grade mismatches during the test 
3. G7 - Suspending student 1049 dropped enrollment 59 
4. G10 - `ORA-20103` blocked the fourth Active enrollment in ENG101. The count stayed at 3. 
5. G12 - Score 87.3 was stored as 87.5 with grade B 
6. G17 - 1 insert, 73 updates, 0 deletes. The audit report printed the same totals. 
7. G18 - After rollback, 75 enrollments, 50 students, 35 seats for course 115, and 0 audit rows 
8. Trigger management - The update affected one row with auditing disabled and wrote no audit row. After rollback and re-enabling, all eight triggers were valid and enabled. 
9. Final baseline - 13 grade mismatches, 0 courses over capacity, 0 formatting issues. G1's corrections were rolled back. 

## 5. Lecturer's questions

### Why did the row-level capacity check fail?

I first tried counting the Active enrollments inside the row trigger. When I ran `INSERT ... SELECT`, Oracle raised `ORA-04091` because the trigger was reading `ENROLLMENTS` while the insert was changing it. I moved the count to an `AFTER STATEMENT` trigger so it runs after the insert has processed all its rows.

### Why is trigger management separate from Go-Live?

`ALTER TRIGGER` is DDL and implicitly commits pending changes. In the management test, I rolled back the update before turning the audit trigger back on. Putting those `ALTER TRIGGER` commands in script 07 lets script 06 roll back all its test changes together.

### Which Assignment 5 checks are duplicated?

The triggers now enforce the Active-student, course-capacity, and 500-level GPA rules for enrollment inserts. Package checks can give earlier feedback to callers. Keeping both implementations requires keeping their rules in sync.

## 6. Challenges and lessons learned

The first time I checked G17, I got 145 updates. The audit report showed two different times, which helped me see that the count included changes from an earlier run. After the rollback, I checked that the audit table was empty and ran the whole script again. This time I got 73 updates.