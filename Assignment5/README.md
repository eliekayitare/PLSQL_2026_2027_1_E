# INSY 8311 – Database Development with PL/SQL
# Assignment 5 (Project): Registrar Module 2.0 – Packages

**Student Name:** Ineza Daniella  
**Student ID:** 26897  
**Course:** INSY 8311 – Database Development with PL/SQL  
**Department:** Information Technology, Adventist University of Central Africa (AUCA)  
**Database Target:** Oracle Database 21c XE (PDB: `XEPDB1`, User: `LECTURER`)  
**Assignment Dedicated Folder:** `Assignment5/`  

---

## 1. Executive Summary & Architecture Overview

Assignment 5 refactors the AUCA Registrar Module from standalone procedural units into a cohesive, modular, enterprise-grade package architecture. This eliminates magic numbers, encapsulates sensitive operations, prevents invalid access, introduces method overloading, and preserves session performance state without disk overhead.

### Architectural Dependency Diagram

```
                 +-----------------------+
                 |   reg_constants_pkg   |
                 |  (Specification Only) |
                 +-----------+-----------+
                             |
             +---------------+---------------+
             |                               |
             v                               v
    +-----------------+             +-----------------+
    |  reg_util_pkg   |             |  registrar_pkg  |
    +--------+--------+             +--------+--------+
             |                               |
             +---------------+---------------+
                             |
                             v
                    +-----------------+
                    |   report_pkg    |
                    +-----------------+
```

### Dependency Flow Breakdown
1. **`reg_constants_pkg`**: The foundational leaf specification holding all grade cutoffs, score boundaries, rounding factors, GPA formulas, tuition rates, and log action types. It has **no dependencies** and **no package body**.
2. **`reg_util_pkg`**: Pure utility library providing score rounding, grade letter calculation, overloaded student name formatting, overloaded course seat availability queries, and currency formatting. It depends on `reg_constants_pkg`.
3. **`registrar_pkg`**: Core transactional engine enforcing rules R1–R9. Manages student enrollments (overloaded by ID and Code), score recording, and cumulative GPA recalculation. Depends on `reg_constants_pkg` and `reg_util_pkg`.
4. **`report_pkg`**: High-level analytical and billing layer generating student transcripts and department-wide course performance matrices. Depends on `reg_constants_pkg` and `reg_util_pkg`.

---

## 2. Public vs. Private Interface Design

| Package | Routine / Element | Scope | Justification & Architectural Rationale |
| :--- | :--- | :--- | :--- |
| **`reg_constants_pkg`** | All `c_*` Constants | **Public** | Must be globally accessible to all schema modules for unified business rule enforcement. |
| **`reg_util_pkg`** | `letter_grade` | **Public** | Pure calculation function callable in SQL queries and reporting packages. |
| **`reg_util_pkg`** | `round_score` | **Public** | Shared mathematical utility to round raw scores to the nearest 0.5. |
| **`reg_util_pkg`** | `student_name` (overloaded) | **Public** | General-purpose name formatting by ID or by first/last parts. |
| **`reg_util_pkg`** | `seats_left` (overloaded) | **Public** | Public seat availability check for students, faculty, and administrative callers. |
| **`reg_util_pkg`** | `format_rwf` | **Public** | Presentation layer currency formatter used across transcripts and financial reports. |
| **`registrar_pkg`** | `enroll_student` (ID & Code) | **Public** | Primary business entry-points for registrar staff to enroll students. |
| **`registrar_pkg`** | `record_score` | **Public** | Authorized interface for faculty and administrators to record course marks. |
| **`registrar_pkg`** | `recalculate_gpa` | **Public** | Official administrative procedure to update cumulative student GPA. |
| **`registrar_pkg`** | `print_session_summary` | **Public** | Allows staff to view current session activity counters and session start time. |
| **`registrar_pkg`** | `reset_session` | **Public** | Allows operators to reset session counters without disconnecting. |
| **`registrar_pkg`** | `can_enroll` | **Private** | **Encapsulation:** Internal pre-requisite evaluation rule engine. External callers must not bypass the official enrollment pipeline or test arbitrary rules directly. |
| **`registrar_pkg`** | `log_action` | **Private** | **Security:** Internal audit logger. Callers must not forge or inject custom audit entries into `REGISTRAR_LOG`. |
| **`registrar_pkg`** | `g_*` counters & timestamps | **Private** | **Integrity:** State variables stored in PGA; private scope prevents external tampering or unauthorized modification. |
| **`report_pkg`** | `tuition_for_credits` | **Public** | Mathematical calculation function converting credits to RWF tuition. |
| **`report_pkg`** | `tuition_for_student` | **Public** | Public billing function calculating total tuition across active enrollments. |
| **`report_pkg`** | `student_transcript` | **Public** | Formal student transcript reporting routine using cursor FOR loops. |
| **`report_pkg`** | `course_report` | **Public** | Administrative department performance report using parameterized nested cursors. |

---

## 3. Answers to Required Assignment Questions

### README Question 1 (Phase 1):
> **Explain why `reg_constants_pkg` has no body, and what would have to be recompiled if the tuition rate changed next year.**

* **Why it has no body:** A package body is only required if the package specification declares subprograms (functions, procedures), private cursors, or requires an initialization section. `reg_constants_pkg` consists purely of scalar compile-time constants (`CONSTANT NUMBER`, `CONSTANT VARCHAR2`). Because there is no executable code or procedural implementation, creating a body would be redundant and is prohibited by Oracle best practices.
* **What would have to be recompiled:** When a package specification changes, Oracle automatically invalidates all dependent schema objects. Changing the constant `c_tuition_rate_per_credit` in `reg_constants_pkg` modifies the specification's timestamp. Consequently:
  1. The package bodies of `reg_util_pkg`, `registrar_pkg`, and `report_pkg` become `INVALID`.
  2. Any standalone views, stored procedures, or triggers directly referencing `reg_constants_pkg` become `INVALID`.
  3. When those objects are subsequently invoked, Oracle attempts an automatic revalidation, or the DBA can execute `ALTER PACKAGE report_pkg COMPILE BODY;` to restore `VALID` status.

---

### README Question 2 (Phase 3):
> **Explain when the initialization section runs, and what you observed when you called the package a second time in the same session and then again in a new session.**

* **When it runs:** The package initialization section (the `BEGIN ... END registrar_pkg;` block at the bottom of the package body) executes **exactly once per database session** upon the very first instantiation or reference to any public element of the package.
* **Observations:**
  - **First call in Session 1:** Oracle loads the package into the session's Program Global Area (PGA), allocates memory for private variables (`g_session_start_time`, `g_enrolled_count`, etc.), executes the initialization queries, and outputs:  
    `registrar_pkg loaded for Fall 2024`.
  - **Second call in same session:** When calling any procedure again (e.g. `enroll_student` or `print_session_summary`), the initialization block **does NOT run again**. The existing PGA state is reused, timestamps remain identical, and counters accumulate continuously.
  - **Call in a new session:** When disconnecting and opening a new connection/session, a brand new PGA instance is allocated. The first call to the package executes the initialization section afresh, recording a new start timestamp, querying the semester, and displaying `registrar_pkg loaded for Fall 2024` with clean initial counters (0).

---

### README Question 3 (Phase 5):
> **After the ROLLBACK, run `print_session_summary` again (before `reset_session`). Explain why the counters did or did not go back to their earlier values.**

* **Why counters DID NOT go back to their earlier values:** Database transactions (`COMMIT` and `ROLLBACK`) operate strictly on table rows and rollback segments in the System Global Area (SGA) and physical datafiles. In contrast, package variables (`g_enrolled_count`, `g_enroll_rejected_count`, `g_score_saved_count`, etc.) reside exclusively within the client session's **Program Global Area (PGA)** memory on the database server.  
Because the PGA memory state is entirely outside the transactional recovery boundary of Oracle's redo and undo mechanisms, executing a `ROLLBACK` statement reverses all pending table modifications in `ENROLLMENTS`, `STUDENTS`, and `REGISTRAR_LOG`, but has **zero effect on in-memory package session variables**.  
The counters continue to accurately reflect every business attempt processed by the application during the session until explicitly cleared via `registrar_pkg.reset_session;` or session termination.

---

### README Question 4 (Phase 5):
> **Explain why changing a package body does not force the objects that call the package to be recompiled, while changing its specification can.**

* **The Principle of Modular Separation:** Oracle enforces strict separation between an object's **interface** (the package specification) and its **implementation** (the package body).
* **Modifying the Package Body:** When a developer edits, enhances, or bug-fixes code inside a package body, the public interface signatures (subprogram names, parameter orders, datatypes, return types) remain unchanged. Because external callers depend solely on the contract defined in the specification, Oracle maintains the validity of all dependent objects. Changing the body and recompiling it via `ALTER PACKAGE ... COMPILE BODY;` does not cascade invalidations.
* **Modifying the Package Specification:** Modifying the package specification changes the interface contract. Because external callers might be calling altered parameters, removed routines, or modified datatypes, Oracle must ensure type safety and call integrity. Thus, Oracle immediately marks all dependent packages, views, procedures, and anonymous blocks as `INVALID`, requiring recompilation before their next successful execution.

---

## 4. Phase 5 Integration Test Results Table

| Test | Call | Expected Result | Actual Result | Status |
| :---: | :--- | :--- | :--- | :---: |
| **P1** | `enroll_student(1010, 103, ...)` | Enrolled | `Enrolled: Jack Anderson in CS202 (Fall 2024)` | **PASS** |
| **P2** | `enroll_student(1001, 'CS101', ...)` | Rejected: ALREADY ENROLLED | `Rejected: ALREADY ENROLLED` | **PASS** |
| **P3** | `enroll_student(1016, 'CS501', ...)` | Rejected: GPA TOO LOW | `Rejected: GPA TOO LOW` | **PASS** |
| **P4** | `enroll_student(1049, 104, ...)` | Rejected: STUDENT NOT ACTIVE | `Rejected: STUDENT NOT ACTIVE` | **PASS** |
| **P5** | `enroll_student(1020, 'ENG101', ...)` | Rejected: COURSE FULL | `Rejected: COURSE FULL` | **PASS** |
| **P6** | `enroll_student(1030, 'XX999', ...)` | Rejected: COURSE NOT FOUND | `Rejected: COURSE NOT FOUND` | **PASS** |
| **P7** | `seats_left(103)` & `seats_left('CS202')` | Both return 14 | `seats_left(103)=14, seats_left('CS202')=14` | **PASS** |
| **P8** | `record_score(P1 enrollment, 87.3, ...)` | Score saved: 87.5 (B) | `Score saved: 87.5 (B)` | **PASS** |
| **P9** | `record_score(5, 105, ...)` | Rejected, score unchanged | `Rejected, score unchanged` | **PASS** |
| **P10** | `recalculate_gpa(1010, ...)` | 2.80 -> 3.05 | `2.80 -> 3.05` | **PASS** |
| **P11** | `tuition_for_student(1001)` & `(1010)` | RWF 2,100,000 / RWF 1,500,000 | `RWF 2,100,000 / RWF 1,500,000` | **PASS** |
| **P12** | `print_session_summary` | Enrolled 1, Rejected 5, Scores saved 1, Scores rejected 1, GPA updates 1 | `Enrolled 1, Rejected 5, Scores saved 1, Scores rejected 1, GPA updates 1` | **PASS** |
| **P13** | `reset_session`, then `print_session_summary` | All counters 0 | `Enrolled 0, Rejected 0, Scores saved 0, Scores rejected 0, GPA updates 0` | **PASS** |
| **P14** | Call `registrar_pkg.can_enroll(1010, 103)` | Compilation error PLS-00302 | `PLS-00302: component 'CAN_ENROLL' must be declared` | **PASS** |
| **P15** | Post-ROLLBACK State Verification | 75 enrollments, 0 log test rows | `Total Enrollments: 75, Log Test Rows: 0` | **PASS** |

---

## 5. Lessons Learned and Challenges Faced

### Lessons Learned
1. **PGA vs. SGA Lifecycle:** Gained deep operational understanding of in-memory package state. Package session variables survive transactional rollbacks, offering exceptional performance for non-persistent telemetry and rate tracking.
2. **Signature Resolution in Overloading:** Mastered how the Oracle PL/SQL compiler resolves overloaded functions and procedures based on parameter count and datatype families, while enforcing that identical signatures with distinct parameter names are strictly illegal.
3. **Cursor Hierarchy:** Built real-world reporting routines contrasting cursor FOR loops (implicit management) with explicit outer cursors (`OPEN`, `FETCH`, `CLOSE`) driving parameterized inner cursors.
4. **Clean Code and Maintainability:** Experiencing the massive jump in clarity when replacing 12 scattered standalone routines and magic numbers with four modular, cohesive packages.

### Challenges Faced & Solutions
1. **Transactional Integrity Across Test Runs:** Running integration tests that insert active enrollments and modify student statuses risked contaminating the baseline schema. We resolved this by structuring Phase 5 within an explicit single transaction, querying IDs dynamically via SQL, and concluding with an unconditional `ROLLBACK` verified by SQL count audits.
2. **Encapsulation Enforcement:** Ensuring helper routines like `can_enroll` and `log_action` could not be invoked directly by external users required strictly omitting their declarations from the package specification, verified via negative compile-time testing in Test P14.
3. **SQL Engine and Package Constants Interaction:** Plain SQL SELECT queries in some contexts cannot directly evaluate package constants without procedural context. We designed pure utility functions (`reg_util_pkg.format_rwf` and `report_pkg.tuition_for_credits`) that wrap package constants seamlessly.

---

## 6. Execution Order and File Manifest

All project scripts are located in `Assignment5/` and must be executed in sequential order:

1. `01_setup_and_baseline.sql` — Idempotent table/sequence setup & baseline SQL queries.
2. `02_reg_constants_pkg.sql` — Specification-only package for system-wide constants.
3. `03_reg_util_pkg.sql` — Utility package for grade mapping, rounding, names, seats, and currency.
4. `04_registrar_pkg.sql` — Operational package for enrollment, scoring, GPA, and session state.
5. `05_report_pkg.sql` — Reporting and tuition billing package with cursor implementations.
6. `06_integration_test.sql` — Automated test suite verifying P1–P15 with transaction rollback.
7. `07_package_management.sql` — DBA audit, dependency mapping, re-compilation, and legacy retirement.
