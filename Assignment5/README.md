# ASSIGNMENT 5: REGISTRAR MODULE 2.0 – PACKAGES

**Course:** INSY 8311 – Database Development with PL/SQL  
**Student Name:** Umwali Keza Kenia  
**Student ID:** 29079  
**Database:** Oracle Database – XEPDB1  
**Schema:** LECTURER  
**Git Branch:** `29079_umwali_keza_kenia_assignment5`

---

## 1. Project Overview

Assignment 5 improves the Registrar Module developed in Assignment 4 by reorganizing its standalone functions and procedures into PL/SQL packages.

The application is organized into four packages: `REG_CONSTANTS_PKG`, `REG_UTIL_PKG`, `REGISTRAR_PKG`, and `REPORT_PKG`.

Each package has a specific responsibility:

- Centralizing shared application constants.
- Providing reusable utility functions.
- Managing student enrollment, scores, GPA calculations, and registration-session statistics.
- Generating tuition calculations, student transcripts, and course reports.

The main objective is to improve code organization, reusability, maintainability, and encapsulation while preserving the required registrar business rules.

## 2. Database Environment

The project was developed and tested using the following environment:

| Component | Description |
|---|---|
| Database | Oracle Database |
| Pluggable Database | XEPDB1 |
| Schema/User | LECTURER |
| SQL Development Tool | Oracle SQL Developer |
| Source Code Editor | Visual Studio Code |
| Version Control | Git and GitHub |

All database objects and package implementations were created and tested in the `LECTURER` schema.

## 3. Project Organization

The `Assignment5` folder contains the following files:

| File | Description |
|---|---|
| `01_setup_and_baseline.sql` | Creates or verifies the required logging objects and runs the initial SQL baseline queries. |
| `02_reg_constants_pkg.sql` | Defines the shared constants package. |
| `03_reg_util_pkg.sql` | Defines reusable utility functions and overloaded functions. |
| `04_registrar_pkg.sql` | Implements enrollment, score recording, GPA recalculation, and session management. |
| `05_report_pkg.sql` | Implements tuition calculations, student transcripts, and course reports. |
| `06_integration_test.sql` | Tests the integration of the four packages and verifies transaction rollback. |
| `07_package_management.sql` | Verifies package status, source information, dependencies, recompilation, and retirement of previous standalone routines. |
| `README.md` | Documents the project, package architecture, implementation, testing, and assignment questions. |
| `29079_Umwali_Keza_Kenia_assignment5.pdf` | Contains screenshots and evidence of package compilation, testing, and verification. |

## 4. Package Architecture and Dependencies

The Registrar Module is organized into four PL/SQL packages.

### 4.1 REG_CONSTANTS_PKG

`REG_CONSTANTS_PKG` centralizes the fixed values used throughout the application.

It defines constants for:

- Letter-grade boundaries and the pass mark.
- Minimum and maximum score values.
- Score-rounding interval.
- GPA divisor and maximum GPA.
- Minimum GPA required for 500-level courses.
- Tuition per credit.
- Student and enrollment status values.
- The five registrar logging action names.

Centralizing these values avoids repeating fixed values across different program units and makes future maintenance easier.

### 4.2 REG_UTIL_PKG

`REG_UTIL_PKG` provides reusable utility functions used by the other packages.

Its public functions include:

- `letter_grade`
- `round_score`
- `student_name`
- `seats_left`
- `format_rwf`

The package also demonstrates function overloading through different parameter types for `student_name` and `seats_left`.

All utility functions are read-only and can be called from SQL statements.

### 4.3 REGISTRAR_PKG

`REGISTRAR_PKG` manages the main registrar operations.

Its public procedures include:

- `enroll_student` using a course ID.
- `enroll_student` using a course code.
- `record_score`.
- `recalculate_gpa`.
- `print_session_summary`.
- `reset_session`.

Private routines handle enrollment validation and logging. Private package variables maintain session statistics for successful enrollments, rejected enrollments, saved scores, rejected scores, and updated GPAs.

The package also includes an initialization section that records the session start time, retrieves the current semester, and displays the package initialization message.

### 4.4 REPORT_PKG

`REPORT_PKG` provides tuition and academic reporting functionality.

Its public functionality includes:

- `tuition_for_student`, which calculates tuition using a student's active enrollments.
- `tuition_for_credits`, which calculates tuition using the configured rate per credit.
- `student_transcript`, which displays a student's course records, grades, GPA, total credits, and tuition.
- `course_report`, which displays course enrollment information, available seats, and grade distributions.

### 4.5 Package Dependency Structure

The packages are organized according to their responsibilities and dependencies:

- `REG_CONSTANTS_PKG` provides shared constants.
- `REG_UTIL_PKG` uses the shared constants and provides reusable utility operations.
- `REGISTRAR_PKG` uses the constants and utility packages to manage registrar operations.
- `REPORT_PKG` uses the relevant package functionality to calculate tuition and generate reports.

This architecture reduces duplication and separates shared functionality from the main registrar and reporting operations.

## 5. Public and Private Elements

Package specifications define the public interfaces that other program units can access, while package bodies contain their implementations.

`REG_CONSTANTS_PKG` exposes shared constants through its specification.

`REG_UTIL_PKG` exposes reusable utility functions and overloaded operations.

`REGISTRAR_PKG` exposes the required enrollment, score-recording, GPA-recalculation, and session-management procedures. Internal validation and logging routines are kept private in the package body.

`REPORT_PKG` exposes tuition functions and reporting procedures.

Keeping helper routines private protects internal implementation details and prevents external program units from calling routines that are not part of the public interface.

## 6. Business Rules Implementation

The packages implement the required registrar business rules:

| Rule | Description |
|---|---|
| R1 | Only active students can enroll in courses. |
| R2 | A student cannot enroll in the same course more than once. |
| R3 | Active enrollments cannot exceed course capacity. |
| R4 | Students enrolling in 500-level courses must have a GPA of at least 3.00. |
| R5 | Scores must be between 0 and 100 and are rounded to the nearest 0.5. |
| R6 | Grades are assigned using the required grading scale: A, B, C, D, and F. |
| R7 | GPA is calculated by averaging graded scores, dividing by 25, rounding to two decimal places, and limiting the maximum GPA to 4.00. |
| R8 | Relevant enrollment, score, and GPA changes are recorded in `REGISTRAR_LOG`. |
| R9 | Package routines do not issue `COMMIT` or `ROLLBACK`; transaction control remains with the calling program. |
| R10 | Tuition is calculated at RWF 150,000 per credit for active enrollments. |

## 7. Testing and Verification

Testing was performed in stages to verify package compilation, functionality, business rules, package integration, and package management.

### 7.1 Phase 0 – Setup and SQL Baseline Verification

The setup script checks whether `REGISTRAR_LOG` and `REGISTRAR_LOG_SEQ` already exist. Existing objects from Assignment 4 are retained, while missing objects are created.

Three baseline SQL queries were executed:

1. **Tuition baseline:** Displays students 1001 to 1010, their full names, active enrollment counts, total credits, and calculated tuition. Students without enrollments are included with zero values.
2. **Grade distribution:** Displays the Computer Science course grade distribution using `CASE` expressions based on scores, together with the number of ungraded enrollments.
3. **Current objects:** Lists the existing standalone functions and procedures from `USER_OBJECTS` and their compilation statuses.

The query outputs were retained for comparison with the results produced by the packages.

### 7.2 Phase 1 – REG_CONSTANTS_PKG

The constants package specification was created to centralize the fixed application values.

Its compilation and availability for use by dependent packages were verified.

### 7.3 Phase 2 – REG_UTIL_PKG

The utility package was implemented with reusable functions and overloaded operations.

The functions were tested for:

- Letter-grade calculation.
- Score rounding.
- Student-name retrieval.
- Available-seat calculation.
- Currency formatting.

A SQL query was also used to demonstrate that the functions could be called from a `SELECT` statement using real database records.

The package specification and body were compiled and verified.

### 7.4 Phase 3 – REGISTRAR_PKG

The registrar package was implemented and tested in four areas:

1. Package initialization and enrollment validation.
2. Score recording, validation, and rounding.
3. GPA recalculation and handling students without graded courses.
4. Session initialization, summary generation, and counter reset.

The tests verified successful enrollment, rejection conditions, score validation, GPA updates, and session-counter behavior.

The private validation and logging routines were also tested through the public package operations.

### 7.5 Phase 4 – REPORT_PKG

The reporting package was compiled and tested.

The tuition functions were tested using student records and compared with the Phase 0 tuition baseline.

The transcript function was tested using Alice Johnson's academic record. The course-report function was tested using Computer Science courses.

The results verified tuition calculations, transcript information, course grades, enrollment totals, and available seats. The Computer Science report was compared with the Phase 0 grade distribution.

### 7.6 Phase 5 – Integration Testing and Package Management

#### 5.1 Integration Testing

The integration test script, `06_integration_test.sql`, verified that the four packages work together correctly.

The tests covered:

- Successful enrollment and enrollment rejection scenarios.
- Both versions of the `seats_left` function.
- Score recording and invalid-score rejection.
- GPA recalculation.
- Tuition calculations for students 1001 and 1010.
- Registration-session summaries and counter resets.
- Private package routine access.
- Transaction rollback and database verification.

**Integration test results:**

All tests P1–P15 were executed. The actual results matched the expected results, including successful enrollment, the required rejection messages, available-seat calculations, score rounding, GPA recalculation, and tuition calculations.

The session summary before reset reported:

- Students enrolled: 1.
- Enrollments rejected: 5.
- Scores saved: 1.
- Scores rejected: 1.
- GPAs updated: 1.

The reset operation returned all session counters to zero. The external attempt to call `registrar_pkg.can_enroll` produced the expected PLS-00302 compilation error, confirming that the routine is private.

After the final rollback, SQL verification confirmed that `ENROLLMENTS` contained 75 rows and that no integration-test records remained in `REGISTRAR_LOG`.

#### 5.2 Package Management

The package-management script, `07_package_management.sql`, was used to verify the four packages and their database metadata.

The verification covers:

- Package specifications and bodies listed through `USER_OBJECTS`.
- Package source-line counts obtained from `USER_SOURCE`.
- Package dependencies obtained from `USER_DEPENDENCIES`.
- Recompilation of the `REGISTRAR_PKG` body using `ALTER PACKAGE`.
- Verification of the package compilation status after recompilation.
- Verification that no package depends on the previous standalone Assignment 4 routines before those routines are retired.
- Final verification of database objects after the standalone routines are dropped.

The package-management results are documented using the SQL output and screenshots in the accompanying report.

## 8. Answers to Assignment Questions

### Question 1 – Why does REG_CONSTANTS_PKG not require a package body?

`REG_CONSTANTS_PKG` contains constant declarations and does not require executable implementation logic. Its required functionality is provided entirely through the package specification, so a package body is unnecessary.

If the tuition rate changes next year, the constant declaration in the package specification must be updated. Since the specification has changed, dependent program units may become invalid and need to be recompiled. This includes packages and other program units that depend on the constants package.

### Question 2 – When does package initialization execute?

A package initialization section executes the first time the package is referenced in a database session.

After initialization, the package instance and its variables remain available for the rest of that session. Calling the package again in the same session does not execute the initialization section again.

When a new database session is opened, Oracle creates a new package instance. The initialization section executes again when that session first references the package.

During testing, the initialization message was displayed on the first package call. A second call in the same session did not display the initialization message again. When the package was first referenced in a new session, the initialization message appeared again.

### Question 3 – What happens to package variables after ROLLBACK?

A database `ROLLBACK` reverses transactional database changes, but it does not automatically reset PL/SQL package variables held in session memory.

Therefore, package session counters do not automatically return to their earlier values simply because a database transaction is rolled back.

In the integration test, `reset_session` was called before the final rollback. It set the five session counters to zero. After the rollback, calling `print_session_summary` again showed that the counters remained at zero.

This demonstrates that the database transaction and PL/SQL package state are managed separately. The rollback reversed the database changes, while the package counters retained the values established by the explicit reset.

### Question 4 – What is the difference between changing a package body and changing a package specification?

Changing a package body normally changes the internal implementation without changing the public interface. Therefore, dependent program units generally do not need recompilation when the package specification remains unchanged.

Changing a package specification changes the public interface, including its declarations and exposed elements. This can invalidate dependent program units because their references to the package interface may need to be checked again.

The package specification therefore defines the contract available to other program units, while the package body contains the implementation of that contract.

## 9. Challenges Faced and Solutions

One challenge was organizing the standalone routines from Assignment 4 into a clear package structure. This was addressed by separating shared constants, utility functions, registrar operations, and reporting functionality into different packages.

Another challenge was managing public and private routines. Package specifications were used to expose only the required operations, while helper routines were placed in package bodies.

Testing overloaded functions required understanding how Oracle identifies the correct function using parameter types and signatures.

Transaction rollback and package session state also required attention because database changes and PL/SQL package variables behave differently. This was addressed by checking database records and session summaries separately.

## 10. Lessons Learned

This assignment improved my understanding of PL/SQL packages and how they organize database operations.

I learned how package specifications and bodies separate public interfaces from private implementation, how encapsulation protects internal routines, and how function overloading supports different parameter types.

I also learned the importance of shared constants, reusable functions, package initialization, session state, and package dependencies.

Finally, I gained practical experience with transaction control, database rollback, package recompilation, and the management of obsolete standalone routines.

## 11. Conclusion

Assignment 5 improved the Registrar Module by organizing its functionality into four PL/SQL packages.

The implementation demonstrates package specifications and bodies, encapsulation, function overloading, package initialization, session state, tuition calculations, academic reporting, and package dependency management.

The completed module provides a more organized, reusable, and maintainable structure than the standalone-routine approach used in Assignment 4.

The accompanying SQL scripts and PDF report provide the implementation and testing evidence for the assignment.
