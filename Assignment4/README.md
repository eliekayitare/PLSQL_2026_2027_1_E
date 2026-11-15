# Assignment 4: Registrar PL/SQL Module

**Prepared by:** Hirwa Joshua
**Student ID:** 28324
**Course:** INSY 8311 – Database Development with PL/SQL

## 1. Project Structure

| File                           | Phase | Description                                                                                                                                           |
| ------------------------------ | ----- | ----------------------------------------------------------------------------------------------------------------------------------------------------- |
| `01_setup_and_baseline.sql`    | 0     | Creates the audit table `REGISTRAR_LOG` and `REGISTRAR_LOG_SEQ`, then runs baseline queries (capacity overview, GPA check, students awaiting grades). |
| `02_functions.sql`             | 1     | Helper functions: `fn_letter_grade`, `fn_student_name`, `fn_seats_left`, `fn_gpa`, `fn_can_enroll`.                                                   |
| `03_procedures.sql`            | 2     | Core procedures: `pr_log_action`, `pr_enroll_student`, `pr_record_score`, `pr_recalculate_gpa`.                                                       |
| `04_batch_and_reports.sql`     | 3     | Batch GPA recalculation (`pr_recalculate_all_gpas`) and the course report (`pr_course_report`), with test blocks.                                     |
| `05_registration_day_test.sql` | 4     | Integration test simulating a registration day in one transaction, ending with `ROLLBACK TO` a savepoint so no data changes persist.                  |

## 2. How to Run

**Environment:** Oracle Database (21.3.0.0.0), run in [SQL Developer / SQL*Plus].

**Assumes** these already exist: tables `STUDENTS`, `COURSES`, `ENROLLMENTS` and sequence `ENROLLMENT_SEQ`.

Run the files in this order: `01` → `02` → `03` → `04` → `05`.
Each file depends only on the ones before it. `01` can be re-run safely because it drops its own objects first.

## 3. Design Decisions

Why fn_can_enroll returns VARCHAR2 and not BOOLEAN. A BOOLEAN can only say yes or no, but when a student is refused I want to know why (COURSE FULL, GPA TOO LOW, …), so I can show it in the message and save it in the log. Also, BOOLEAN only exists in PL/SQL. SQL in my Oracle version has no BOOLEAN type, so if fn_can_enroll returned BOOLEAN, a statement like SELECT fn_can_enroll(1010, 103) FROM dual would fail with PLS-00382 (expression is of wrong type). With VARCHAR2 I could use it directly in my Phase 1 SELECT. No COMMIT or ROLLBACK inside my objects (R9). The program that calls them decides. This is what made the Registration Day test possible: everything happens in one transaction and one ROLLBACK at the end undoes all of it. %TYPE everywhere. Parameters and variables that hold column values use %TYPE, so if a column size changes my code follows the table. Checking 500-level courses (R4). I used SUBSTR(REGEXP_SUBSTR(course_code, '[0-9]+'), 1, 1) = '5' to get the first digit of the number in the code, so it works for CS501 or any other prefix. Rounding to 0.5 (R5). ROUND(score \* 2) / 2 gives 87.3 → 87.5 and 91.2 → 91. Detecting a missing enrollment. In pr_record_score I read the old score first (for the log) and then use SQL%ROWCOUNT after the UPDATE. If it is 0, the enrollment does not exist. Counting only this run's log rows. Before the test I save the highest log_id. Sequences are not rolled back, so after ROLLBACK no row can be above that number, which is how I prove there are no test rows left.

## 4. Problems Encountered

- **Rollback integrity:** the Phase 4 test changes data (suspending a student, reducing course capacity), so a savepoint and final `ROLLBACK TO` were needed to leave the 75-row enrollment data unchanged.
- **Finding enrollment IDs:** the test looks up the enrollment ID for student 1010 / course 103 with a query inside an exception block instead of assuming it exists.

## 5. Insights Gained

- **Modular design:** standalone functions (GPA, seats left) made the larger procedures shorter and easier to read.
- **Defensive programming:** handling `NO_DATA_FOUND` stops invalid student or course IDs from crashing a run.
- **Audit traceability:** the `CHECK` constraint on log actions keeps the log clean and made debugging easier.
- **overall:** I understood the difference between IN, OUT and IN OUT parameters much better by using all three: OUT for messages and old/new GPA, IN OUT for the rounded score. DEFAULT values and named notation made calls like pr_recalculate_all_gpas(p_min_graded => 3, …) easy to read. I also saw how useful it is to put each rule in one function and reuse it, and how cursors with parameters are a natural way to build a master–detail report.

# challenges

The biggest challenge was making the tests repeatable. My Phase 2 and Phase 3 tests change data, so I had to end them with ROLLBACK, otherwise Phase 4 would start from different GPAs. Counting only the log rows from one run was also tricky because the sequence keeps going up after a ROLLBACK. In the report, printing the department totals when running for all departments took some thought, because I had to detect when the department changes while fetching. Finally, I had to understand why two of my test results were different from the expected ones, and I found the reason was my lab data (70 enrollments instead of 75), not the code.
