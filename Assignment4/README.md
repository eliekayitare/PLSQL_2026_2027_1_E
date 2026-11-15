# INSY 8311 – Assignment 4

**Student Name:** Ishimwe Vanessa  
**Student ID:** 27968  
**Course:** Database Development with PL/SQL  
**Database:** Oracle Database – XEPDB1  
**Schema:** LECTURER  

---

## 1. Project Overview

This assignment implements a Registrar Module using Oracle PL/SQL. The system manages student enrollment, course capacity, score recording, grade calculation, GPA updates, and registrar activity logging.

The implementation uses PL/SQL functions, procedures, cursors, exception handling, SQL statements, and transaction control to enforce the registrar business rules.

## 2. Project Structure

```text
Assignment4/
├── 01_setup_and_baseline.sql
├── 02_functions.sql
├── 03_procedures.sql
├── 04_batch_and_reports.sql
├── 05_registration_day_test.sql
├── README.md
└── Ishimwe_Vanessa_Assignment4.pdf
```

### Phase 0: Setup and Baseline

File: `01_setup_and_baseline.sql`

- Created or verified the REGISTRAR_LOG table.
- Created or verified the REGISTRAR_LOG_SEQ sequence.
- Checked course capacity and active enrollments.
- Identified students with GPA differences greater than 0.5.
- Identified students with ungraded enrollments.

### Phase 1: Functions

File: `02_functions.sql`

Implemented five functions:

1. `fn_letter_grade` – Converts scores into letter grades.
2. `fn_student_name` – Returns a student's full name.
3. `fn_seats_left` – Calculates available course seats.
4. `fn_student_average` – Calculates the average of graded scores.
5. `fn_can_enroll` – Checks whether a student is eligible to enroll.

### Phase 2: Procedures

File: `03_procedures.sql`

Implemented five procedures:

1. `pr_log_action` – Records registrar activities.
2. `pr_round_score` – Rounds scores to the nearest 0.5.
3. `pr_enroll_student` – Processes student enrollment.
4. `pr_record_score` – Validates and records student scores.
5. `pr_recalculate_gpa` – Recalculates an individual student's GPA.

### Phase 3: Batch Processing and Reports

File: `04_batch_and_reports.sql`

Implemented two procedures:

1. `pr_recalculate_all_gpas` – Recalculates GPA for eligible active students.
2. `pr_course_report` – Displays course information, available seats, average scores, and grade distributions.

### Phase 4: Registration Day Testing

File: `05_registration_day_test.sql`

Tested:
- Successful enrollment.
- Rejected enrollment requests.
- Score recording and validation.
- GPA recalculation.
- Computer Science course reporting.
- Registrar activity logging.
- Database rollback and restoration.

## 3. Business Rules Implemented

- Only active students can enroll.
- A student cannot enroll in the same course more than once.
- Course capacity cannot be exceeded.
- Students enrolling in 500-level courses must have a GPA of at least 3.0.
- Scores must be between 0 and 100.
- Scores are rounded to the nearest 0.5.
- Letter grades are assigned according to the specified grading scale.
- GPA is calculated from graded enrollments and rounded to two decimal places.
- Registrar activities are recorded in REGISTRAR_LOG.
- Procedures and functions do not issue COMMIT or ROLLBACK statements.

## 4. Design Decisions

### VARCHAR2 instead of BOOLEAN

VARCHAR2 was used for functions that return enrollment eligibility results because it allows the functions to return meaningful messages such as `OK`, `COURSE FULL`, and `GPA TOO LOW`. It also makes function results easy to display and test through SQL queries.

### Reusable Functions and Procedures

Functions and procedures were separated according to their responsibilities. For example, `fn_letter_grade` is reused when recording scores, while `fn_can_enroll` validates enrollment requests. This reduces repeated code and makes the system easier to maintain.

### Transaction Management

Transaction control was handled outside the stored procedures. The registration-day tests used ROLLBACK to restore the original database records after testing.

## 5. Testing Results

The five phases were executed using Oracle SQL Developer through the LECTURER connection on XEPDB1.

### Phase 0 Results

- 15 courses were found.
- Student 1050 had a stored GPA of 3.00 and a calculated GPA of 3.62.
- Four students had ungraded enrollments.
- The registrar log initially contained zero records.

### Phase 1 Results

All five functions compiled successfully and were confirmed as VALID. Tests confirmed letter-grade assignment, student-name retrieval, seat calculation, student-average calculation, and enrollment rejection messages.

### Phase 2 Results

All five procedures compiled successfully and were confirmed as VALID. No compilation errors were returned.

### Phase 3 Results

Both procedures compiled successfully and were confirmed as VALID. The course report displayed 10 Computer Science courses with 56 graded enrollments.

### Phase 4 Results

| Action | Actual Result |
|---|---:|
| Successful enrollments | 1 |
| Rejected enrollments | 6 |
| Successful score records | 2 |
| Rejected score records | 2 |
| GPA updates | 2 |

GPA recalculation results:

| Student ID | Previous GPA | Updated GPA |
|---|---:|---:|
| 1001 | 3.80 | 3.57 |
| 1010 | 2.80 | 3.05 |

All 12 required functions and procedures were confirmed as VALID.

After rollback:
- Total enrollments: 75
- Total registrar log records: 0
- Student 1049 status: Active
- Course 115 maximum capacity: 35

## 6. Challenges and Lessons Learned

1. Learned how to create and manage PL/SQL functions and procedures.
2. Practiced using cursors to process multiple student and course records.
3. Learned how exception handling manages missing students, courses, and enrollment records.
4. Understood how SQL%ROWCOUNT checks whether an UPDATE statement affected a record.
5. Practiced transaction management using ROLLBACK to restore database records after testing.
6. Learned the importance of checking compilation status and testing stored program units.

One issue during testing was an `Unknown Command` message caused by placing a `DBMS_OUTPUT.PUT_LINE` statement outside a PL/SQL block. It was a script formatting issue and did not stop the subsequent tests.

## 7. Conclusion

The AUCA Registrar Module was implemented and tested using Oracle PL/SQL. All five phases were completed, and the required functions and procedures compiled successfully.

The registration-day tests demonstrated enrollment validation, score processing, GPA recalculation, reporting, logging, and transaction rollback.

**Student:** Ishimwe Vanessa  
**Student ID:** 27968
