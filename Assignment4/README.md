# AUCA Registrar Module — Assignment 4

**Course:** INSY 8311 — Database Development with PL/SQL  
**Student:** Mazimpaka Ikirezi Ora Lesly  
**Student ID:** 27802  
**Database:** Oracle Database — XEPDB1  
**Connection:** LECTURER  
**Git branch:** `27802_Mazimpaka_Ora_Lesly_Assignment4`

## 1. Project overview

The AUCA Registrar Module uses standalone PL/SQL functions and procedures to check enrollment eligibility, register students, record scores, calculate GPAs, log actions, and produce course reports. It applies business rules R1–R9.

Functions do not modify data. Procedures do not issue `COMMIT` or `ROLLBACK`; transaction control belongs to the calling script.

## 2. Folder organisation

```text
Assignment4/
├── 01_setup_and_baseline.sql
├── 02_functions.sql
├── 03_procedures.sql
├── 04_batch_and_reports.sql
├── 05_registration_day_test.sql
└── README.md
```

Save the submission PDF in this folder as:

`27802_Mazimpaka_Ora_Lesly_Assignment4.pdf`

Run the SQL scripts in numerical order using the `LECTURER` connection in `XEPDB1`.

## 3. Objects implemented

### Phase 0 — Setup and baseline

Created `REGISTRAR_LOG` with an action check constraint and `REGISTRAR_LOG_SEQ`. Produced the capacity overview, GPA comparison, and students-waiting-for-grades queries.

### Phase 1 — Helper functions

- `FN_LETTER_GRADE`
- `FN_STUDENT_NAME`
- `FN_SEATS_LEFT`
- `FN_STUDENT_AVERAGE`
- `FN_CAN_ENROLL`

`FN_CAN_ENROLL` returns `VARCHAR2` messages such as `OK`, `STUDENT NOT FOUND`, and `COURSE FULL`. This allows the status to be selected and displayed in SQL. A PL/SQL `BOOLEAN` is not an ordinary SQL query-column value in this assignment's SQL context.

### Phase 2 — Core procedures

- `PR_LOG_ACTION`
- `PR_ROUND_SCORE`
- `PR_ENROLL_STUDENT`
- `PR_RECORD_SCORE`
- `PR_RECALCULATE_GPA`

The procedures centralise logging, round scores to the nearest 0.5, check enrollment eligibility, assign grades, and recalculate GPAs.

### Phase 3 — Batch processing and reports

- `PR_RECALCULATE_ALL_GPAS`
- `PR_COURSE_REPORT`

The batch procedure uses a cursor FOR loop over Active students. The report uses an explicit outer course cursor and a parameterized inner enrollment cursor. It reports instructor, seats left, graded count, average score, and grade distribution.

### Phase 4 — Registration Day integration test

The test simulated seven enrollment requests, four score operations, two GPA recalculations, a Computer Science report, log verification, object-status verification, and rollback.

## 4. Baseline results

- 15 courses appeared in the capacity overview.
- Student `1050` had stored GPA `3.00`, calculated GPA `3.62`, difference `0.62`.
- Students `1001`, `1003`, `1007`, and `1009` each had one enrollment without a score.

## 5. Registration Day actual results

| Test | Expected result | Actual result |
|---|---|---|
| T1 — Enroll 1010 in 103 | Enrolled | Enrolled: Jack Anderson in CS202 |
| T2 — Enroll 1001 in 101 | ALREADY ENROLLED | ALREADY ENROLLED |
| T3 — Enroll 1016 in 110 | GPA TOO LOW | GPA TOO LOW |
| T4 — Enroll 1049 in 104 | STUDENT NOT ACTIVE | STUDENT NOT ACTIVE |
| T5 — Enroll 1020 in 115 | COURSE FULL | COURSE FULL |
| T6 — Enroll 9999 in 101 | STUDENT NOT FOUND | STUDENT NOT FOUND |
| T7 — Enroll 1030 in 999 | COURSE NOT FOUND | COURSE NOT FOUND |
| T8 — Score 87.3 for 1010 in 103 | 87.5 (B) | 87.5 (B) |
| T9 — Score 91.2 for enrollment 3 | 91 (A) | 91 (A) |
| T10 — Score 105 for enrollment 5 | Rejected; unchanged | Rejected: score must be between 0 and 100 |
| T11 — Score 80 for enrollment 9999 | Enrollment not found | Rejected: enrollment not found |
| T12 — GPA of 1001 | 3.80 → 3.57 | 3.8 → 3.57 |
| T13 — GPA of 1010 | 2.80 → 3.05 | 2.8 → 3.05 |
| T14 — Log counts | ENROLL 1; ENROLL_REJECTED 6; SCORE 2; SCORE_REJECTED 2; GPA_UPDATE 2 | All counts matched |
| T15 — After rollback | 75 enrollments; no test log rows | 75 enrollments; 0 log rows |

All five functions, five Phase 2 procedures, and two Phase 3 procedures were reported as `VALID`.

## 6. Design decisions

- **VARCHAR2 instead of BOOLEAN:** the enrollment-check function returns readable messages that can be selected in SQL and printed by procedures.
- **Reusable logic:** helper functions are called by procedures rather than duplicating the same rules.
- **Centralised logging:** procedures use `PR_LOG_ACTION` to record actions with the database user and time.
- **Transaction control:** the integration test controls the transaction and rolls back its test changes.

## 7. Lessons learned and challenges

The project provided practice with standalone functions and procedures, `IN`, `OUT`, and `IN OUT` parameters, default values, positional and named notation, cursor FOR loops, explicit and parameterized cursors, exception handling, and transaction control.

A key challenge was compiling dependent procedures in the correct order. A procedure that calls another procedure must be compiled after the called procedure exists and is valid. Another challenge was checking the real database columns before writing the course report; the `COURSES` table stores `INSTRUCTOR` and `DEPARTMENT` directly.

## 8. Final verification

After the Registration Day rollback:

- `ENROLLMENTS` contained **75** rows.
- `REGISTRAR_LOG` contained **0** rows.
- All **12** functions and procedures were shown as `VALID`.

## 9. Submission checklist

- [x] Student name and ID added.
- [x] All five SQL scripts saved in `Assignment4/`.
- [x] Each phase committed and pushed separately to the assignment branch.
- [ ] Add clear screenshots of baseline outputs and test results to the submission PDF.
- [ ] Include complete code for every function and procedure in the PDF if required by the assignment instructions.
- [ ] Save the PDF as `27802_Mazimpaka_Ora_Lesly_Assignment4.pdf` in `Assignment4/`.
- [ ] Commit and push the final README and PDF to the assignment branch.
