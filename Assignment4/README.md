Assignment 4: PL/SQL Database Integration & Batch Processing

Student Name:	Senga Samuel Beni
Student ID:	24002
Course:	PL/SQL Database Development

1. Module organisation
   
The codebase for Assignment 4 is structured into five modular, sequentially executable SQL scripts. This modular architecture enforces a clean separation of concerns across baseline setup, business rule functions, core transactional procedures, batch reporting utilities, and full integration testing.
•	01_setup_and_baseline.sql: Establishes the core database schema, sequences, and log tables (`REGISTRAR_LOG`). It sets up the 75 baseline enrollment records and baseline test data.
•	02_functions.sql: Implements modular scalar business logic helper functions, including `fn_can_enroll` (validating rules R1–R4), `fn_letter_grade` (R5), `fn_seats_left` (R6), `fn_student_average` (R7), and `fn_student_name`.
•	03_procedures.sql: Contains core transactional procedures: `pr_log_action` (R8 logging engine), `pr_enroll_student` (atomic enrollment request execution), and `pr_record_score` (grade entry with dynamic rounding and logging).
•	04_batch_and_reports.sql: Features administrative batch processing utilities: `pr_recalculate_gpa` (single student GPA update with R9 status changes), `pr_recalculate_all_gpas` (batch processor across active students), and `pr_course_report` (formatted summary generation).
•	05_registration_day_test.sql: Serves as the master end-to-end integration test. It executes 15 test scenarios (T1–T15) within a single atomic transaction block using bind variables (`:v_last_log`) to verify execution logs before issuing a final `ROLLBACK`.

2. Phase 3 Comparison with Phase 0 GPA Check

A key requirement of Phase 3 was running the batch GPA recalculation procedure (`pr_recalculate_all_gpas`) and comparing the resulting GPA distribution and student status updates against the initial Phase 0 baseline counts.
Metric / Aspect	Phase 0 Baseline State	Phase 3 Post-Batch Recalculation
GPA Calculation Basis	Static baseline GPA stored initially in `STUDENTS` table.	Dynamically recomputed averages based on valid numeric scores from `ENROLLMENTS` via `fn_student_average`.
Student Status Updates (R9)	Unverified status assignments prior to batch evaluation.	Automated status transitions: students with recalculated GPA < 2.0 updated to 'Probation'; students with GPA >= 2.0 updated to 'Active'.
Audit Logging (R8)	Initial log entries logged during baseline setup.	Audit logs populated with `GPA_UPDATE` actions for every student whose calculated GPA differed from their previous record.

3. Lessons Learned

•	PL/SQL vs SQL Feature Compatibility: Discovered that certain ANSI SQL constructs, such as `IS DISTINCT FROM`, are natively supported in Oracle SQL queries but are not supported by the PL/SQL procedural parser inside conditional statements (`IF` statements). Replacing `IS DISTINCT FROM` with standard null-safe boolean comparison logic (`(A IS NULL AND B IS NOT NULL) OR ...`) ensured clean compilation.
•	Atomic Integration Testing with ROLLBACK: Learned how to construct full-suite integration tests (`05_registration_day_test.sql`) using PL/SQL block scoping and SQL*Plus bind variables (`VARIABLE v_last_log NUMBER`). By storing the baseline log count before running test scenarios and issuing a final `ROLLBACK`, tests remain 100% idempotent and repeatable.
•	Dynamic Cursor Processing & Modular Business Rules: Standardized multi-request processing using cursor loops (`FOR r IN c_requests`) and centralized rules inside reusable stored functions (`fn_can_enroll`), drastically reducing code duplication across procedure calls.
•	IDE Execution Context in Oracle SQL Developer: Re-emphasized the distinction between executing individual SQL lines (`Ctrl+Enter`) versus running entire script blocks (`F5`). Running whole scripts ensures bind variables remain within active session scope and produces clean combined script outputs.

4. Challenges Faced During Assignment 4

•	PL/SQL Compiler Error (PLS-00103 on IS DISTINCT FROM): Encountered `PLS-00103: Encountered the symbol 'DISTINCT'` during procedure compilation in `03_procedures.sql` and `04_batch_and_reports.sql`. The issue was resolved by refactoring the change detection check into explicit PL/SQL null-safe comparisons.
•	Bind Variable Scope & Empty Log Verification: During Phase 4 Step 6 verification, highlighting only the SQL query caused `:v_last_log` to evaluate to null/zero, returning 0 rows fetched. Resolving this required running the entire script execution block via `F5` without text selection.
•	Git Divergent History & Force-Push Resolution: After amending commit messages locally (`git commit --amend`) following initial remote pushes, Git rejected standard `git push` attempts due to non-fast-forward updates. This was resolved using `git fetch` and `git push --force-with-lease` / `git push -f` to synchronize the repository branch cleanly.
•	Network Interruption During Remote Sync: Experienced intermittent network socket errors (`RPC failed; curl 6 Could not resolve host`) during remote Git operations. Resolved by re-trying the remote push once connectivity stabilized.
