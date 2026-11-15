# PLSQL_2026_2027_1_E

# PL/SQL ASSIGNMENT 4 – AUCA REGISTRAR MODULE

## 1. Project Description

This project contains SQL and PL/SQL solutions for Database Development Assignment 4. It demonstrates how to manage student registration, record scores, calculate GPA, generate course reports, and keep a log of registrar activities using Oracle SQL and PL/SQL.

The assignment covers SQL baseline queries, functions, procedures, validation rules, exception handling, batch processing, reporting, and transaction control.


## 3. Requirements

Before running the SQL files, ensure that you have:

- Oracle Database installed and running.
- Oracle SQL Developer installed.
- Access to the lecturer-provided database schema and sample data.
- The five Assignment 4 SQL files downloaded or cloned from GitHub.

The database must contain the `STUDENTS`, `COURSES`, and `ENROLLMENTS` tables. The first script creates `REGISTRAR_LOG` and `REGISTRAR_LOG_SEQ`.

## 4. Steps to Set Up the Database

1. Start Oracle Database and open Oracle SQL Developer.
2. Connect to the correct schema (the `lecturer` connection used for testing).
3. Confirm that the `STUDENTS`, `COURSES`, and `ENROLLMENTS` tables exist.
4. Open `01_setup_and_baseline.sql` and run the setup statements if the log table and sequence have not already been created.
5. Check the baseline queries for course capacity, GPA differences, and students waiting for grades.

**Note:** Do not recreate existing lecturer tables or rerun the `CREATE TABLE` and `CREATE SEQUENCE` statements after those objects have already been created. Keep the original sample data.

## 5. Steps to Run the Assignment SQL Files

1. Download or clone the repository and open the `Assignment4` folder.
2. Open Oracle SQL Developer and connect to the correct database schema.
3. Run the SQL files in the following order using **F5 (Run Script)**:
   - `01_setup_and_baseline.sql` – log setup and baseline queries.
   - `02_functions.sql` – five helper functions and their tests.
   - `03_procedures.sql` – registrar procedures and their tests.
   - `04_batch_and_reports.sql` – batch GPA processing and course report.
   - `05_registration_day_test.sql` – end-to-end registration-day testing.
4. Enable DBMS Output when needed and read the **Script Output** panel.
5. Compare the outputs with the screenshots and explanations in the assignment report.

**Important:** The scripts contain PL/SQL blocks and test transactions. Run them in the intended order. Review any data-changing statements and rollback sections before executing them.

## 6. Description of the Assignment Tasks

## Phase 0: Setup and SQL Baseline

## Task 0.1: Registrar Log Table and Sequence

Creates REGISTRAR_LOG to record registrar actions and REGISTRAR_LOG_SEQ to generate unique log IDs.

- Lessons Learned: I learned to define table constraints and use a sequence for unique identifiers.
- Challenges Encountered: I needed to check whether the objects already existed before running the setup again.

## Task 0.2(a): Course Capacity Overview

Shows each course's capacity, active enrollments, remaining seats, and fill rate.

- Lessons Learned: I practiced LEFT JOIN, COUNT, GROUP BY, and calculated columns.
- Challenges Encountered: I needed to count only active enrollments so the remaining seats were correct.

## Task 0.2(b): GPA Check
Compares stored GPA values with GPA calculated from recorded scores.

- Lessons Learned: I practiced averages, HAVING, and comparing calculated values.
- Challenges Encountered: I needed to apply the score-to-GPA calculation consistently.

## Task 0.2(c): Waiting for Grades

Lists students who have enrollments with no recorded score.

- Lessons Learned: I practiced EXISTS, subqueries, and IS NULL.
- Challenges Encountered: I needed to distinguish missing scores from recorded scores.

## Phase 1: Helper Functions

## Function 1: FN_LETTER_GRADE

Converts a numerical score into a letter grade.

- Lessons Learned: I practiced IF and ELSIF conditions.
- Challenges Encountered: I needed to check the grade boundaries carefully.

## Function 2: FN_STUDENT_NAME

Returns a student's name or a message when the student does not exist.

- Lessons Learned: I used SELECT INTO and NO_DATA_FOUND exception handling.
- Challenges Encountered: I needed to handle an unknown student ID without stopping the test.
- Observed Result: Student 1001 returned Alice Johnson; student 9999 returned Unknown student.

## Function 3: FN_SEATS_LEFT

Calculates available seats for a course.

- Lessons Learned: I combined SQL counting with a PL/SQL function.
- Challenges Encountered: I needed to exclude enrollments that should not count toward capacity.

## Function 4: FN_STUDENT_AVERAGE

Calculates a student's average recorded score.

- Lessons Learned: I used AVG and handled missing scores.
- Challenges Encountered: I needed to calculate averages only from recorded scores.
- Observed Result: Student 1001 had 88.5, student 1010 had 70.5, and student 1050 had 90.5.

## Function 5: FN_CAN_ENROLL

Checks enrollment eligibility and returns a reason when enrollment is not allowed.

- Lessons Learned: I combined multiple business rules in one function.
- Challenges Encountered: I needed to check duplicate enrollment, student/course existence, seats, and GPA rules in the correct order.
- Observed Results: Tests returned OK, ALREADY ENROLLED, GPA TOO LOW, STUDENT NOT FOUND, and COURSE NOT FOUND.

## Phase 2: Registrar Procedures

## Task 2.1: PR_LOG_ACTION

Inserts an action record into REGISTRAR_LOG.

- Lessons Learned: I learned how a procedure can insert records using a sequence-generated ID.
- Challenges Encountered: I needed to use only the action values allowed by the log table constraint.
- Observed Result: A temporary ENROLL log entry was inserted and checked before rollback.

## Task 2.2: PR_ROUND_SCORE

Rounds a score to the required increment using an IN OUT parameter.

- Lessons Learned: I learned how IN OUT parameters return an updated value to the calling block.
- Challenges Encountered: I needed to understand how the original variable changes after the procedure runs.
- Observed Result: 87.3 was rounded to 87.5.

## Task 2.3: PR_ENROLL_STUDENT

Checks eligibility, enrolls a student when permitted, and records the result.

- Lessons Learned: I learned how to call a validation function from a procedure and then insert a record.
- Challenges Encountered: I needed to prevent duplicates and record rejected attempts.
- Observed Result: Jack Anderson was enrolled in CS202; a duplicate enrollment was rejected. The test changes were rolled back.

## Task 2.4: PR_RECORD_SCORE

Validates and rounds a score, calculates its letter grade, updates the enrollment, and logs the outcome.

- Lessons Learned: I combined input validation, helper procedures, functions, and an UPDATE statement.
- Challenges Encountered: I needed to ensure invalid scores did not update the enrollment. A missing enrollment was rejected, but the final action counts showed only one SCORE_REJECTED log entry.
- Observed Result: A score of 87.5 was recorded with grade B; an invalid score was rejected. Test changes were rolled back.

## Task 2.5: PR_RECALCULATE_GPA

Recalculates and updates the GPA of one student using recorded scores.

- Lessons Learned: I reused the average-score function in another procedure.
- Challenges Encountered: I needed to handle students with no graded courses and check the GPA formula.
- Observed Result: Student 1050's GPA changed from 3.00 to 3.62 during the test; rollback restored the previous data.

## Phase 3: Batch Processing and Reports

Task 3.1: PR_RECALCULATE_ALL_GPAS

Processes multiple students and reports how many GPA records were changed or unchanged.

- Lessons Learned: I learned how to use loops for batch processing and keep totals of processed records.
- Challenges Encountered: I needed to apply the minimum-GPA condition and interpret the changed/unchanged counts.
- Observed Results: The default run reported 50 changed and 0 unchanged. The minimum-GPA-3 run reported 0 changed and 6 unchanged. 
Changes were rolled back.

## Task 3.2: PR_COURSE_REPORT

Displays course information by department, including instructors, remaining seats, graded counts, average scores, and grade distributions.

- Lessons Learned: I practiced cursors, loops, aggregate queries, and DBMS_OUTPUT formatting.
- Challenges Encountered: I needed to display each course under the correct department with readable totals.
- Observed Result: The report displayed department totals and course details, including average scores and grade counts.

## Phase 4: Registration Day Testing

## Task 4.1: Enrollment Tests

Tests successful enrollment and rejected enrollment cases.

- Lessons Learned: I learned to test both valid and invalid enrollment requests.
- Challenges Encountered: I needed to check that each rejection matched the intended rule.

## Task 4.2: Score Tests

Tests valid scores, invalid scores, and missing enrollments.

- Lessons Learned: I learned to verify updates and rejection messages together.
- Challenges Encountered: The observed logs included one SCORE_REJECTED record, so the missing-enrollment rejection was not represented by a second rejected-score log.

## Task 4.3: GPA Tests

Tests GPA recalculation as part of the complete registration workflow.

- Lessons Learned: I learned to test the connection between recorded scores and GPA updates.
- Challenges Encountered: I needed to verify calculated values while keeping test changes temporary.

## Task 4.4: Logging and Rollback Verification

Checks the action log and restores the original database records after the integration test.

- Lessons Learned: I learned to use SAVEPOINT and ROLLBACK for safe testing.
- Challenges Encountered: I needed to confirm that both enrollment and log counts returned to their original values.
- Observed Action Counts: ENROLL = 1, ENROLL_REJECTED = 6, GPA_UPDATE = 2, SCORE = 2, SCORE_REJECTED = 1.
- After Rollback: 75 enrollments and 0 registrar log records.

## 7. Lesson learned
Through this assignment, I practiced SQL queries, PL/SQL functions and procedures, validation rules, exception handling, GPA calculations, logging, batch processing, and report generation. I also gained experience testing both successful and rejected operations and using savepoints and rollback to protect the original database data.

## 8. Conclusion
Assignment 4 demonstrates how Oracle SQL and PL/SQL can support an AUCA Registrar Module. The five scripts cover setup, helper functions, registrar procedures, batch processing, reporting, and integration testing. The tests showed that the main operations worked and that rollback restored the original records. The remaining logging difference for a missing enrollment is documented as a point for improvement.