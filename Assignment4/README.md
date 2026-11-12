# Assignment 4: The AUCA Registrar Module

**Author:** Shema Cedric  
**Student ID:** 29545  
**Institution:** Adventist University of Central Africa (AUCA)  
**Branch:** `29545_shema_cedric_assignment4`  

---

## 1. Module Structure
This repository has been designed in a sequence of phases within the `Assignment4/` folder in order to ensure modularity and correct order of execution:
* **`01_setup_and_baseline.sql` (Phase 0):** Baseline setup of the database schema, including creation of tables (`students`, `courses`, `enrollments`, `registrar_log`), constraints, sequences, and seeding.
* **`02_functions.sql` (Phase 1):** Implementation of helper functions (`fn_letter_grade`, `fn_student_name`, `fn_can_enroll`, `fn_seats_left`, `fn_student_average`).
* **`03_procedures.sql` (Phase 2):** Implementation of main transaction procedures (`pr_log_action`, `pr_round_score`, `pr_enroll_student`, `pr_record_score`, `pr_recalculate_gpa`).
* **`04_batch_and_reports.sql` (Phase 3):** Implementation of batch processing procedures (`pr_recalculate_all_gpas`) and full formatting report procedures (`pr_course_report`).
* **`05_registration_day_test.sql` (Phase 4):** Integration test script simulating registration day environment, handling exceptions and rollbacks.

## 2. Design Choices
* **Returning `VARCHAR2` Rather Than `BOOLEAN` from Functions:**  
  In contrast to native PL/SQL `BOOLEAN` data type, Oracle PL/SQL functions (i.e. `fn_can_enroll`) return `VARCHAR2` (i.e., `'Y'`/`'N'` or status messages) to be compatible with using these functions in SQL query context (e.g., `SELECT fn_can_enroll(...) FROM dual`). Such approach guarantees smooth integration into both PL/SQL code and plain SQL queries.
* **Separate Logging and Exception Handling Functionality:**  
  A separate logging table (`registrar_log`) along with a logging procedure (`pr_log_action`) has been designed to log transaction state changes, warnings and failed validation scenarios without crashing a running batch process.
* **Docstring Requirements:**  
  All PL/SQL blocks use a common documentation header template including Purpose, Params, Returns, Rules (R1–R9) and Author sections.

---

## 3. Problems Overcome
* **Constraints Synchronization:** The cascading constraint checking regarding course capacity (`max_students`), number of enrolled students, and student status changes was an issue when implementing transaction processing of the registration validation process.
* **Exact GPA Calculation:** Calculating accurate weighted average scores with custom rounding function (`pr_round_score`) and graceful handling of zero courses case.

---

## 4. Lessons Learned
* Being able to use scripts in a multi-phase approach helps to avoid invalid object states during compilation due to correct ordering of the scripts (tables, functions, procedures, and reports).
* Using explicit cursors and loop processing helps to increase performance when creating reports on performance of courses per departments.