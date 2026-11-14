Adventist University of Central Africa
Course Code and Name: INSY 8311 – Database Development with PL/SQL
Name: Dukuze Hubert Tobi ID: 29673

 Phase 0: Setup and SQL Baseline
What I Learned
01.How to verify initial record counts across STUDENTS, COURSES, and ENROLLMENTS before writing PL/SQL code.
02.How to create the REGISTRAR_LOG audit table and REGISTRAR_LOG_SEQ sequence.
03.How to capture Oracle session metadata automatically using USER and SYSDATE.
 Challenges
01.Matching column data types in REGISTRAR_LOG to support all five audit action types (ENROLL, ENROLL_REJECTED, SCORE, SCORE_REJECTED, GPA_UPDATE).
02.Allowing optional columns such as course_id to accept NULL values during GPA updates without constraint errors.
  Conclusion
01.Created a verified database baseline before introducing automated procedures.
02.Established a reliable audit table structure used across all subsequent phases.
Phase 1: Helper Functions
 What I Learned
01.How to encapsulate grading, seat availability, and eligibility rules inside read-only PL/SQL functions.
02.How to use %TYPE anchored variables and CASE expressions for clean conditional logic.
03.How to handle NO_DATA_FOUND exceptions by returning safe values (NULL or 0) so functions never break SQL SELECT      queries.
 Challenges
01.Ordering validation checks inside fn_can_enroll to follow the exact priority of rules R1–R5.
02.Ensuring missing student/course IDs (STUDENT NOT FOUND, COURSE NOT FOUND) are caught before checking status, duplicate  enrollment, seat capacity, or GPA thresholds.
 Conclusion
01.Built and verified all 5 helper functions (fn_letter_grade, fn_student_name, fn_seats_left, fn_student_average, fn_can_enroll).
02.Eliminated duplicate SQL queries by reusing these functions inside Phase 2 and Phase 3 procedures.
  Phase 2: Core Procedures
 What I Learned
01.How to build transactional procedures using IN, OUT, and IN OUT parameters.
02.How to implement half-point score rounding inside pr_round_score.
03.How to enforce Rule R9 by keeping COMMIT and ROLLBACK out of all stored functions and procedures so callers control transactions.
  Challenges
01.Encountered ORA-06519: active autonomous transaction detected and rolled back when testing an early version of pr_log_action that used PRAGMA AUTONOMOUS_TRANSACTION.
02.Resolved the error by removing PRAGMA AUTONOMOUS_TRANSACTION and recompiling pr_log_action so all audit inserts share the caller's transaction.
 Conclusion
01.Compiled and tested all 5 core procedures (pr_log_action, pr_round_score, pr_enroll_student, pr_record_score, pr_recalculate_gpa).
02.Verified that enrollments, score updates, GPA recalculations, and audit logs execute atomically under caller control.
  Phase 3: Batch Processing and Reports with Cursors
 What I Learned
01.How to use an implicit cursor FOR loop (pr_recalculate_all_gpas) for clean batch updates across active students.
02.How to use an explicit cursor (OPEN, FETCH, CLOSE) paired with a parameterized inner cursor (pr_course_report) to calculate course statistics and A–F grade counts.
03.How to invoke procedures using both positional and named (=>) parameter notation.
  Challenges
01.Encountered ORA-00904: "DEPARTMENT_NAME": invalid identifier when compiling pr_course_report.
02.Fixed the query by joining COURSES to DEPARTMENTS on department_id and filtering on d.name.
  Conclusion
01.Verified bulk GPA recalculations across all active students with customizable minimum graded course thresholds.
02.Generated accurate course enrollment and grade distribution reports filtered by department or across all departments.
  Phase 4: Registration Day Integration Test
 What I Learned
01.How to write an end-to-end anonymous PL/SQL test block that simulates a full registration day (T1–T15).
02.How to validate both successful operations and business-rule rejections in a single run.
03.How to verify object compilation status via USER_OBJECTS and restore the database cleanly using ROLLBACK.
  Challenges
01.Accounting for prior session state changes (from running the Task 3.1 batch GPA update earlier in the same session)  when reviewing starting GPAs and log counts in T12, T14, and T15.
02.Confirming that ROLLBACK completely undid every Phase 4 enrollment, score change, GPA update, and audit log entry.
  Conclusion
01.Confirmed all 12 stored PL/SQL objects (5 functions and 7 procedures) have STATUS = VALID in USER_OBJECTS.
02.Verified that all test cases (T1–T15) passed and the database returned cleanly to its pre-test state.