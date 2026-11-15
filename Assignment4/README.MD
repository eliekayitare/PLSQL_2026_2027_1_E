# Registrar Management System – Phase 0: Logging Module

**Author:** Isano Manyovu Prince Julien  
**Student ID:** 29762  
**Database:** Oracle Database (SQL & PL/SQL)  

## 1. Project Overview
This module establishes a reliable database logging mechanism for the Registrar Management System. It tracks critical system activities, including student enrollments, rejected enrollment attempts, score updates, rejected score updates, and GPA updates.

## 2. Module Organization & Setup (Phase 0)
The setup script prepares the database environment through the following steps:
* **Server Output:** Enables output messages using `SET SERVEROUTPUT ON`.
* **Cleanup:** Uses PL/SQL blocks with `EXECUTE IMMEDIATE` and exception handling to safely drop existing logging objects if re-running.
* **Sequence:** Creates `REGISTRAR_LOG_SEQ` starting at 1 with an increment of 1.

* **Logging Table:** Creates `REGISTRAR_LOG` containing:
  * `log_id` (Primary Key)
  * `action` (Restricted via CHECK constraint)
  * `student_id` & `course_id`
  * `details`
  * `logged_by` (Defaults to `USER`)
  * `logged_at` (Defaults to `SYSDATE`)

## 3. Key Design Decisions
* **Automated Keys:** Utilized an Oracle sequence for `log_id` to prevent duplicate primary keys.
* **Data Integrity:** Implemented a `CHECK` constraint on the `action` column allowing only `ENROLL`, `ENROLL_REJECTED`, `SCORE`, `SCORE_REJECTED`, and `GPA_UPDATE`.
* **Automated Defaults:** Used `DEFAULT USER` and `DEFAULT SYSDATE` for consistent tracking without manual input.
* **Script Flexibility:** Used exception handling (`WHEN OTHERS THEN NULL`) during cleanup drops so the script can be re-run easily during development.
* **Data Types:** Selected `VARCHAR2` for text storage and message handling.

## 4. Challenges Addressed & Lessons Learned
* **Script Re-runability:** Resolved by wrapping drop commands in exception blocks to avoid errors when objects don't exist.
* **Integrity & Automation:** Gained practical experience combining SQL and PL/SQL to enforce constraints, automate IDs, and leverage built-in database audit defaults (`USER`, `SYSDATE`).

# Registrar Management System – Phase 0.2: GPA Check Baseline Query

**Author:** Isano Manyovu Prince Julien  
**Student ID:** 29762  
**Database:** Oracle Database (SQL & PL/SQL)  

## 1. Overview
This query establishes a baseline snapshot of student GPA accuracy before deploying automated PL/SQL recalculation procedures. It audits the `STUDENTS` and `ENROLLMENTS` tables to identify records where a student's stored GPA significantly deviates from their actual academic performance under Business Rule **R7**.

## 2. Query Logic & Breakdown
- **Student Identification:** Retrieves `student_id` and concatenates `first_name` and `last_name` into a readable `student_name`.
- **Rule R7 GPA Calculation:** Computes each student's true GPA using an inline subquery that averages all graded enrollments (`score IS NOT NULL`), divides the result by `25`, and rounds to `2` decimal places (`ROUND(AVG(score) / 25, 2)`).
- **Variance Measurement:** Uses `ABS()` to calculate the exact absolute difference (`gpa_difference`) between `stored_gpa` and `calculated_gpa`.
- **Threshold Filtering:** Filters the results with `WHERE ABS(...) > 0.5` so only significant discrepancies are flagged for review.

## 3. Key Design Decisions
- **Inline Subquery Aggregation:** Grouping and averaging scores in an inline view (`g`) before joining to `STUDENTS` ensures accurate per-student calculations without duplicating student rows.
- **Filtering Ungraded Enrollments (`score IS NOT NULL`)



:** Excludes pending/ungraded courses from the average so missing scores do not artificially lower a student's calculated GPA, strictly honoring Rule **R7**.
- **Schema-Aligned Concatenation:** Explicitly concatenates `s.first_name || ' ' || s.last_name` to match the underlying `STUDENTS` table structure and avoid invalid column identifier errors.

## 4. Purpose in the Module
Keeping this baseline output provides a clear "before" snapshot that will later be compared against the batch GPA recalculation procedure (`pr_recalculate_all_gpas`) in **Phase 3** to verify how many student GPAs were corrected.

## 5. Challenges Faced
- **Schema Column Discrepancies:** Encountered an `ORA-00904: invalid identifier` error when initially assuming a single `full_name` column, which was successfully resolved by explicitly concatenating `first_name || ' ' || last_name`.
- **Handling Ungraded Courses:** Ensuring that students with pending or null scores were properly filtered out from the GPA average calculation so that missing grades did not corrupt the baseline variance check.

## 6. Lessons Learned
- **Mathematical Modeling in SQL:** Gained practical experience translating complex business rules (Rule R7: average score divided by 25, rounded to 2 decimal places) directly into aggregate SQL functions.
- **Absolute Variance Thresholding:** Learned how to use the `ABS()` function combined with conditional filtering to isolate meaningful data anomalies (differences greater than 0.5) from minor rounding variations.


## Phase 1: Helper Functions (`02_functions.sql`)

This phase implements five standalone helper functions designed for read-only data lookup, score evaluation, and validation logic. None of these functions modify database tables, allowing them to be safely invoked directly inside SQL queries.

### Implemented Functions
1. **`fn_letter_grade(p_score IN NUMBER) RETURN VARCHAR2`**
   - **Purpose:** Converts a numeric score into a letter grade (`A` through `F`) based on standard grading thresholds (`R6`). Returns `NULL` if the input score is `NULL`.
2. **`fn_student_name(p_student_id IN students.student_id%TYPE) RETURN VARCHAR2`**
   - **Purpose:** Performs a secure lookup to return the student's full name (concatenating first and last name). Returns `'Unknown student'` if the specified ID does not exist.
3. **`fn_seats_left(p_course_id IN courses.course_id%TYPE) RETURN NUMBER`**
   - **Purpose:** Calculates available course capacity (`max_students` minus Active enrollments) (`R3`). Returns `NULL` if the course ID is invalid.
4. **`fn_student_average(p_student_id IN students.student_id%TYPE) RETURN NUMBER`**
   - **Purpose:** Computes the average of all graded scores for a given student, rounded to 2 decimal places (`R7`). Returns `NULL` if no graded courses exist.
5. **`fn_can_enroll(p_student_id IN students.student_id%TYPE, p_course_id IN courses.course_id%TYPE) RETURN VARCHAR2`**
   - **Purpose:** Validates student registration eligibility against rules `R1` through `R4` in strict sequential order. Returns `'OK'` if all checks pass, or the exact text of the first failed rule (`'STUDENT NOT FOUND'`, `'STUDENT NOT ACTIVE'`, `'COURSE NOT FOUND'`, `'ALREADY ENROLLED'`, `'COURSE FULL'`, or `'GPA TOO LOW'`).

---

### Technical Design Note: Why `fn_can_enroll` Returns `VARCHAR2` Instead of `BOOLEAN`

- **SQL vs. PL/SQL Data Type Limitation:** In Oracle Database, the `BOOLEAN` data type is strictly a **PL/SQL-only** type. It can be manipulated within procedural blocks (`BEGIN ... END`), but **it is not supported in SQL statements**. 
- **Impact in SQL Queries:** If a function returning a native PL/SQL `BOOLEAN` is called directly inside a `SELECT` statement, Oracle throws a compilation/execution error (`ORA-00902: invalid datatype` or `PLS-00422`). Because `fn_can_enroll` must be callable across rows within reports and queries, it must return a standard SQL-compatible data type like `VARCHAR2`.
- **Descriptive Error Reporting:** Returning a `VARCHAR2` string provides a powerful operational advantage over a simple `TRUE`/`FALSE` boolean flag. Instead of merely knowing that enrollment was denied, the function instantly yields the **exact cause of rejection** (e.g., `'COURSE FULL'` or `'GPA TOO LOW'`), simplifying troubleshooting and logging.

---

### Challenges Faced & Lessons Learned (Phase 1)

#### **Challenges Faced**
- **Enforcing Strict Validation Order in `fn_can_enroll`:** Checking business rules out of sequence (such as evaluating course capacity or GPA requirements before confirming whether the student or course actually exists) risked triggering unhandled `NO_DATA_FOUND` exceptions or returning incorrect rejection messages. Designing a strictly sequential evaluation flow (`STUDENT NOT FOUND` $\rightarrow$ `STUDENT NOT ACTIVE` $\rightarrow$ `COURSE NOT FOUND` $\rightarrow$ `ALREADY ENROLLED` $\rightarrow$ `COURSE FULL` $\rightarrow$ `GPA TOO LOW`) was vital for deterministic validation.
- **Dynamic 500-Level Course Detection (`R4`):** Course codes combine alphanumeric prefixes and numbers (e.g., `CS501`). Extracting the numeric block reliably required combining `REGEXP_REPLACE(v_course_code, '[^0-9]', '')` with `SUBSTR(..., 1, 1) = '5'` to accurately flag 500-level courses across any department code.

#### **Lessons Learned**
- **Read-Only Purity & Code Reuse:** Delegating course capacity lookups within `fn_can_enroll` directly to `fn_seats_left` eliminated code duplication and kept all Phase 1 helper functions strictly side-effect-free, enabling them to execute seamlessly inside SQL `SELECT` statements.
- **The Power of `VARCHAR2` Return Types:** Leveraging descriptive `VARCHAR2` strings instead of restricted PL/SQL `BOOLEAN` types transformed a binary pass/fail check into a descriptive diagnostic tool, returning actionable error reasons directly inside query outputs and logs.


## Phase 2: Core Procedures (`03_procedures.sql`)

# AUCA Registrar Module — Assignment 4 (Phase 1 & Phase 2.1)
**Student Name:** Isano Manyovu Prince Julien  
**Student ID:** 29762  
**Branch:** `29762_isano_manyovu_assignment4`  
**Local Repository Path:** `C:\Users\ISANO\PLSQL_2026_2027_1_E\Assignment4`

---

## Overview
This documentation covers the completed implementation of **Phase 1 (Helper Functions)** and the initial core logging component of **Phase 2 (`pr_log_action`)** for the academic registrar module. These components establish the foundational validation rules, grading logic, and audit trails required to maintain data integrity and compliance.

---

## Implemented Components

### 1. Phase 1: Helper Functions (`02_functions.sql`)
* **`fn_is_student_active(p_student_id)`**: Validates if a student holds an active status in the system.
* **`fn_get_active_enrollments(p_student_id)`**: Calculates the current count of active course registrations for a student.
* **`fn_can_enroll(p_student_id, p_course_id)`**: Comprehensive eligibility engine evaluating institutional rules **R1 through R4** (Active status verification, duplicate registration checks, course capacity limits, and prerequisite/GPA requirements).
* **`fn_letter_grade(p_score)`**: Maps numerical percentage scores to standard letter grades (**R6**).
* **`fn_student_average(p_student_id)`**: Computes the cumulative average score across a student's graded coursework.

### 2. Phase 2.1: Autonomous Audit Logging (`pr_log_action`)
* **`pr_log_action`**: Inserts structured audit trail records into the `REGISTRAR_LOG` table using `REGISTRAR_LOG_SEQ` (**R8**). 
* **Parameter Design**: Features explicit standard types (`VARCHAR2`, `NUMBER`) with default `NULL` values for `p_course_id` and `p_details` to maximize flexibility and prevent anchor-resolution errors across schema instances.
* **Autonomous Execution**: Uses `PRAGMA AUTONOMOUS_TRANSACTION` to ensure log entries are committed independently from the parent transaction.

---

## Challenges Faced & Lessons Learned

### 1. Autonomous Transaction Isolation (`PRAGMA AUTONOMOUS_TRANSACTION`)
* **Challenge:** In standard PL/SQL execution, if a parent transaction encounters an error and triggers a rollback, all associated changes—including attempted audit logs of rejected actions—are normally erased. This violates auditing compliance requirements (**R8**).
* **Lesson Learned:** Implementing `PRAGMA AUTONOMOUS_TRANSACTION` inside `pr_log_action` successfully isolated log DML statements into their own separate transaction context. This guarantees that audit events, rejections, and system errors are permanently recorded and committed even when outer business transactions fail and roll back.

### 2. Schema Dependency and Compilation Errors (`ORA-00942`)
* **Challenge:** Early compilation attempts utilizing `%TYPE` anchors (e.g., `registrar_log.action%TYPE`) threw table-not-exist errors (`ORA-00942`) when database objects were uncommitted or initialized across separate connection tabs.
* **Lesson Learned:** Explicitly defining parameters using standard primitive data types (`VARCHAR2`, `NUMBER`) for the logging procedure decoupled compilation from table existence checks, enabling smooth iterative development and testing while preserving rigorous column constraints via table definitions.

---

## Execution Instructions
1. Run **Phase 0** (`01_setup_and_baseline.sql`) to initialize baseline tables and sequences (`REGISTRAR_LOG`, `REGISTRAR_LOG_SEQ`, etc.).
2. Compile **Phase 1** helper functions (`02_functions.sql`).
3. Compile **Phase 2.1** procedure (`pr_log_action`) in SQL Developer.

#2.2. pr_round_score

# AUCA Registrar Module — Score Rounding Component (Rule R5)
**Student Name:** Isano Manyovu Prince Julien  
**Student ID:** 29762  
**Branch:** `29762_isano_manyovu_assignment4`  
**Local Repository Path:** `C:\Users\ISANO\PLSQL_2026_2027_1_E\Assignment4`

---

## Overview
This documentation covers the implementation and testing of **`pr_round_score`**, a core PL/SQL utility procedure designed to enforce institutional score rounding standards (**Rule R5**). The procedure processes raw numeric scores passed by reference and normalizes them to the nearest standard interval.

---

## Implemented Components

### 1. Score Rounding Procedure (`pr_round_score`)
* **Signature:** `PROCEDURE pr_round_score (p_score IN OUT NUMBER)`
* **Purpose:** Takes a raw input score by reference (`IN OUT`), multiplies it by 2, applies standard mathematical rounding to the nearest integer, and divides by 2 to align grades to the nearest 0.5 increment.
* **Rule Compliance:** Satisfies institutional grading accuracy and normalization requirements (**R5**).

### 2. Anonymous Test Block
* **Execution Harness:** Validates procedure behavior by passing a sample raw score (`87.3`), executing the rounding transformation, and printing the normalized output (`87.5`) via `DBMS_OUTPUT`.

---

## Challenges Faced & Lessons Learned

### 1. Pass-by-Reference Parameter Handling (`IN OUT`)
* **Challenge:** Designing functions or procedures that modify input variables directly requires careful management of data states to prevent unintended side effects or null pointer anomalies when processing unassigned grades.
* **Lesson Learned:** Utilizing the `IN OUT` parameter mode allows efficient, in-place variable mutation without requiring explicit return assignment statements, streamlining utility code execution across batch grading scripts.

### 2. Precision Mapping for Fractional Increments
* **Challenge:** Standard SQL `ROUND()` functions round to the nearest whole integer by default, which does not inherently support half-point grading steps (such as 0.5 increments).
* **Lesson Learned:** Multiplying the target decimal value by a factor of 2 (`p_score * 2`), rounding to the nearest whole number, and dividing back by 2 provides a clean, mathematically sound technique for forcing decimal rounding to custom fractional intervals without relying on complex conditional branching.

---

## Execution Instructions
1. Open your SQL Developer worksheet connected to your student schema (`29762`).
2. Run the `pr_round_score` procedure compilation block.
3. Execute the anonymous block test harness with `SET SERVEROUTPUT ON;` enabled to verify correct score rounding behavior.

#2.3 -- PROCEDURE: pr_enroll_student (2.3)

# AUCA Registrar Module — Phase 2.3 (`pr_enroll_student`)
**Student Name:** Isano Manyovu Prince Julien  
**Student ID:** 29762  
**Branch:** `29762_isano_manyovu_assignment4`  
**Local Repository Path:** `C:\Users\ISANO\PLSQL_2026_2027_1_E\Assignment4`
Challenges Faced & Lessons Learned
Dynamic Descriptive Messaging via OUT Parameters

Challenge: Constructing user-friendly success strings ('Enrolled: [student name] in [course code]') required resolving foreign key IDs into human-readable text without causing unhandled NO_DATA_FOUND exceptions during rejections.

Lesson Learned: Scoping name and course code lookups strictly inside the success validation block (IF v_validation_result = 'OK') ensures entity queries run only when eligibility passes, keeping error pathways clean and predictable.

Challenges Faced & Lessons Learned
Dynamic Descriptive Messaging via OUT Parameters

Challenge: Constructing user-friendly success strings ('Enrolled: [student name] in [course code]') required resolving foreign key IDs into human-readable text without causing unhandled NO_DATA_FOUND exceptions during rejections.

Lesson Learned: Scoping name and course code lookups strictly inside the success validation block (IF v_validation_result = 'OK') ensures entity queries run only when eligibility passes, keeping error pathways clean and predictable.

# AUCA Registrar Module — Phase 2.4 (`pr_record_score`)
**Student Name:** Isano Manyovu Prince Julien  
**Student ID:** 29762  
**Branch:** `29762_isano_manyovu_assignment4`  
**Local Repository Path:** `C:\Users\ISANO\PLSQL_2026_2027_1_E\Assignment4`

---

## Overview
Phase 2.4 (`pr_record_score`) validates raw input scores within acceptable boundaries, checks enrollment existence, normalizes scores using `pr_round_score`, derives letter grades using `fn_letter_grade`, executes table updates, records structured audit trails via `pr_log_action`, and returns formatted status messages.

---

## Challenges Faced & Lessons Learned

1. **Handling Non-Existent Foreign Keys and Missing Records Gracefully**
   * *Challenge:* Attempting to update or query a non-existent `enrollment_id` could result in unhandled exceptions or silent failures that bypassed institutional audit logging.
   * *Lesson Learned:* Combining explicit pre-update entity checks with `NO_DATA_FOUND` exception handling, alongside a secondary runtime check using `SQL%ROWCOUNT`, ensures that missing enrollment IDs are reliably caught, rejected, and permanently logged before data anomalies can occur.

2. **Capturing Granular Audit Trail Metrics**
   * *Challenge:* Meeting institutional compliance requirements to track historic score modifications alongside newly submitted grades required maintaining variable states for both previous and updated values.
   * *Lesson Learned:* Utilizing local staging variables to capture prior database states before executing the update statement allows rich detail strings to be passed into `pr_log_action`, providing clear transparency for administrative tracking.

   2.5
   # AUCA Registrar Module — Phase 2.5 (`pr_recalculate_gpa`)
**Student Name:** Isano Manyovu Prince Julien  
**Student ID:** 29762  
**Branch:** `29762_isano_manyovu_assignment4`  
**Local Repository Path:** `C:\Users\ISANO\PLSQL_2026_2027_1_E\Assignment4`

---

## Overview
Phase 2.5 (`pr_recalculate_gpa`) calculates student GPA updates based on institutional rule **R7** using the helper function `fn_student_average`. It handles students with un-graded courses safely, evaluates numeric differences to detect structural changes, updates the `STUDENTS` table, and logs audit events via `pr_log_action`.

---

## Challenges Faced & Lessons Learned

1. **Handling Students with No Graded Coursework (Null Averages)**
   * *Challenge:* Attempting mathematical scaling or scale conversions on a `NULL` average score results in calculation propagation errors or unexpected runtime anomalies.
   * *Lesson Learned:* Implementing an explicit guard clause (`IF v_avg_score IS NULL THEN`) ensures that students with no recorded grades safely return their existing GPA values without triggering redundant table writes or errors.

2. **Conditional Value Changes and Audit Trail Noise Reduction**
   * *Challenge:* Executing table updates and audit logs every time a recalculation script runs—even when the calculated GPA score remains completely identical—creates unnecessary database write overhead and clutters institutional logs.
   * *Lesson Learned:* Incorporating a rigorous comparison guard (`IF NVL(p_old_gpa, -1) <> NVL(p_new_gpa, -1)`) ensures that database updates and `'GPA_UPDATE'` audit events occur strictly when actual score modifications take place, optimizing performance and keeping audit trails precise.


   # AUCA Database Engineering Assignment 4 - Phase 3 Documentation
**Student Name:** Isano Manyovu Prince Julien  
**Student ID:** 29762  
**Course:** INSY 8311 – Database Development with PL/SQL  
**Database Environment:** Oracle Database 21c Express Edition (XE) & Oracle SQL Developer  

---

## Overview of Phase 3: Batch Processing and Reports with Cursors
Phase 3 focuses on advanced PL/SQL cursor management, batch processing algorithms, and hierarchical reporting structures. It builds directly upon the foundational functions (Phase 1) and transactional procedures (Phase 2) to handle multi-row record sets and aggregated business reporting.

---

## 3.1 Batch GPA Recalculation (`pr_recalculate_all_gpas`)

### Description
`pr_recalculate_all_gpas` is a batch processing procedure designed to evaluate all active students in the institution, filter them based on a minimum graded course threshold (`p_min_graded`), and update their cumulative GPAs using the Phase 2.5 procedure (`pr_recalculate_gpa`). It tracks and reports how many student GPAs were actually modified versus those that remained unchanged.

### Parameters
* `p_min_graded` (IN NUMBER, Default = `1`): The minimum number of graded enrollments required for a student to be processed.
* `p_changed` (OUT NUMBER): Count of student records whose GPA value changed after recalculation.
* `p_unchanged` (OUT NUMBER): Count of student records whose GPA value remained identical.

### Implementation Summary
* Utilizes an implicit cursor FOR loop over all records in the `students` table where `UPPER(status) = 'ACTIVE'`.
* Performs a conditional check (`COUNT(*)`) on the `enrollments` table for non-null scores to enforce the `p_min_graded` threshold.
* Leverages `NVL(v_old_gpa, -1) <> NVL(v_new_gpa, -1)` to reliably detect numerical discrepancies and increment change counters.

### Test Executions
1. **Default Parameter (Threshold = 1):**
   ```sql
   SET SERVEROUTPUT ON;
   DECLARE
       v_chg  NUMBER;
       v_unch NUMBER;
   BEGIN
       pr_recalculate_all_gpas(p_changed => v_chg, p_unchanged => v_unch);
   END;
   /

Challenge: Directly calling a procedure with OUT parameters using a simple EXEC command does not capture or display the returned counts without declaring bind or local variables.

lesson learnt: Threshold Filtering: Learned how to enforce dynamic business rules (p_min_graded) inside cursor loops using auxiliary conditional aggregate checks (COUNT(*)) before triggering intensive recalculation logic.

# AUCA Database Engineering Assignment 4 - Phase 3.2 Documentation
**Student Name:** Isano Manyovu Prince Julien  
**Student ID:** 29762  
**Course:** INSY 8311 – Database Development with PL/SQL  
**Database Environment:** Oracle Database 21c Express Edition (XE) & Oracle SQL Developer  

---

## Phase 3.2: Department Course Report (`pr_course_report`)

### Description
`pr_course_report` is an advanced reporting procedure that generates a hierarchical academic report grouped by academic departments. It retrieves course details, computes remaining classroom capacity, aggregates enrollment metrics and average scores, calculates detailed letter-grade distributions (`A`, `B`, `C`, `D`, `F`) using conditional logic, and concludes with aggregated department-level summary totals.

### Parameter
* `p_department` (IN VARCHAR2, Default = `NULL`): Filters the report by a specific department name. Passing `NULL` processes all departments across the university.

---

### Architectural Rationale: Why Procedures vs. Functions?

In developing Phase 3.2, components were strictly divided between **Functions** and **Procedures** based on their core functional responsibilities:

1. **Why `fn_seats_left` and `fn_letter_grade` were written as Functions:**
   * **Return Requirement:** Functions are designed to compute and return a single scalar value (`RETURN NUMBER` or `RETURN VARCHAR2`). 
   * **Reusability & Context:** `fn_seats_left` encapsulates business logic for capacity calculations and can be embedded directly into SQL queries or procedural loops. `fn_letter_grade` cleanly maps numerical scores to categorical letters. Neither function performs DML or transaction control (`COMMIT`/`ROLLBACK`), keeping them pure, side-effect-free, and reusable across multiple modules.

2. **Why `pr_course_report` was written as a Procedure:**
   * **Side Effects & Output Streaming:** Reporting procedures execute complex procedural workflows, manage multiple dependent cursor lifetimes (`OPEN`, `FETCH`, `CLOSE`), stream formatted reports via `DBMS_OUTPUT.PUT_LINE`, and handle exception logging (`pr_log_action`). Because procedures do not need to return a single scalar value to an expression, they are ideal for multi-step execution scripts and batch reporting.

---

### Test Executions
1. **Positional Notation for Computer Science:**
   ```sql
   SET SERVEROUTPUT ON;
   EXEC pr_course_report('Computer Science');

   Challenge: Managing data dependency between the outer course cursor and the inner parameterized enrollment cursor required careful variable scoping to avoid stale data accumulation across iterations.

   Challenge: Mixing anonymous test blocks (DECLARE ... BEGIN) inside procedure definition files led to SQL Developer parsing errors (Unknown Command).

   Lesson learnt: 1. Parameterized Cursors: Mastered passing course IDs dynamically into inner cursors to handle master-detail (one-to-many) relationships efficiently without unnecessary querying overhead.
   
   2. Aggregations with CASE: Gained proficiency in utilizing conditional CASE statements inside inner cursor loops to compute frequency distributions dynamically.

   3. Modular Code Design: Appreciated the clean separation of concerns achieved by utilizing Phase 1 helper functions (fn_seats_left, fn_letter_grade) inside complex reporting procedures.


   # AUCA Registrar Module — Phase 4: Integration Testing & Verification
**Student Name:** Isano Manyovu Prince Julien  
**Student ID:** 29762  
**Course:** INSY 8311 – Database Development with PL/SQL  

---

## Overview
Phase 4 represents the culmination of the AUCA Registrar Module (`05_registration_day_test.sql`), simulating a high-activity registration day. This integration script executes concurrent test scenarios (T1 through T15) spanning automated enrollment validations, score recordings, GPA recalculations, departmental reporting, and audit log verifications within a single managed transaction concluded by a rollback[cite: 3].

---

## 🚀 Challenges Faced During Phase 4

1. **Parameter Mismatches in Procedure Calls**
   * **Issue:** Initially, when invoking `pr_enroll_student` and `pr_record_score` inside the cursor loops and standalone test blocks, compilation errors occurred because the procedure signatures required an `OUT` parameter (`p_message`) which was omitted or misaligned in the call statements.
   * **Resolution:** Adjusted all procedure invocation blocks to explicitly capture return messages using local variables (e.g., `p_message => v_msg`), ensuring seamless data flow between orchestration blocks and feedback messages.

2. **Schema Column Name Discrepancies Across Phases**
   * **Issue:** During Step 6 verification queries against the audit trail (`registrar_log`), code referenced `log_date`, which resulted in invalid identifier exceptions.
   * **Resolution:** Cross-referenced the original Phase 0 table creation scripts and corrected the column name to match the schema definition (`logged_at`).

3. **Dynamic Enrollment ID Resolution**
   * **Issue:** Hardcoding enrollment IDs for score recording (Test T8) proved fragile when database states changed or baseline data was reset.
   * **Resolution:** Implemented dynamic subqueries to look up the exact `enrollment_id` at runtime based on composite foreign keys (`student_id` and `course_id`), ensuring robustness across repeated test executions.

---

## 💡 Lessons Learned

1. **The Power of Transactional Control & Rollbacks**
   * Utilizing `COMMIT` strictly for baseline test setup modifications (such as suspending student `1049` or adjusting course capacities) combined with a final workspace-wide `ROLLBACK` guarantees database idempotency. Being able to run `05_registration_day_test.sql` repeatedly with identical output states is critical for reliable integration testing.

2. **Comprehensive Audit Logging Architecture**
   * Integrating transaction-bound logging (`pr_log_action`) across all validation branches (`ENROLL`, `ENROLL_REJECTED`, `SCORE`, `SCORE_REJECTED`, `GPA_UPDATE`) proved indispensable. Being able to summarize audit actions by category in Step 6 verified that business rule rejections were logged just as thoroughly as successful database mutations.

3. **Defensive Exception Handling in Batch Loops**
   * Wrapping individual loop iterations inside inner `BEGIN...EXCEPTION...END` blocks prevents a single bad record or expected business rejection from halting the entire batch queue, ensuring all test conditions (T1 through T7) evaluate completely.


   # AUCA Registrar Module — Complete Project Documentation
**Student Name:** Isano Manyovu Prince Julien  
**Student ID:** 29762  
**Course:** INSY 8311 – Database Development with PL/SQL  
**Database Environment:** Oracle Database 21c XE (Service Name: `XEPDB1`)  

---

## Project Overview
The **AUCA Registrar Module** is a robust database engineering project designed to automate student course enrollment, grade recording, GPA calculations, and administrative reporting. Built entirely using Oracle PL/SQL, the system strictly enforces academic business rules, maintains comprehensive audit trails, and handles high-volume registration scenarios safely and efficiently.

---

## 📁 Repository Structure & Execution Order

To set up and run the module from scratch, execute the script files in the following numerical order:

1. **`01_setup_and_baseline.sql`**
   * **Purpose:** Sets up core tables (`students`, `courses`, `enrollments`, `registrar_log`), sequences (`registrar_log_seq`), constraints, and populates baseline seed data.
   * **Phase:** Phase 0 (Baseline Setup & Initial SQL Queries).

2. **`02_functions.sql`**
   * **Purpose:** Implements required helper functions:
     * `fn_letter_grade`: Maps numeric percentages to letter grades (Rule R6).
     * `fn_student_name`: Retrieves full student names.
     * `fn_seats_left`: Computes remaining capacity for courses (Rule R3).
     * `fn_student_average`: Calculates student cumulative average scores.
     * `fn_can_enroll`: Validates comprehensive enrollment eligibility against rules R1 through R4 (`STUDENT NOT FOUND`, `STUDENT NOT ACTIVE`, `COURSE NOT FOUND`, `ALREADY ENROLLED`, `COURSE FULL`, `GPA TOO LOW`).

3. **`03_procedures.sql`**
   * **Purpose:** Implements core transactional and logging procedures:
     * `pr_log_action`: Records structured audit logs in `registrar_log` (Rule R8).
     * `pr_round_score`: Rounds exam scores to the nearest 0.5 (Rule R5).
     * `pr_enroll_student`: Orchestrates validation, insertion, and logging for student enrollments.
     * `pr_record_score`: Validates score ranges [0-100], rounds scores, calculates letter grades, and records completion status.
     * `pr_recalculate_gpa`: Converts average scores to 4.0 scale GPAs and updates student records (Rule R7).

4. **`04_batch_and_reports.sql`**
   * **Purpose:** Implements advanced batch operations and cursor reporting:
     * `pr_recalculate_all_gpas`: Batch processes active students meeting minimum graded thresholds using cursor loops.
     * `pr_course_report`: Generates departmental course reports utilizing an explicit outer cursor (`OPEN`, `FETCH`, `CLOSE`) and an inner parameterized cursor with `CASE`-based grade distribution tracking.

5. **`05_registration_day_test.sql`**
   * **Purpose:** Simulates a busy registration day integration test suite (Tests T1 through T15). Manages test setup conditions, executes batched enrollment and scoring tests, validates audit logs, verifies object validity via `USER_OBJECTS`, and concludes with a clean workspace rollback (`ROLLBACK`).

---

## ⚙️ Key Business Rules Enforced
* **R1 & R2 (Enrollment Integrity):** Validates that students are active and not duplicate-enrolled in the same course.
* **R3 (Capacity Management):** Enforces course maximum student limits utilizing live seat calculations.
* **R4 (Advanced Prerequisites):** Restricts 500-level courses to students with a cumulative GPA $\ge 3.0$.
* **R5 & R6 (Grading Controls):** Validates score boundaries and maps scores to standard letter grades.
* **R7 (GPA Scale):** Standardizes GPA calculations based on percentage averages.
* **R8 & R9 (Audit & Transaction Safety):** Comprehensive logging for all successful and rejected actions without violating transaction boundaries.