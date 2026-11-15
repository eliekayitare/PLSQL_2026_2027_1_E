# Assignment 4: The AUCA Registrar Module – Procedures and Functions

* **University:** Adventist University of Central Africa (AUCA)
* **Department:** Information Technology
* **Course:** INSY 8311 – Database Development with PL/SQL
* **Assignment:** Assignment 4 (small Project)
* **Student Name:** Jean D'Amour NDAGIJIMANA
* **Student ID:** 20251SEN017
* **Submission Deadline:** November 15, 2026

---

## 1. Project Overview
The Registrar's Office at the Adventist University of Central Africa (AUCA) previously managed student enrollments, course capacities, and academic grades using manual 'UPDATE' and 'INSERT' statements. This direct table manipulation introduced severe data integrity vulnerabilities, such as duplicate student registrations, over-enrolled course capacities, out-of-range scores (e.g., 105), and untracked GPA alterations.
The purpose of this project is to build a robust, secure, and automated database module composed of stored functions and procedures. Registrar staff never touch underlying tables directly anymore; instead, they execute modular functions and procedures that programmatically enforce institutional business rules and maintain an exhaustive audit trail in a centralized logging table.

---

## 2. Project Objectives
The core objectives of this implementation include:
* **Helper Functions:** Building clean, non-modifying functions to handle letter grades, student name lookups, available seat calculations, student score averages, and pre-enrollment validation.
* **Core Procedures:** Developing transactional procedures for system logging, score rounding, student enrollment management, score recording, and GPA recalculation.
* **Batch Processing & Cursors:** Implementing bulk operations using explicit cursors and cursor `FOR` loops to recalculate student GPAs and generate structured departmental course reports.
* **Integration Testing:** Simulating a high-volume "Registration Day" scenario via an end-to-end transaction script incorporating comprehensive test cases (T1–T15) and rollback safety.

---

## 3. Database Environment and Requirements
The module was developed and tested within the following technical environment:
* **Database System:** Oracle Database (configured on 'XEPDB1' container/pluggable architecture)
* **Development Interface:** Oracle SQL Developer
* **User Schema:** Lecturer database user session
* **Base Tables:** 'STUDENTS', 'COURSES', 'ENROLLMENTS', 'EMPLOYEES', and 'DEPARTMENTS'
* **New Audit Table:** `REGISTRAR_LOG` (with a primary key, action check constraints, and default user/timestamp tracking)
* **Sequence:** `REGISTRAR_LOG_SEQ` configured with `NOCACHE` for continuous, gap-free audit logging

---

## 4. Business Rules (R1–R9)
The software module strictly enforces the following institutional business rules:
* **R1:** Only students whose status is "Active" may enroll in a course.
* **R2:** A student cannot be enrolled twice in the same course.
* **R3:** The number of Active enrollments in a course may not exceed its 'max_students' limit.
* **R4:** 500-level courses (where the first digit of the course code is 5, e.g., 'CS501') require a minimum student GPA of 3.0.
* **R5:** Scores must be strictly between 0 and 100, and are rounded to the nearest 0.5 before storage (e.g., 87.3 becomes 87.5).
* **R6:** Letter grades are mapped as follows: 90+ = 'A', 80 to <90 = 'B', 70 to <80 = 'C', 60 to <70 = 'D', and below 60 = 'F'.
* **R7:** GPA is calculated as the average of graded scores divided by 25, rounded to two decimal places and capped at a maximum of 4.00. It is recalculated only when a student has at least one graded course.
* **R8:** Every enrollment, rejected enrollment, score modification, and GPA change is audited in REGISTRAR_LOG, capturing the database USER and SYSDATE timestamp.
* **R9:** Functions and procedures do not execute COMMIT or 'ROLLBACK'. Transaction control is strictly deferred to the calling program

---

## 5. Implementation Details and Design Decisions.

## 5.1. Phase 0: Setup and SQL Baseline

## 5.1.1.Implementation 
* **Practice:**Created REGISTRAR_LOG with explicit data types, primary key constraints, default metadata (DEFAULT USER, DEFAULT SYSDATE), and a strict CHECK constraint (action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE')). Paired with registrar_log_seq using NOCACHE.
## 5.1.2 Design Decision:
* **Constraint-Driven Integrity:** Enforcing action types at the table constraint level prevents rogue logging inserts from application code bugs.
* **NOCACHE Sequence:** Utilizing NOCACHE ensures that audit logs maintain strict, uninterrupted sequential numbering without gap jumps during database instance reboots, which is critical for academic auditing trails.

## 5.2.Phase 1: Helper Functions

## 5.2.1.Implementation
* **Practice:**Developed five non-modifying functions (fn_letter_grade, fn_student_name, fn_seats_left, fn_student_average, and fn_can_enroll) adhering to Rule R9.
## 5.2.2.Design Decision
* **VARCHAR2 vs. BOOLEAN in fn_can_enroll:** In Oracle PL/SQL, boolean data types (TRUE, FALSE) are native exclusively to procedural blocks and cannot be queried, projected, or evaluated directly within pure SQL SELECT statements. By configuring fn_can_enroll to return descriptive error strings (e.g., 'OK', 'COURSE FULL', 'GPA TOO LOW'), the function can be invoked seamlessly inside SQL queries while allowing procedures to instantly capture exact rejection reasons.

## 5.3.Phase 2: Core Procedures

## 5.3.1.Implementation 
* **Practice:**Created transactional procedures (pr_log_action, pr_round_score, pr_enroll_student, pr_record_score, and pr_recalculate_gpa).
## 5.3.2.Design Decision:
* **Parameter Mode Selections:** Leveraged IN OUT parameters in pr_round_score for efficient in-place numerical mutation, and OUT parameters across enrollment and GPA procedures to feed status feedback back to callers without raising unhandled exceptions.
* **Defensive Exception Handling:** Embedded local NO_DATA_FOUND exception blocks inside score and enrollment procedures so that missing identifiers log rejections gracefully rather than crashing bulk execution flows.


## 5.4.Phase 3: Batch Processing and Reports.

## 5.4.1.Implementation. 
* **Practice:**Implemented pr_recalculate_all_gpas using a cursor FOR loop and pr_course_report using parameterized cursors.
## 5.4.2.Design Decision.
* **Implicit Cursor Management via FOR Loops:** Utilizing cursor FOR loops for batch GPA updates handles record declaration, opening, fetching, and closing automatically, eliminating boilerplate code and reducing memory leakage risks.
* **Parameterized Inner Cursors:** In pr_course_report, pairing an outer department/course cursor with an inner parameterized cursor (c_enrollments(cp_course_id)) cleanly separates course-level iterations from student-grade score evaluations and GPA tier calculations (CASE structures).

## 5.5.Phase 4: Integration Test.

## 5.5.1.Implementation .
* **Practice:**Assembled the comprehensive 05_registration_day_test.sql script covering test scenarios T1 through T15 across 7 operational steps.
## 5.5.2.Design Decision.
* **Transaction Wrapping and Rollback:** Wrapped the entire test suite in a single transaction that concludes with an explicit ROLLBACK. This guarantees complete database idempotency, ensuring that running and re-running test scripts during evaluation never permanently pollutes production course capacities or student records.

## 6: Challenges Encountered and Lessons Learned.

## 6.1.Handling Non-Existent Entity Lookups (ORA-01403).

* **Challenge:** During initial integration testing (specifically Test Case T7 involving course 999), fn_can_enroll correctly caught that the course did not exist and returned 'COURSE NOT FOUND'. However, the subsequent line in pr_enroll_student attempted an immediate SELECT course_code INTO v_course_code FROM courses WHERE course_id = p_course_id;, which triggered an unhandled ORA-01403: no data found exception before eligibility validation branching could complete.
* **Solution:** Restructured pr_enroll_student so that database lookups for course codes and student names occur strictly after confirming that v_check = 'OK', ensuring invalid requests branch directly to the rejection logging block safely.
* **Lesson Learned:** Validating data and checking return codes before executing dependent table lookups prevents unhandled NO_DATA_FOUND exceptions and ensures clean error routing.

## 6.2.Strict Adherence to Rule R9 (Transaction Scope Isolation):

* **Challenge:** Maintaining transaction boundary rules required ensuring that helper logging procedures (pr_log_action) never issued autonomous commits or rollbacks. If an internal exception occurred, it had to propagate within the caller's transaction context so that the final Phase 4 test rollback (ROLLBACK) could cleanly wipe all test artifacts and reset the database state to exactly 75 initial enrollments and 0 test log rows.
* **Lesson Learned:** Leaving COMMIT and ROLLBACK strictly to the calling program guarantees a unified transaction scope, enabling atomic operations and safe, repeatable test rollbacks.

## 6.3.PL/SQL Syntax & Delimiter Precision.

* **Challenge:** Encountered minor compilation warnings and execution syntax halts (such as PLS-00103 when expecting semicolons before sequential sub-blocks) due to missing line terminators between DBMS_OUTPUT.PUT_LINE statements and subsequent procedure calls.
* **Lesson Learned:** Rigorous block formatting, explicitly naming END statements (e.g., END pr_enroll_student;), and verifying cursor loops significantly enhance code maintainability and streamline compiler diagnostics in Oracle SQL Developer.







~END~












