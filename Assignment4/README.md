
## Assignment 4: The AUCA Registrar Module

**Student Name:** [Muhirwa Cyusa Brillant]  
**Student ID:** [29609]  
**Branch Name:** `29609_muhirwa_cyusa_brillant_assignment4`

---
## Project overview

This project implements a small registrar module for the African
University of Central Africa (AUCA) using Oracle PL/SQL. It includes
enrollment validation, score recording, GPA calculation, course
reporting, audit logging, and a registration-day test.

## . Module Organization

The Registrar Module replaces manual `INSERT` and `UPDATE` operations on student and course tables with validated stored functions and procedures. The project is organized into five sequential scripts:

1. **`01_setup_and_baseline.sql` (Phase 0):** Creates the `REGISTRAR_LOG` audit table (with a `CHECK` constraint enforcing valid action types) and `REGISTRAR_LOG_SEQ`, and runs three baseline SQL queries to capture initial course capacities, GPA discrepancies, and ungraded enrollments.
2. **`02_functions.sql` (Phase 1):** Defines five read-only helper functions (`fn_letter_grade`, `fn_student_name`, `fn_seats_left`, `fn_student_average`, and `fn_can_enroll`) that enforce validation rules (R1–R4, R6, R7) and can be invoked directly inside SQL `SELECT` statements.
3. **`03_procedures.sql` (Phase 2):** Implements five core transactional procedures (`pr_log_action`, `pr_round_score`, `pr_enroll_student`, `pr_record_score`, and `pr_recalculate_gpa`) that handle enrollment processing, 0.5-increment score rounding (R5), GPA updates (R7), and audit logging (R8) without issuing `COMMIT` or `ROLLBACK` (R9).
4. **`04_batch_and_reports.sql` (Phase 3):** Implements cursor-based batch processing (`pr_recalculate_all_gpas`) and nested-cursor department reporting (`pr_course_report`) demonstrating positional, named, and default parameter notation.
5. **`05_registration_day_test.sql` (Phase 4):** Executes an end-to-end "Registration Day" integration test covering valid/invalid enrollments, score entry, GPA recalculation, reporting, and log verification inside a single transaction terminated by `ROLLBACK`.

---

## Requirements

-   Oracle Database with PL/SQL support..

The scripts use these tables: `STUDENTS`, `COURSES`, `ENROLLMENTS`,
`EMPLOYEES`, `DEPARTMENTS`, and `REGISTRAR_LOG`.



## 2. Key Design Decisions

### Why `fn_can_enroll` Returns `VARCHAR2` Instead of `BOOLEAN`
In Oracle PL/SQL, `BOOLEAN` is a PL/SQL-only data type and is not a native SQL data type (prior to Oracle 23ai). Returning `VARCHAR2` provides two major advantages:
* **SQL Compatibility:** `fn_can_enroll` can be called directly inside SQL `SELECT`, `WHERE`, and `CASE` clauses (as demonstrated in the Phase 1 verification query). If a `BOOLEAN` function is called inside a SQL `SELECT` statement, Oracle raises an `ORA-06552: PL/SQL: Statement ignored` / `PLS-00382: expression is of wrong type` error because the SQL engine cannot implicitly convert PL/SQL `BOOLEAN` values.
* **Actionable Diagnostics:** Returning specific strings (`'OK'`, `'STUDENT NOT ACTIVE'`, `'COURSE FULL'`, `'GPA TOO LOW'`, etc.) allows `pr_enroll_student` to immediately report the exact reason for rejection to the caller and record it in `REGISTRAR_LOG` without needing extra lookup logic.

---

## 3. Baseline vs. Batch GPA Comparison (Phase 0 vs. Phase 3)
- `p_min_graded IN NUMBER DEFAULT 1`: Specifies the minimum number of graded courses required. The default is 1.
- `p_changed OUT NUMBER`: Returns the number of students whose GPAs changed.
- `p_unchanged OUT NUMBER`: Returns the number of students whose GPAs remained unchanged.

### Business Rules
1. Only active students are considered.
2. Only students with at least `p_min_graded` graded courses are processed.
3. The procedure calls `pr_recalculate_gpa` for each eligible student.
4. The procedure counts changed and unchanged GPAs separately.
5. The procedure does not issue an explicit `COMMIT` or `ROLLBACK`.

### Testing
The procedure was tested twice:

**Test 1: Default Parameter**

The procedure was called without specifying `p_min_graded`, so the default value of 1 was used. It processed active students with at least one graded course.

- GPAs changed: **[0]**
- GPAs unchanged: **[47]**

**Test 2: Named Notation (`p_min_graded => 3`)**

The procedure was called with named notation, setting the minimum number of graded courses to 3. It processed active students with at least three graded courses.

- GPAs changed: **[0]**
- GPAs unchanged: **[5]**

 The comparison helps verify whether recalculated GPAs agree with the expected GPA values and whether any GPAs changed during recalculation.

The two tests use different eligibility thresholds, so their counts may differ. The actual output from the database is used to complete this comparison.

### Conclusion
The procedure demonstrates cursor-based processing, parameter defaults, named notation, `IN` and `OUT` parameters, conditional logic, and GPA change tracking. It processes only eligible active students and follows the assignment's transaction requirements by avoiding explicit `COMMIT` and `ROLLBACK` statements.


## 4. Lessons Learned & Challenges Faced


* **Challenge 1 – Schema & Sequence Alignment:** [e.g., Verifying the exact column names in `COURSES` (`department_id` vs. department name) and confirming the baseline row count in `ENROLLMENTS` before running the Phase 4 `ROLLBACK` verification.]
* **Challenge 2 – Parameter Modes & Rounding:** [e.g., Using `IN OUT` in `pr_round_score` required passing a mutable PL/SQL variable rather than a literal or `IN` parameter directly, reinforcing how `IN`, `OUT`, and `IN OUT` modes behave in memory.]
* **Lesson Learned – Modular PL/SQL Architecture:** Breaking validation rules into standalone deterministic functions (`fn_seats_left`, `fn_letter_grade`, `fn_can_enroll`) made the core procedures much shorter, easier to debug, and directly testable from SQL queries.