# AUCA – Database Development with PL/SQL

## Assignment 5: Registrar Module 2.0 – Packages

**Student Name:** Jarwin Worquie Monboe  
**Student ID:** 26233  
**Branch:** `26233_jarwin_monboe_assignment5`

---

## 1. Project Overview

This assignment rebuilds the Registrar Module using Oracle PL/SQL packages. The purpose is to organize related functions, procedures, and constants into reusable packages, hide routines that should only be used internally, and manage registrar activities through package session variables.

The system supports student enrollment, score recording, GPA recalculation, tuition calculation, student transcripts, and course reports.

## 2. Project Files

The `Assignment5` folder contains the following files:

| File | Description |
|---|---|
| `01_setup_and_baseline.sql` | Creates the registrar log table and sequence when necessary and displays baseline information. |
| `02_reg_constants_pkg.sql` | Defines shared constants. |
| `03_reg_util_pkg.sql` | Contains reusable utility functions and overloaded functions. |
| `04_registrar_pkg.sql` | Handles enrollment, scores, GPA, logging, and session management. |
| `05_report_pkg.sql` | Handles tuition calculations, transcripts, and course reports. |
| `06_integration_test.sql` | Tests the registrar module and transaction rollback. |
| `07_package_management.sql` | Checks package status, dependencies, recompilation, and removal of old routines. |
| `README.md` | Explains the package design, dependencies, test results, challenges, and assignment questions. |
| `26233_jarwin_monboe_assignment5.pdf` | Contains the package code, test screenshots, and completed test results. |

The SQL scripts are arranged in numerical order so they can be executed in the correct sequence.

## 3. Design Decisions and Package Structure

### 3.1 REG_CONSTANTS_PKG

This package specification stores the shared constants used by the registrar module:

- Grade boundaries.
- Score limits and rounding step.
- GPA divisor and maximum GPA.
- Minimum GPA for 500-level courses.
- Tuition per credit.
- Student and enrollment status values.
- The five registrar log action names.

It contains a specification only because it declares constants and does not need executable package-body routines.

### 3.2 REG_UTIL_PKG

This package contains reusable functions:

- `letter_grade` – determines the letter grade from a score.
- `round_score` – rounds a score to the nearest 0.5.
- `student_name` – retrieves or formats a student's name.
- `seats_left` – calculates available course seats using either course ID or course code.
- `format_rwf` – formats monetary amounts in Rwandan francs.

The overloaded `student_name` and `seats_left` functions demonstrate how Oracle selects a routine based on its parameter types and number of parameters.

The course-code version of `seats_left` calls the course-ID version so that the seat calculation is implemented only once.

These utility functions do not modify database records and can be used in SQL SELECT statements.

### 3.3 REGISTRAR_PKG

This package manages the main registrar operations.

**Public elements**

| Public routine | Purpose |
|---|---|
| `enroll_student` (course ID version) | Enrolls a student using a course ID. |
| `enroll_student` (course code version) | Enrolls a student using a course code. |
| `record_score` | Validates, rounds, and records a score. |
| `recalculate_gpa` | Calculates and updates a student's GPA. |
| `print_session_summary` | Displays the current session activity counters. |
| `reset_session` | Resets the session counters. |

These routines are public because they are the operations that other programs or users of the registrar module need to access.

**Private elements and justification**

| Private element | Purpose | Why it is private |
|---|---|---|
| `can_enroll` | Checks student existence, active status, course existence, duplicate enrollment, available seats, and GPA eligibility. | It is an internal validation routine used by enrollment processing. Other programs should use `enroll_student` rather than bypassing the enrollment process. |
| `log_action` | Inserts registrar activities into `REGISTRAR_LOG`. | Logging is an internal implementation detail. Other programs should not call it directly because the public registrar operations manage logging automatically. |
| `v_enrolled` | Counts successful student enrollments during the session. | It is session state and should only be changed by the package's public operations. |
| `v_rejected` | Counts rejected enrollment requests. | It prevents external programs from changing the session statistics directly. |
| `v_scores_saved` | Counts successfully recorded scores. | It is maintained internally whenever a score is saved. |
| `v_scores_rejected` | Counts rejected score requests. | It is maintained internally to keep the session summary accurate. |
| `v_gpas_updated` | Counts successful GPA updates. | It is maintained by the package rather than being exposed for external modification. |
| `v_session_start` | Stores the time the current package session started. | It is internal session information used by `print_session_summary`. |
| `v_current_semester` | Stores the current semester read from `COURSES`. | It is used internally to build enrollment messages and does not need to be changed by external programs. |

Keeping these elements private protects the package's internal logic and ensures that its public routines control the operations and session state.

### 3.4 REPORT_PKG

This package provides reporting and tuition operations.

| Public routine | Purpose |
|---|---|
| `tuition_for_student` | Calculates tuition using a student's active enrolled credits. |
| `tuition_for_credits` | Calculates tuition for a specified number of credits. |
| `student_transcript` | Displays a student's academic transcript. |
| `course_report` | Displays course information and grade distributions, optionally filtered by department. |

The package reuses functions from `REG_UTIL_PKG` and constants from `REG_CONSTANTS_PKG`.

## 4. Package Dependencies and Management

### 4.1 Package Dependencies

The dependencies were examined using Oracle's `USER_DEPENDENCIES` view.

The verified relationships were:

| Dependent object | Referenced object |
|---|---|
| REGISTRAR_PKG body | REG_CONSTANTS_PKG specification |
| REGISTRAR_PKG body | REG_UTIL_PKG specification |
| REG_UTIL_PKG body | REG_CONSTANTS_PKG specification |
| REG_UTIL_PKG body | REG_UTIL_PKG specification |
| REPORT_PKG body | REG_CONSTANTS_PKG specification |
| REPORT_PKG body | REG_UTIL_PKG specification |

The `REG_UTIL_PKG` body appearing as dependent on its own specification is a normal package dependency. The body is compiled against its public specification.

Calls between routines inside the same package, such as `tuition_for_student` calling `tuition_for_credits`, are internal package calls.

### 4.2 Package Initialization and Session State

The initialization section of `REGISTRAR_PKG` records the session start time, reads the current semester from `COURSES`, and displays:

`registrar_pkg loaded for Fall 2024`

The package initializes when it is first referenced in a database session. Calling it again in the same session does not execute the initialization section again. After reconnecting and starting a new session, the initialization message appeared again with a new session start time, and the counters started at zero.

### 4.3 Package Recompilation

The registrar package body was recompiled using:

`ALTER PACKAGE registrar_pkg COMPILE BODY;`

After recompilation, both the `REGISTRAR_PKG` specification and body remained `VALID`.

Recompiling the body does not change the public interface. Changing the specification can affect dependent objects because it defines the public interface.

### 4.4 Removal of Old Standalone Routines

The package management script checked the dependencies of the old standalone Assignment 4 routines before removing them.

The following 12 routines were removed:

- `FN_LETTER_GRADE`
- `FN_STUDENT_NAME`
- `FN_SEATS_LEFT`
- `FN_STUDENT_AVERAGE`
- `FN_CAN_ENROLL`
- `PR_LOG_ACTION`
- `PR_ROUND_SCORE`
- `PR_ENROLL_STUDENT`
- `PR_RECORD_SCORE`
- `PR_RECALCULATE_GPA`
- `PR_RECALCULATE_ALL_GPAS`
- `PR_COURSE_REPORT`

Eleven unrelated standalone functions and procedures remained in the database, and all eleven were `VALID`.

The final verification showed 18 objects: seven package objects and eleven unrelated standalone routines. All seven package objects were `VALID`.

## 5. Testing and Actual Results

### 5.1 Phase 0 – Setup and SQL Baseline

The setup script checked whether `REGISTRAR_LOG` and `REGISTRAR_LOG_SEQ` already existed. They were kept when present, as required by the assignment.

**REGISTRAR_LOG table**

The table records:

- `LOG_ID` – unique log record identifier.
- `ACTION` – type of registrar activity.
- `STUDENT_ID` – student involved in the activity.
- `COURSE_ID` – course involved in the activity.
- `DETAILS` – additional information about the activity.
- `LOGGED_BY` – database user who performed the action.
- `LOGGED_AT` – date and time of the activity.

**REGISTRAR_LOG_SEQ sequence**

The sequence generates unique log IDs for new records. It avoids manually assigning log identifiers and supports automatic logging from the package.

**Phase 0 baseline results**

The baseline queries were used to compare the original database data with the results produced by the packages.

| Baseline item | Actual result |
|---|---|
| Total enrollment records | 75 |
| Student 1001 – Alice Johnson | 4 active enrollments, 14 credits, RWF 2,100,000 |
| Student 1010 – Jack Anderson | 2 active enrollments, 7 credits, RWF 1,050,000 |
| CS202 – PL/SQL Programming | 10 active enrollments out of 25 seats |
| CS202 fill rate | 40% |

The Computer Science course grade distribution query grouped enrollments by calculated letter grade using CASE and also counted ungraded enrollments.

The current-objects query listed 23 standalone functions and procedures in the database. Twelve old Assignment 4 routines were later removed during Phase 5, while eleven unrelated standalone routines remained `VALID`.

### 5.2 Phase 1 – Constants Package

The `REG_CONSTANTS_PKG` specification was created successfully.

It centralizes the fixed values used by the registrar module so that the same rules do not need to be repeated throughout the other packages.

### 5.3 Phase 2 – Utility Package

The utility package was compiled and tested using SQL SELECT statements.

The actual results included:

| Function test | Actual result |
|---|---|
| `letter_grade(87.3)` | B |
| `round_score(87.3)` | 87.5 |
| `student_name(1001)` | Alice Johnson |
| `student_name('Alice', 'Johnson')` | Alice Johnson |
| `seats_left(103)` before the integration enrollment | 15 |
| `format_rwf(1500000)` | RWF 1,500,000 |

The two versions of `student_name` returned the same formatted name. The two versions of `seats_left` provided the same seat calculation through different parameter types.

### 5.4 Phase 3 – Registrar Package

The registrar package was compiled and tested.

The tests verified the following operations:

- Student enrollment by course ID and course code.
- Rejection of duplicate enrollment.
- Rejection of students with insufficient GPA for 500-level courses.
- Rejection of inactive students.
- Rejection when a course has no available seats.
- Rejection of invalid course codes.
- Score validation and rounding.
- GPA recalculation.
- Session summary and counter reset.

The successful enrollment and score tests were later repeated in the Phase 5 integration test using the exact calls required by the assignment.

### 5.5 Phase 4 – Reporting Package

The reporting package was compiled and tested.

The transcript for student 1001, Alice Johnson, displayed the student's active courses, scores, grades, GPA, credits, and tuition.

The actual transcript results included:

- GPA: 3.80.
- Total active credits: 14.
- Tuition: RWF 2,100,000.

The course report was tested for Computer Science and for all departments.

The Computer Science report displayed 10 courses, their available seats, and grade distributions. It also reported 56 graded enrollments with an average score of 84.95.

The all-departments report displayed 15 courses across the departments in the database.

### 5.6 Phase 5 – Integration Test

The integration test was executed using the exact calls required by the assignment brief.

The following table contains the expected and actual results.

| Test | Expected result | Actual result |
|---|---|---|
| P1 – Enroll student 1010 in course 103 | Enrolled | Successful; enrollment ID 161 |
| P2 – Duplicate enrollment | Rejected: ALREADY ENROLLED | Rejected: ALREADY ENROLLED |
| P3 – GPA eligibility | Rejected: GPA TOO LOW | Rejected: GPA TOO LOW |
| P4 – Inactive student | Rejected: STUDENT NOT ACTIVE | Rejected: STUDENT NOT ACTIVE |
| P5 – Course capacity | Rejected: COURSE FULL | Rejected: COURSE FULL |
| P6 – Invalid course code | Rejected: COURSE NOT FOUND | Rejected: COURSE NOT FOUND |
| P7 – Seats left | Both return 14 | Course ID 103: 14; course code CS202: 14 |
| P8 – Valid score | Score saved: 87.5 (B) | 87.3 rounded to 87.5 (B) |
| P9 – Invalid score | Rejected, score unchanged | Rejected: INVALID SCORE |
| P10 – GPA recalculation | 2.80 → 3.05 | Old GPA: 2.80; new GPA: 3.05 |
| P11 – Tuition | RWF 2,100,000 and RWF 1,500,000 | Both values matched |
| P12 – Session summary | Enrolled 1, rejected 5, scores saved 1, scores rejected 1, GPA updates 1 | All counters matched |
| P13 – Reset session | All counters 0 | All five counters reset to zero |
| P14 – Private routine access | Compilation error PLS-00302 | Expected PLS-00302 error received |
| P15 – After rollback | 75 enrollments, no test rows in REGISTRAR_LOG | 75 enrollments and 0 log rows |

**P12 – Session summary**

The actual counters were:

- Students enrolled: 1
- Enrollments rejected: 5
- Scores saved: 1
- Scores rejected: 1
- GPAs updated: 1

**P13 – Reset session**

After calling `reset_session`, all five counters returned to zero.

**P14 – Private routine access**

An attempt to call `registrar_pkg.can_enroll(1010, 103)` from outside the package produced the expected error:

`PLS-00302: component 'CAN_ENROLL' must be declared`

This confirmed that `can_enroll` is private and is not part of the package's public interface.

**P15 – Rollback verification**

After resetting the session counters, the duplicate-enrollment test was performed. The session summary showed one rejected enrollment.

The integration test was then rolled back.

The final database verification showed:

- Total enrollments: 75.
- Registrar log rows: 0.
- Student 1010 status: Active.
- Student 1010 GPA: 2.80.
- Student 1049 status: Active.
- Course 115 capacity: 35.
- Student 1010's original enrollments, IDs 20 and 70, remained unchanged.

The rollback restored the original database records and removed the test changes.

## 6. Answers to the Assignment README Questions

### Q1. Explain why this package has no body, and what would have to be recompiled if the tuition rate changed next year.

`REG_CONSTANTS_PKG` has no body because it contains only constant declarations. It does not contain procedures or functions that require executable implementation.

The tuition rate is stored in `c_tuition_per_credit`, so changing the rate requires updating the package specification. The `USER_SOURCE` check showed that `REPORT_PKG` directly references this tuition constant in its body. Therefore, the report package body must be checked and recompiled after the specification changes. Other dependent package objects should also be checked for invalidation and recompiled if necessary.

### Q2. Explain when the initialization section runs, and what you observed when you called the package a second time in the same session and then again in a new session.

The package initialization section runs when the package is first referenced in a database session.

During testing, the initialization message was:

`registrar_pkg loaded for Fall 2024`

When I called the package again in the same session, the initialization section did not run again. After reconnecting and starting a new session, the initialization message appeared again, a new session start time was recorded, and the session counters started at zero.

### Q3. After the ROLLBACK, run print_session_summary again (before reset_session). Explain why the counters did or did not go back to their earlier values.

After the rollback, the session summary showed:

- Students enrolled: 0
- Enrollments rejected: 1
- Scores saved: 0
- Scores rejected: 0
- GPAs updated: 0

The counters did not return to their earlier values because they are package variables stored in the current database session. A SQL `ROLLBACK` reverses database changes, such as inserts and updates, but it does not automatically reset package variables in memory.

The one rejected enrollment remained counted in the session summary even though the database transaction was rolled back. The counters would need to be reset using `reset_session`, or the database session would need to end.

### Q4. Explain why changing a package body does not force the objects that call the package to be recompiled, while changing its specification can.

Other objects depend on the package specification because it defines the public interface they use. They do not depend directly on the internal implementation in the package body.

Therefore, changing the package body does not normally force callers to be recompiled, provided the specification remains unchanged. However, changing the specification can affect the public interface, so dependent objects may become invalid and require recompilation.

I tested this by executing:

`ALTER PACKAGE registrar_pkg COMPILE BODY;`

After recompilation, both the `REGISTRAR_PKG` specification and body remained `VALID`.

## 7. Challenges and Lessons Learned

The main challenges I faced during the assignment included:

**1. DDL implicit commits**

During testing, I learned that Oracle DDL statements can cause implicit commits. This means that a `ROLLBACK` cannot undo changes that were committed by DDL. I had to be careful about the order in which I executed setup, package compilation, and integration-test scripts so that the test transaction could be rolled back correctly.

**2. Leftover records from an earlier test run**

An earlier integration-test attempt left an enrollment record and registrar log rows in the database. I had to identify the records, inspect them, and clean them up before running the corrected integration test. I then verified that the starting database had 75 enrollments and zero registrar log rows before the final run.

**3. Understanding package visibility**

I learned that routines needed by other programs belong in the package specification, while internal routines such as `can_enroll` and `log_action` should remain in the package body.

**4. Understanding session state**

I learned that package variables keep their values during a database session and that a transaction rollback does not reset those variables.

**5. Understanding package dependencies**

Using `USER_DEPENDENCIES`, `USER_OBJECTS`, and `USER_SOURCE` helped me understand how package specifications and bodies relate to other database objects and how recompilation affects validity.

## 8. Business Rules Implemented

The registrar module follows the ten business rules in the assignment:

| Rule | Description |
|---|---|
| R1 | Only students whose status is Active may enroll. |
| R2 | A student cannot enroll twice in the same course. |
| R3 | Active enrollments cannot exceed a course's maximum capacity. |
| R4 | 500-level courses require a GPA of at least 3.0. |
| R5 | Scores must be between 0 and 100 and are rounded to the nearest 0.5. |
| R6 | Grades are assigned using the required score ranges: A, B, C, D, and F. |
| R7 | GPA is the average of graded scores divided by 25, rounded to two decimal places, and cannot exceed 4.00. |
| R8 | Enrollment, rejected enrollment, score changes, and GPA changes are recorded in `REGISTRAR_LOG`. |
| R9 | Packaged routines do not commit or roll back transactions. |
| R10 | Tuition is RWF 150,000 per credit, based on Active enrollments. |

## 9. Conclusion

Assignment 5 successfully reorganized the Registrar Module into four Oracle PL/SQL packages.

The packages centralize constants, provide reusable utility functions, manage enrollment and score operations, and generate tuition and academic reports.

The integration tests confirmed the required enrollment checks, score validation, GPA recalculation, session management, private routine protection, and rollback behavior.

The final database verification confirmed that the database returned to 75 enrollments and zero registrar log rows after rollback. All seven package objects remained valid.
