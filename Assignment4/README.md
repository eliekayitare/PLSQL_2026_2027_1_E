# AUCA Registrar Module – Assignment 4

**Student:** Jarwin Monboe  
**Student ID:** 26233  
**Course:** INSY 8311 – Database Development with PL/SQL  
**Institution:** Adventist University of Central Africa (AUCA)  
**Assignment:** Assignment 4 – The AUCA Registrar Module  
**Branch:** `26233_jarwin_monboe_assignment4`

## 1. Project Description

This project implements a Registrar Module using Oracle PL/SQL. Its purpose is to help the AUCA Registrar's Office manage student enrollments, record scores, calculate student GPAs, generate course reports, and maintain an activity log.

The module uses stored functions and procedures to enforce the university's business rules. It checks enrollment requests, validates scores, updates student GPAs, and records important activities in the registrar log.

The project was completed in five phases, beginning with database setup and baseline queries and ending with a Registration Day integration test.

## 2. Project Organization

The project is organized into the following files inside the `Assignment4` folder:

| File | Description |
|---|---|
| `01_setup_and_baseline.sql` | Creates the registrar log table and sequence and runs the baseline queries. |
| `02_functions.sql` | Creates the five helper functions. |
| `03_procedures.sql` | Creates the core procedures for logging, enrollment, score recording, and GPA recalculation. |
| `04_batch_and_reports.sql` | Creates the batch GPA procedure and course reporting procedure. |
| `05_registration_day_test.sql` | Runs the Registration Day integration tests and verifies the results. |
| `README.md` | Explains the project structure, design decisions, testing, and lessons learned. |
| `26233_jarwin_monboe_assignment4.pdf` | Contains the SQL code, test screenshots, and completed Phase 4 test results. |

The SQL scripts are arranged in numerical order so they can be executed in the correct sequence.

## 3. Design Decisions

### 3.1 VARCHAR2 instead of BOOLEAN

The function `fn_can_enroll` returns `VARCHAR2` instead of BOOLEAN because it needs to return readable results such as `OK`, `STUDENT NOT FOUND`, `ALREADY ENROLLED`, and `COURSE FULL`.

I tested a BOOLEAN function using a SELECT statement in Oracle XE 21c. Oracle returned the error `ORA-00902: invalid datatype`. This helped me understand that a PL/SQL BOOLEAN cannot be returned directly as a SQL query result in this environment.

Using VARCHAR2 makes the function easier to call from SQL and allows the procedure to display the exact reason an enrollment was rejected.

### 3.2 Reusable Functions and Procedures

I used separate functions and procedures to avoid repeating the same logic.

For example:
- `fn_letter_grade` determines a student's letter grade.
- `fn_seats_left` calculates the remaining seats in a course.
- `fn_can_enroll` checks whether a student can register for a course.
- `pr_round_score` rounds scores to the nearest 0.5.
- `pr_log_action` records activities in the registrar log.

Other procedures call these objects when needed. This makes the code easier to maintain and keeps the business rules in one place.

### 3.3 How the Objects Work Together

The functions and procedures are connected so that one object can reuse the work performed by another.

Some important relationships include:

- `pr_enroll_student` calls `fn_can_enroll`, which checks student and course eligibility and calls `fn_seats_left` to check course capacity.
- `pr_record_score` calls `pr_round_score` to round the score and `fn_letter_grade` to determine the letter grade.
- `pr_recalculate_gpa` calls `fn_student_average` to calculate the student's average graded score.
- `pr_recalculate_all_gpas` calls `pr_recalculate_gpa` for eligible active students.
- `pr_course_report` calls `fn_seats_left` to display the remaining seats for each course.
- Activities that need to be recorded are passed through `pr_log_action`, which inserts the audit information into `REGISTRAR_LOG`.

This structure reduces duplicated code and makes the procedures easier to manage.

### 3.4 Transaction Management

I did not put COMMIT or ROLLBACK statements inside the stored functions and procedures.

The Registration Day test uses ROLLBACK at the end so that temporary test changes do not permanently affect the database. This allowed me to test enrollment, score updates, GPA changes, and logging while keeping the original database data unchanged.

### 3.5 Audit Logging

I created the `REGISTRAR_LOG` table and `REGISTRAR_LOG_SEQ` sequence to record enrollment activities, rejected requests, score changes, rejected score requests, and GPA updates.

The log records the database user through `USER` and the date and time through `SYSDATE`.

## 4. Business Rules Implemented

The module implements the nine business rules in the assignment:

- **R1:** Only active students can enroll.
- **R2:** A student cannot enroll twice in the same course.
- **R3:** Active enrollments cannot exceed a course's maximum capacity.
- **R4:** Students enrolling in 500-level courses must have a GPA of at least 3.0.
- **R5:** Scores must be between 0 and 100 and are rounded to the nearest 0.5.
- **R6:** Letter grades are assigned according to the required score ranges.
- **R7:** GPA is calculated from graded scores divided by 25, rounded to two decimal places, and cannot exceed 4.00.
- **R8:** Enrollment, rejection, score, and GPA activities are recorded in the registrar log.
- **R9:** Functions and procedures do not commit or roll back transactions.

## 5. Testing and Actual Results

### 5.1 Phase 0 – Setup and Baseline

The registrar log table and sequence were created successfully.

The baseline queries returned the following results:

- Capacity overview: 15 courses displayed.
- GPA check: No rows selected in the final baseline run.
- Waiting for grades: 4 students were identified.

During an earlier baseline run, student 1050 was identified by the GPA check. The stored GPA was 3.00, while the calculated GPA was 3.62. An earlier recalculation saved the calculated GPA of 3.62. Therefore, in the later baseline run, student 1050 no longer appeared because the stored GPA had already been updated.

The waiting-for-grades query returned:

- Alice Johnson (1001): 1 ungraded course.
- Carol White (1003): 1 ungraded course.
- Grace Wilson (1007): 1 ungraded course.
- Ivy Taylor (1009): 1 ungraded course.

The Computer Science course with the highest fill rate was CS202 PL/SQL Programming, with 10 active enrollments out of 25 seats, giving a fill rate of 40%.

### 5.2 Phase 1 – Helper Functions

The five required functions were created and tested:

1. `fn_letter_grade`
2. `fn_student_name`
3. `fn_seats_left`
4. `fn_student_average`
5. `fn_can_enroll`

The functions were tested using SQL SELECT statements against the database records.

The BOOLEAN test also confirmed why `fn_can_enroll` uses VARCHAR2 as its return type.

### 5.3 Phase 2 – Core Procedures

The following procedures were created and tested:

1. `pr_log_action`
2. `pr_round_score`
3. `pr_enroll_student`
4. `pr_record_score`
5. `pr_recalculate_gpa`

The score-rounding test confirmed that a score of 87.3 becomes 87.5.

The procedures were designed to return messages through OUT parameters and to record relevant activities using `pr_log_action`.

### 5.4 Phase 3 – Batch Processing and Reports

The procedure `pr_recalculate_all_gpas` was tested twice.

| Test | GPAs Changed | GPAs Unchanged |
|---|---:|---:|
| Default minimum graded courses | 2 | 48 |
| Minimum graded courses = 3 | 1 | 5 |

Both tests completed successfully, and the changes were rolled back after testing.

The procedure `pr_course_report` was also tested using:

- Positional notation for Computer Science.
- Named notation for English.
- No argument to display all departments.

The Computer Science report displayed 10 courses, 56 graded enrollments, an overall average score of 84.95, and the grade distribution.

The Phase 0 GPA check and Phase 3 batch procedure measure different things. The baseline GPA check identifies students whose stored GPA differs from the calculated GPA by more than 0.5. In my final baseline run, no rows were returned because no student's GPA differed by more than that amount. However, the batch procedure still changed 2 GPAs because it updates even smaller differences. For example, student 1001 had a stored GPA of 3.80 and a calculated GPA of 3.54, while student 1010 had a stored GPA of 2.80 and a calculated GPA of 2.82. Both differences were below 0.5.

### 5.5 Phase 4 – Registration Day Integration Test

The Registration Day test was completed. The following table shows the expected and actual results for all 15 tests.

| Test | Request | Expected Result | Actual Result |
|---|---|---|---|
| T1 | Enroll 1010 in 103 | Enrolled successfully | Enrolled: Jack Anderson in CS202 |
| T2 | Enroll 1001 in 101 | Rejected: ALREADY ENROLLED | Rejected: ALREADY ENROLLED |
| T3 | Enroll 1016 in 110 | Rejected: GPA TOO LOW | Rejected: GPA TOO LOW |
| T4 | Enroll 1049 in 104 | Rejected: STUDENT NOT ACTIVE | Rejected: STUDENT NOT ACTIVE |
| T5 | Enroll 1020 in 115 | Rejected: COURSE FULL | Rejected: COURSE FULL |
| T6 | Enroll 9999 in 101 | Rejected: STUDENT NOT FOUND | Rejected: STUDENT NOT FOUND |
| T7 | Enroll 1030 in 999 | Rejected: COURSE NOT FOUND | Rejected: COURSE NOT FOUND |
| T8 | Score 87.3 for 1010 in 103 | Score saved: 87.5 (B) | Score saved: 87.5 (B) |
| T9 | Score 91.2 for enrollment 3 | Score saved: 91 (A) | Score saved: 91 (A) |
| T10 | Score 105 for enrollment 5 | Rejected; existing score unchanged | Rejected: Score must be between 0 and 100; existing score remained 80 |
| T11 | Score 80 for enrollment 9999 | Rejected: Enrollment not found | Rejected: Enrollment not found |
| T12 | Recalculate GPA of 1001 | GPA changes from 3.80 to 3.57 | 3.80 → 3.57 |
| T13 | Recalculate GPA of 1010 | GPA changes from 2.80 to 3.05 | 2.80 → 3.05 |
| T14 | Check log rows for this run | ENROLL: 1; ENROLL_REJECTED: 6; SCORE: 2; SCORE_REJECTED: 2; GPA_UPDATE: 2 | ENROLL: 1; ENROLL_REJECTED: 6; SCORE: 2; SCORE_REJECTED: 2; GPA_UPDATE: 2 |
| T15 | Roll back test changes | 75 enrollments remain and no test log rows remain | 75 enrollments remained and no test rows remained in the log |

The final verification also showed that student 1049 had returned to Active status and course 115 had returned to its original maximum capacity of 35.

The schema object check showed 23 functions and procedures with VALID status and 0 with INVALID status. These 23 objects consist of the 12 objects created for this assignment (5 functions and 7 procedures), 10 objects from my earlier assignments, and `MY_BOOLEAN_FN`, which I created to test the BOOLEAN return type experiment described in Section 3.1.

## 6. Challenges Faced

One challenge I faced was running the setup script more than once. During repeated execution, Oracle returned the error `ORA-00955`, which means that an object with the same name already existed. I addressed this by adding DROP statements before recreating the registrar log table and sequence. This made it possible to run the setup script again during testing.

Another challenge was understanding the difference between PL/SQL data types and SQL data types. When I tested a BOOLEAN function using a SELECT statement, Oracle returned `ORA-00902: invalid datatype`. I learned that BOOLEAN was not suitable as the return type for a function I needed to call directly from SQL, so I used VARCHAR2 for `fn_can_enroll`.

I also had to manage transaction changes during the Registration Day test. The script temporarily changed a student's status, a course's capacity, enrollment records, scores, and GPAs. Using ROLLBACK at the end restored the original database state.

Finally, I had to make the log verification specific to the current test run. Using a bind variable to remember the starting log ID helped me identify only the log records created by the Registration Day test.

## 7. Lessons Learned

Through this assignment, I gained practical experience creating and using stored functions and procedures in Oracle PL/SQL.

I learned how IN, OUT, and IN OUT parameters work, how to use default parameter values, and how positional and named notation can be used when calling procedures.

I also improved my understanding of cursor FOR loops, explicit cursors, parameterized cursors, exception handling, and SQL%ROWCOUNT for checking whether an UPDATE affected a record.

Another important lesson was learning how to connect functions and procedures so that they reuse each other's logic. For example, the enrollment procedure does not repeat all the eligibility checks itself; it calls `fn_can_enroll`, which uses `fn_seats_left` to check course capacity.

I also learned why transaction control should remain with the caller and how ROLLBACK can be used to test database changes without permanently affecting the original records.

## 8. Conclusion

The AUCA Registrar Module was implemented through five phases using Oracle PL/SQL. The project includes helper functions, core procedures, batch GPA processing, course reports, and a Registration Day integration test.

The tests demonstrated that the module could accept valid enrollment requests, reject invalid requests with appropriate messages, validate and record scores, calculate GPAs, and maintain an audit log.

The final rollback verification confirmed that the database returned to its original state with 75 enrollments and no test log records.

This assignment helped me understand how PL/SQL functions, procedures, cursors, exception handling, and transaction management can be combined to build a database application that follows defined business rules.