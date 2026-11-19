# AUCA Registrar Module – Procedures and Functions

## Student Information

- **Student Name:** Isaro Rubagumya Roxane
- **Student ID:** 28762
- **Course:** INSY 8311 – Database Development with PL/SQL
- **Assignment:** Assignment 4 – The AUCA Registrar Module
- **Branch Name:** `28762_Isaro_Rubagumya_Roxane_assignment4`
- **Report File:** `28762_Isaro_Rubagumya_Roxane_assignment4.pdf`

## 1. Project Overview

This project implements a Registrar Module for the AUCA database using Oracle PL/SQL. It uses functions, procedures, cursors, exception handling, and transactions to support student enrollment, score recording, GPA calculation, and course reporting.

The project is organized into five SQL scripts. Each script covers a different phase of the assignment.

## 2. Project Files

| File | Description |
|---|---|
| `01_setup_and_baseline.sql` | Prepares the database and checks the initial data. |
| `02_functions.sql` | Creates and tests the required functions. |
| `03_procedures.sql` | Creates the procedures for registrar operations. |
| `04_batch_and_reports.sql` | Handles batch GPA processing and reporting. |
| `05_registration_day_test.sql` | Runs the registration-day test scenario. |
| `README.md` | Explains the project and how to run it. |
| `28762_Isaro_Rubagumya_Roxane_assignment4.pdf` | Contains the assignment report and test evidence. |

## 3. Main Database Rules

The Registrar Module applies rules when processing enrollment and scores:

- A student must exist before an enrollment can be processed.
- A student must have an eligible status.
- A student must meet the required GPA condition.
- A student cannot enroll in the same course more than once.
- A course must exist and have available seats.
- A score must be between 0 and 100.
- An enrollment must exist before a score can be recorded.
- GPA is recalculated using the available graded courses.

## 4. Implementation Phases

### Phase 0 – Database Setup and Baseline

The database setup script prepares the required registrar objects and checks the initial database records.

The baseline checks include enrollment information, course capacity, GPA information, and records that are waiting for grades.

**Script:** `01_setup_and_baseline.sql`

### Phase 1 – Functions

Five functions were implemented:

1. `FN_LETTER_GRADE` – Determines the letter grade from a numerical score.
2. `FN_STUDENT_NAME` – Returns a student's name using the student ID.
3. `FN_SEATS_LEFT` – Calculates the remaining seats in a course.
4. `FN_STUDENT_AVERAGE` – Calculates a student's average score.
5. `FN_CAN_ENROLL` – Checks whether a student meets the enrollment requirements.

The functions were tested using SQL queries, and their compilation status was checked through `USER_OBJECTS`.

**Script:** `02_functions.sql`

### Phase 2 – Procedures

Five procedures were implemented and tested:

1. `PR_LOG_ACTION` – Records registrar activities in the log table.
2. `PR_ROUND_SCORE` – Rounds a score to the nearest half point.
3. `PR_ENROLL_STUDENT` – Processes a student's enrollment request.
4. `PR_RECORD_SCORE` – Records valid scores and handles invalid requests.
5. `PR_RECALCULATE_GPA` – Recalculates a student's GPA.

The combined procedure test produced the following results:

| Test | Result |
|---|---|
| Log action | Executed successfully |
| Score rounding | 87.3 rounded to 87.5 |
| Enrollment | Jack Anderson enrolled in CS202 |
| Duplicate enrollment | Rejected: ALREADY ENROLLED |
| Valid score | 91 recorded as grade A |
| Invalid score | Rejected: Score must be between 0 and 100 |
| Missing enrollment | Rejected: Enrollment not found |
| GPA for student 1001 | Changed from 3.80 to 3.57 |
| GPA for student 1010 | Changed from 2.80 to 2.82 |

The test used a savepoint and rollback to protect the original database records.

**Script:** `03_procedures.sql`

### Phase 3 – Batch Processing and Reports

This phase implements batch GPA processing and reporting procedures.

The batch processing procedures recalculate GPAs for eligible students and support processing with different GPA conditions.

The reporting procedures provide information about courses and departments, including enrollment and grading statistics.

**Script:** `04_batch_and_reports.sql`

### Phase 4 – Registration Day Test

This phase combines the registrar procedures into a registration-day scenario.

The test temporarily changes selected student and course conditions, processes enrollment requests, records scores, recalculates GPAs, and generates a course report.

The seven enrollment requests produced these results:

| Student ID | Course ID | Result |
|---:|---:|---|
| 1010 | 103 | Enrolled |
| 1001 | 101 | ALREADY ENROLLED |
| 1016 | 110 | GPA TOO LOW |
| 1049 | 104 | STUDENT NOT ACTIVE |
| 1020 | 115 | COURSE FULL |
| 9999 | 101 | STUDENT NOT FOUND |
| 1030 | 999 | COURSE NOT FOUND |

The score tests produced the following results:

| Test | Result |
|---|---|
| Score 87.3 | Saved as 87.5 (B) |
| Score 91.2 | Saved as 91 (A) |
| Score 105 | Rejected: Score must be between 0 and 100 |
| Score for enrollment 9999 | Rejected: Enrollment not found |

The GPA recalculation results were:

| Student ID | Old GPA | New GPA |
|---:|---:|---:|
| 1001 | 3.80 | 3.57 |
| 1010 | 2.80 | 3.05 |

The Computer Science course report showed:

- Total courses: 10
- Active enrollments: 59
- Graded enrollments: 56
- Average score: 84.95
- Grade distribution: A = 24, B = 23, C = 9, D = 0, F = 0

The required database functions and procedures were checked, and all 12 required objects showed a `VALID` status.

At the end of the test, the transaction was rolled back. The verification showed:

- Total enrollments: 75
- Remaining test log records: 0
- Student 1049 status restored to Active
- Course 115 maximum capacity restored to 35

This confirmed that the temporary test changes were not retained.

**Script:** `05_registration_day_test.sql`

## 5. How to Run the Project

1. Open Oracle SQL Developer.
2. Connect to the correct Oracle database and schema.
3. Open `01_setup_and_baseline.sql` and execute it.
4. Open and execute `02_functions.sql`.
5. Open and execute `03_procedures.sql`.
6. Open and execute `04_batch_and_reports.sql`.
7. Open and execute `05_registration_day_test.sql`.
8. Review the execution output and verification queries.
9. Compare the results with the screenshots included in the assignment report.

Run the scripts in the order shown because later phases depend on objects created in earlier phases.

## 6. Conclusion

The AUCA Registrar Module demonstrates how Oracle PL/SQL can be used to manage enrollment requests, record scores, calculate student GPAs, and generate reports.

The project uses functions and procedures to organize database operations, validation rules to handle incorrect requests, and transaction control to protect the original data during testing.

The registration-day test demonstrated successful enrollment processing, rejection of invalid requests, score recording, GPA recalculation, reporting, and rollback verification.

## 7. Report and Evidence

The assignment report is saved as:

`28762_Isaro_Rubagumya_Roxane_assignment4.pdf`

It contains the implementation and screenshots showing the actual execution and test results for the assignment phases.