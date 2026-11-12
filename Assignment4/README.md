# Assignment 4 – AUCA Registrar Module
Name: ABIJURU Annabelle Marie Pierre
ID: 28929

## How the module is organised
## Design decisions
## Phase 3 vs Phase 0 GPA check
## Lessons learned
## Challenges

The project is organised into five SQL files that must be executed in order, from 01 to 05 and also the order is important because some functions and procedures depend on objects created in earlier files.

01_setup_and_baseline.sql it creates the REGISTRAR_LOG table and its sequence. It also contains the three baseline SQL queries: capacity overview, GPA check, and waiting for grades.

02_functions.sql it contains five helper functions: fn_letter_grade, fn_student_name, fn_seats_left, fn_student_average, and fn_can_enroll.

03_procedures.sql it contains five procedures: pr_log_action, pr_round_score, pr_enroll_student, pr_record_score, and pr_recalculate_gpa.

04_batch_and_reports.sql contains pr_recalculate_all_gpas and pr_course_report for batch GPA recalculation and course reporting.

05_registration_day_test.sql  Contains the Registration Day integration test (T1–T15) and also it tests the different operations in one transaction and ends with ROLLBACK.


  Why fn_can_enroll Returns VARCHAR2 Instead of BOOLEAN

I chose VARCHAR2 instead of BOOLEAN because SQL in the Oracle version used for this assignment does not support BOOLEAN as a SQL data type.Another reason is that the function needs to explain why a student cannot enroll in a course. Instead of returning only TRUE or FALSE, it returns messages such as STUDENT NOT FOUND, STUDENT NOT ACTIVE, COURSE FULL, and GPA TOO LOW, which makes it easier to identify which enrollment rule was not satisfied.

What Happens When a BOOLEAN Function Is Used in SELECT?

In the Oracle version used for this assignment, a PL/SQL BOOLEAN function cannot be directly used as a normal SQL SELECT result because SQL does not support that return type in this version.Attempting to use such a function in a SELECT statement can produce an error such as ORA-00902: invalid datatype, A BOOLEAN function can be used inside PL/SQL code. This is why VARCHAR2 was a suitable choice for fn_can_enroll. other designs
Functions do not change data: Functions only retrieve or calculate information, This allows them to be called inside SQL SELECT statements.

Transaction control (R9): I did not use COMMIT or ROLLBACK inside functions and procedures. The calling program decides whether to save or undo changes. This allowed my Phase 4 test to use ROLLBACK and restore the database after testing.

Centralised logging: I used pr_log_action to avoid repeating logging code.

Using %TYPE: I used %TYPE to match variable and parameter types with database columns.

Using SQL%ROWCOUNT: I used it to check whether an enrollment record was updated.

Using IN OUT: I used it in pr_round_score to receive, modify, and return the rounded score.

Phase 3 Results and Comparison with Phase 0.

Phase 0 found one student (1050, Xander Morris) with a GPA difference greater than 0.5 (3.00 compared to 3.62),In Phase 3, the default procedure call changed 47 GPAs, while the call with p_min_graded => 3 changed 5 GPAs. Both calls had 0 unchanged GPAs.The results differ because Phase 0 only identifies GPA differences greater than 0.5, while Phase 3 updates eligible students whenever their GPA changes. With p_min_graded => 3, only students with at least 3 graded courses are processed. Therefore, fewer students qualify, and only 5 GPAs were changed.”


The lesson i learned in this assignment, I learned how IN, OUT, and IN OUT parameters work when passing and returning values in procedures and also how to call procedures by passing arguments in their correct order or by using parameter names.

 I learned how default values allow procedures to be called without providing every parameter and also  I learned how to use explicit cursors, cursor FOR loops, and cursors with parameters to process database records. 

And I also learned  the importance of reusing existing functions and procedures instead of repeating the same logic and also learned how test several database operations within one transaction and use ROLLBACK to undo the changes.

The challenges i faced during the development and testing of the module, I experienced some differences between the expected results and my actual database results. one challenged  occurred during T13, where the GPA result was 3.50 instead of the expected 3.05. Another difference occurred during T15, where the enrollment count was 70 instead of the expected 75. after investigating in my database , I found that enrollment records 8, 20, 26, 50, and 70 were missing and i also found that student 1010 had no existing enrollments.These differences were caused by the data in my database, not by the module code the expected results are based on the lecturer's lab database, which contains 75 enrollments, With the expected starting data, the results should match the expected GPA of 3.05 in T13 and 75 enrollments in T15 after ROLLBACK.














