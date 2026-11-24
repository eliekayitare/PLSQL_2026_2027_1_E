# INSY 8311 – Assignment 5: Registrar Module 2.0 – Packages

## Student Information

- **Student Name:** Isaro Rubagumya Roxane
- **Student ID:** 28762
- **Course:** INSY 8311 – Database Development with PL/SQL
- **Assignment:** Assignment 5 – Registrar Module 2.0: Packages
- **Branch:** `28762_Isaro_Rubagumya_Roxane_assignment5`
- **Database:** Oracle Database – XEPDB1
- **Schema:** LECTURER

---

## 1. Project Overview

This assignment upgrades the Registrar Module developed in Assignment 4 by organizing its standalone PL/SQL functions and procedures into reusable database packages.

The main objectives were to:

- Organize related functions and procedures into packages.
- Centralize business rules and fixed values in a constants package.
- Separate public package interfaces from private implementation details.
- Reuse utility functions across packages.
- Manage student enrollment, score recording, and GPA recalculation.
- Generate student transcripts, tuition calculations, and course reports.
- Maintain session statistics and registrar activity logs.
- Test package integration and manage old standalone database objects.

The project contains four packages:

1. `REG_CONSTANTS_PKG`
2. `REG_UTIL_PKG`
3. `REGISTRAR_PKG`
4. `REPORT_PKG`

The packages were created and tested in Oracle SQL Developer.

---

## 2. Project Structure

The Assignment5 folder contains the following files:

```text
Assignment5/
│
├── 01_setup_and_baseline.sql
├── 02_reg_constants_pkg.sql
├── 03_reg_util_pkg.sql
├── 04_registrar_pkg.sql
├── 05_report_pkg.sql
├── 06_integration_test.sql
├── 07_package_management.sql
├── README.md
└── 28762_Isaro_Rubagumya_Roxane_assignment5.pdf
```

The scripts must be executed in numerical order, beginning with the setup and baseline script and ending with package management.
During testing, the first session was initialized at `23/NOV/26 03:53:49.744000 PM`. Calling the package again in the same session did not display the initialization message again, and the session start time remained unchanged.

After disconnecting and reconnecting, a new session was initialized at `24/NOV/26 10:58:41.825000 AM`. The initialization message appeared again:

`registrar_pkg loaded for Fall 2024`

This confirmed that package initialization runs once per database session.

---

## 3. Package Architecture and Dependencies

### 3.1 REG_CONSTANTS_PKG

This package centralizes fixed values used throughout the Registrar Module.

It contains constants for:

- Grade boundaries (A, B, C, D).
- Minimum and maximum scores.
- Score rounding step.
- GPA divisor and maximum GPA.
- Minimum GPA required for 500-level courses.
- Tuition per credit.
- Active student and enrollment statuses.
- Registrar log action names.

**Package type:** Specification only.

**Purpose:** To provide one central location for fixed business rules and values.

### 3.2 REG_UTIL_PKG

This package contains reusable utility functions.

Its public functions include:

| Function | Purpose |
|---|---|
| `letter_grade(p_score)` | Converts a score into a letter grade. |
| `round_score(p_score)` | Rounds a score to the nearest 0.5. |
| `student_name(p_student_id)` | Returns a student's full name using their ID. |
| `student_name(p_first_name, p_last_name)` | Returns a full name using first and last names. |
| `seats_left(p_course_id)` | Calculates available seats using a course ID. |
| `seats_left(p_course_code)` | Calculates available seats using a course code. |
| `format_rwf(p_amount)` | Formats an amount in Rwandan francs. |

The package uses overloaded functions for `student_name` and `seats_left`.

**Purpose:** To avoid repeating common calculations and operations in other packages.

### 3.3 REGISTRAR_PKG

This package manages registrar operations.

Its public procedures include:

- `enroll_student` using a course ID.
- `enroll_student` using a course code.
- `record_score`.
- `recalculate_gpa`.
- `print_session_summary`.
- `reset_session`.

The package also maintains session counters for:

- Successful enrollments.
- Rejected enrollments.
- Scores saved.
- Scores rejected.
- GPAs updated.

It records registrar activities in `REGISTRAR_LOG`.

**Purpose:** To manage enrollment, score recording, GPA updates, and registrar session activity.

### 3.4 REPORT_PKG

This package provides reporting and tuition functionality.

Its public elements include:

- `tuition_for_student(p_student_id)`.
- `tuition_for_credits(p_credits)`.
- `student_transcript(p_student_id)`.
- `course_report(p_department)`.

The package calculates tuition based on active enrollment credits and generates student transcripts and course grade reports.

**Purpose:** To provide reusable reporting functionality for students and courses.

### 3.5 Package Dependency Summary

The package dependencies are organized as follows:

```text
REG_CONSTANTS_PKG
       |
       v
REG_UTIL_PKG
       |
       +--------------------+
       |                    |
       v                    v
REGISTRAR_PKG            REPORT_PKG
```

- `REG_UTIL_PKG` uses constants from `REG_CONSTANTS_PKG`.
- `REGISTRAR_PKG` uses `REG_CONSTANTS_PKG` and `REG_UTIL_PKG`.
- `REPORT_PKG` uses `REG_CONSTANTS_PKG` and `REG_UTIL_PKG`.
- The registrar and reporting packages also access the required database tables and other database objects.

This structure reduces duplicated logic and makes the packages easier to maintain.
During the integration test, the session summary after rollback still showed:

- Students enrolled: 1
- Enrollments rejected: 5
- Scores saved: 1
- Scores rejected: 1
- GPAs updated: 1

This confirmed that the database changes were rolled back, but the PL/SQL package session counters remained unchanged. After calling `reset_session`, all five counters returned to zero.

---

## 4. Public and Private Package Elements

Public elements are declared in package specifications. They can be accessed by other database objects and PL/SQL programs.

Private elements are declared only inside package bodies. They are used internally and cannot be called directly from outside the package.

Examples of private implementation elements include:

- `can_enroll` – checks enrollment eligibility and returns the first failing rule.
- `log_action` – records registrar activities in `REGISTRAR_LOG`.
- Internal session counters.
- Session start time and current semester variables.
- Internal cursor declarations and helper logic used by reporting procedures.

These elements were kept private because other programs do not need to access their internal implementation directly.

Keeping implementation details private improves encapsulation, protects internal logic, and reduces unnecessary dependencies.

---

## 5. Business Rules Implemented

The following business rules were implemented:

| Rule | Description |
|---|---|
| R1 | Only active students can enroll in courses. |
| R2 | A student cannot enroll in the same course more than once. |
| R3 | Active enrollments cannot exceed the maximum course capacity. |
| R4 | Students enrolling in 500-level courses must have a GPA of at least 3.0. |
| R5 | Scores must be between 0 and 100 and are rounded to the nearest 0.5. |
| R6 | Letter grades are assigned as follows: A ≥ 90, B ≥ 80, C ≥ 70, D ≥ 60, and F below 60. |
| R7 | GPA is calculated by averaging graded scores divided by 25, rounded to two decimal places, with a maximum of 4.00. GPA is recalculated only when at least one course has been graded. |
| R8 | Enrollment attempts, rejected enrollments, score changes, and GPA changes are recorded in `REGISTRAR_LOG`. |
| R9 | Package procedures do not contain `COMMIT` or `ROLLBACK` statements. Transaction control remains with the calling program. |
| R10 | Tuition is RWF 150,000 per credit for active enrollments. |

All fixed business values are centralized in `REG_CONSTANTS_PKG` rather than being repeated throughout the other package implementations.

---

## 6. Testing and Results

### 6.1 Phase 0 – Setup and Baseline

The setup script was executed to prepare the database and establish baseline information.

The baseline checks included:

- Verification of `REGISTRAR_LOG` and its sequence.
- Student enrollment and tuition calculations.
- Computer Science course grade distribution.
- Inspection of existing standalone functions and procedures.

The initial database contained:

- 50 students.
- 15 courses.
- 75 enrollments.

The initial tuition calculations for students 1001–1010 were recorded for comparison with the reporting package.

### 6.2 Phase 1 – Constants Package

`REG_CONSTANTS_PKG` was successfully compiled.

The package specification was valid.

It centralizes the fixed values and business rules used by the other packages.

### 6.3 Phase 2 – Utility Package

`REG_UTIL_PKG` and its package body compiled successfully with status VALID.

The public functions were tested, including both overloads of `student_name` and `seats_left`.

The tests demonstrated:

| Function Test | Actual Result |
|---|---|
| `letter_grade(87.3)` | B |
| `round_score(87.3)` | 87.5 |
| `student_name(1010)` | Jack Anderson |
| `student_name('Jack','Anderson')` | Jack Anderson |
| `seats_left(103)` | 15 |
| `seats_left('CS202')` | 15 |
| `format_rwf(150000)` | RWF 150,000 |

### 6.4 Phase 3 – Registrar Package

The enrollment and score tests produced the expected results.

An additional Score Validation and GPA Recalculation test was performed successfully. The test produced the following actual results:

| Test | Actual Result |
|---|---|
| Enrollment | Jack Anderson enrolled in CS202. |
| Enrollment ID | 87 |
| Valid score | 87.3 was rounded to 87.5 and assigned grade B. |
| Invalid score | Score 105 was rejected with the message: "Score must be between 0 and 100". |
| Old GPA | 2.80 |
| New GPA | 3.05 |

The session summary showed:

- Students enrolled: 1
- Enrollments rejected: 0
- Scores saved: 1
- Scores rejected: 1
- GPAs updated: 1

The test finished with a successful rollback to restore the database records.

### 6.5 Phase 4 – Reporting Package

`REPORT_PKG` and its package body compiled successfully with status VALID.

The tests included tuition calculations, student transcript generation, and Computer Science course reporting.

The transcript test for Jack Anderson (student ID 1010) displayed:

- Total credits: 7.
- GPA: 2.80.
- Tuition: RWF 1,050,000.

The Computer Science course report displayed course information, available seats, and grade distributions, including ungraded enrollments.

The grade distributions were compared with the Phase 0 baseline.

### 6.6 Phase 5 – Integration Testing

The integration test script successfully tested the interaction of the four packages.

The actual results were:

| Test | Actual Result |
|---|---|
| P1 – Enroll by Course ID | PASS – Jack Anderson enrolled in CS202. New enrollment ID: 86. |
| P2 – Duplicate Enrollment | PASS – Rejected: ALREADY ENROLLED. |
| P3 – GPA Too Low | PASS – Rejected: GPA TOO LOW. |
| P4 – Student Not Active | PASS – Rejected: STUDENT NOT ACTIVE. |
| P5 – Course Full | PASS – Rejected: COURSE FULL. |
| P6 – Course Not Found | PASS – Rejected: COURSE NOT FOUND. |
| P7 – Seats Left Overloads | PASS – Both overloads returned 14 seats. |
| P8 – Save Valid Score | PASS – Score saved as 87.5 (B). |
| P9 – Reject Invalid Score | PASS – Score 105 rejected. |
| P10 – Recalculate GPA | PASS – GPA changed from 2.80 to 3.05. |
| P11 – Tuition Calculations | PASS – Student 1001: RWF 2,100,000; Student 1010: RWF 1,500,000 during the test. |
| P12 – Session Summary | PASS – Counters showed 1 enrollment, 5 rejected enrollments, 1 score saved, 1 rejected score, and 1 GPA update. |
| P13 – Reset Session | PASS – All session counters returned to zero. |
| P14 – Private Routine Protection | PASS – Direct access to `can_enroll` was rejected because it is private. |
| P15 – Rollback Verification | PASS – Database restored to 75 enrollments, student 1049 Active, course 115 (ENG101) capacity 35, and test_log_rows 0. |

**Note on the tuition result:** Student 1010's baseline tuition was RWF 1,050,000. During the integration test, P1 temporarily enrolled Jack in CS202, increasing his active credits and tuition to RWF 1,500,000. The integration test then rolled back its changes, restoring the original database state.

The final rollback verification confirmed that the database was restored after the integration test.

### 6.7 Package Management

The package management script checked package validity, dependencies, and old standalone objects.

The final package status was:

- `REG_CONSTANTS_PKG` – PACKAGE VALID.
- `REG_UTIL_PKG` – PACKAGE VALID.
- `REG_UTIL_PKG` – PACKAGE BODY VALID.
- `REGISTRAR_PKG` – PACKAGE VALID.
- `REGISTRAR_PKG` – PACKAGE BODY VALID.
- `REPORT_PKG` – PACKAGE VALID.
- `REPORT_PKG` – PACKAGE BODY VALID.

The old Assignment 4 standalone functions and procedures were removed after checking their dependencies.

The 12 old standalone objects were no longer present.

Ten unrelated standalone functions and procedures remained in the schema. They were not removed because they were outside the scope of this assignment.

The following ten unrelated standalone objects remained in the schema:

| Object Name | Object Type | Status |
|---|---|---|
| FN_COURSE_GPA | FUNCTION | INVALID |
| FUNC_EMPLOYEE_DETAILS | FUNCTION | INVALID |
| CATEGORIZE_STUDENTS | PROCEDURE | INVALID |
| PROC_CALCULATOR | PROCEDURE | VALID |
| PROC_COURSE_GPA | PROCEDURE | INVALID |
| PROC_EMPLOYEE_DETAILS | PROCEDURE | INVALID |
| PROC_EVEN_ODD | PROCEDURE | VALID |
| PROC_GREETINGS | PROCEDURE | VALID |
| PROC_SQUARE | PROCEDURE | VALID |
| PROC_STUDENTS_BY_COURSE | PROCEDURE | INVALID |

These objects were retained because they were unrelated to Assignment 5.

The package dependency check returned no remaining dependencies on the removed Assignment 4 routines.

The registrar package body was also recompiled successfully and remained VALID.

---

## 7. README Questions and Answers

### Q1. Why does REG_CONSTANTS_PKG have no package body, and what happens if the tuition amount changes?

`REG_CONSTANTS_PKG` has no package body because it contains only public constants and does not need to implement procedures or functions.

The constants are declared directly in the package specification, so other packages can access them.

If the tuition amount changes, I only need to update the tuition constant in `REG_CONSTANTS_PKG` and recompile its specification.

Packages that depend on the constants package may become invalid and need recompilation. In particular, the dependent package bodies that use the changed specification should be checked and recompiled if necessary.

This approach makes changes easier because the tuition value is maintained in one central location rather than being repeated in multiple packages.

### Q2. When does package initialization run, and what happens when the package is called again in the same session or a new session?

Package initialization runs the first time a package is referenced in a database session.

In this assignment, the initialization section of `REGISTRAR_PKG` stores the session start time, reads the semester from the `COURSES` table, and displays the package loading message.

When the package is called again in the same session, the initialization section does not run again. The package state, including its session counters, remains available.

When a new database session starts, the package is initialized again. Its session variables are initialized for that new session.

During testing, the initialization message displayed:

`registrar_pkg loaded for Fall 2024`

### Q3. Why do session counters not roll back when a transaction is rolled back?

Session counters are package variables maintained in the current database session. They are not stored as ordinary database table records.

A transaction rollback reverses database changes made during the transaction, such as enrollment, score, and log table changes.

However, rollback does not automatically restore the values of PL/SQL package variables.

Therefore, session counters can remain changed after a database rollback. The `reset_session` procedure is provided to reset the counters when needed.

This distinction was important during integration testing because the database records were restored by rollback, while the session counters were reset separately.

### Q4. Why can package body changes avoid recompiling callers, while specification changes can require recompilation?

A package specification defines the public interface that other database objects use.

A package body contains the implementation of the procedures and functions declared in the specification.

When only the package body changes and the public interface remains the same, dependent programs can continue using the same interface. Therefore, they generally do not need recompilation.

However, when a package specification changes, the public interface may change. Dependent programs may need recompilation because their references to the package could be affected.

This is why keeping the public specification stable and making implementation changes inside the package body is useful for maintenance.

---

## 8. Challenges Encountered and Solutions

During the assignment, I encountered several challenges:

1. **Package compilation and dependencies:** I had to verify package specifications and bodies separately to ensure that all required objects were valid.

2. **Function overloading:** I implemented overloaded `student_name` and `seats_left` functions. The parameter types allow Oracle to distinguish between the different versions.

3. **Private package elements:** I needed to keep internal helper routines inside package bodies and verify that they could not be accessed directly from outside.

4. **Score validation and GPA calculation:** I tested score rounding, invalid score rejection, and GPA recalculation to ensure the business rules were applied correctly.

5. **Session state and transactions:** I learned that package variables and database transactions behave differently. The session counters needed to be reset separately from rolling back database changes.

6. **Old standalone object removal:** I inspected dependencies before removing the old Assignment 4 functions and procedures. I also made the removal script conditional so it could be executed again without errors when the old objects were already absent.

These challenges helped me understand package organization, encapsulation, dependency management, and transaction behavior in PL/SQL.

---

## 9. Lessons Learned

Through this assignment, I learned how to:

- Organize related PL/SQL programs into packages.
- Use package specifications to define public interfaces.
- Use package bodies to implement procedures, functions, and private helpers.
- Centralize business rules using constants.
- Implement overloaded functions.
- Reuse utility functions across multiple packages.
- Maintain session-level package variables.
- Understand the difference between package state and transaction state.
- Generate reports using cursors and package procedures.
- Inspect package dependencies and manage database objects.
- Test package integration using savepoints and rollback.

The assignment improved my understanding of modular database programming and how PL/SQL packages make database applications easier to organize, reuse, and maintain.

---

## 10. Conclusion

The Registrar Module 2.0 was implemented using four PL/SQL packages: `REG_CONSTANTS_PKG`, `REG_UTIL_PKG`, `REGISTRAR_PKG`, and `REPORT_PKG`.

The packages were compiled and tested, and the integration tests demonstrated the expected enrollment, score, GPA, tuition, reporting, and session-management behavior.

The old Assignment 4 standalone routines were removed after dependency inspection, while unrelated database objects were preserved.

The project demonstrates the use of package specifications, package bodies, public and private elements, constants, function overloading, cursors, package state, transaction management, and dependency management in Oracle PL/SQL.

