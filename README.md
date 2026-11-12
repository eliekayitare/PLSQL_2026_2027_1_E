

# Assignment 4: The AUCA Registrar Module - PL/SQL Procedures & Functions

## Repository & Module Structure

This project implements a robust, rule-enforcing database module for the AUCA Registrar's Office. It replaces manual table updates with standalone procedural components that validate university business rules (R1–R9) and maintain an audit log.

The module is organized inside the `Assignment4/` folder as follows:

* `01_setup_and_baseline.sql`: Creates the `REGISTRAR_LOG` audit table, sequence, and establishes initial Phase 0 SQL reporting baselines.

* `02_functions.sql`: Implements core helper functions (`fn_letter_grade`, `fn_student_name`, `fn_seats_left`, `fn_student_average`, and `fn_can_enroll`) with zero data modifications.

* `03_procedures.sql`: Implements core database procedures (`pr_log_action`, `pr_round_score`, `pr_enroll_student`, `pr_record_score`, and `pr_recalculate_gpa`).

* `04_batch_and_reports.sql`: Implements batch processing (`pr_recalculate_all_gpas`) and departmental reporting (`pr_course_report`) utilizing explicit and cursor FOR loops.

* `05_registration_day_test.sql`: Executes the comprehensive integration test suite simulating a busy registration day within a rolled-back transaction.



## Design Decisions

### Why `fn_can_enroll` returns `VARCHAR2` instead of `BOOLEAN`

In Oracle PL/SQL, `BOOLEAN` is an exclusively procedural data type. It cannot be queried, selected, or evaluated directly across SQL statements or database engine boundaries. 
* By returning a descriptive `VARCHAR2` status string (such as `'OK'`, `'COURSE FULL'`, or `'GPA TOO LOW'`), the function can be natively called within SQL SELECT statements, error message strings, logging rows, and external reporting modules. 

* If a `BOOLEAN` function were used inside a standard SQL query, it would result in a compilation error because SQL engines do not recognize PL/SQL boolean types.

### Statelessness and Rule R9 Compliance

Following Rule R9, none of the functions or procedures contain internal `COMMIT` or `ROLLBACK` statements. All transaction control boundaries are left entirely to the calling program or test environment, ensuring composability and safety during batch operations.



## Challenges Faced & Lessons Learned

* **Cartesian Product Prevention:** Handling multi-table aggregations required careful separation of inline views to prevent row duplication when computing active enrollments and course seats left.
* **Dynamic Scope and Rowcounts:** Utilizing `SQL%ROWCOUNT` in `pr_record_score` provided an efficient native mechanism to catch invalid or non-existent enrollment IDs without needing complex custom exception definitions[cite: 14].

* **Modular Code Reuse:** Reusing helper functions like `fn_seats_left` and `pr_log_action` across multiple procedures streamlined the logic and ensured consistent audit trail generation[cite: 12].



