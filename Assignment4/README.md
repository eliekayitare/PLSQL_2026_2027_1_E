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

### `fn_can_enroll` returns `VARCHAR2`, not `BOOLEAN`

The function returns `'OK'` or a rejection reason: `'STUDENT NOT FOUND'`, `'COURSE NOT FOUND'`, `'STUDENT NOT ACTIVE'`, `'ALREADY ENROLLED'`, `'COURSE FULL'` or `'GPA TOO LOW'`.

1. **SQL compatibility:** a PL/SQL `BOOLEAN` cannot be used in a SQL `SELECT`, but a `VARCHAR2` can.
2. **Descriptive feedback:** the reason is passed to `pr_enroll_student` and written to the audit log, so every rejection is explained.

### Central logging through `pr_log_action`

Every enrolment, score and GPA change, and every rejection, goes through one logging procedure. This keeps the audit format consistent and separate from the business logic.

## 4. Problems Encountered

- **Rollback integrity:** the Phase 4 test changes data (suspending a student, reducing course capacity), so a savepoint and final `ROLLBACK TO` were needed to leave the 75-row enrollment data unchanged.
- **Finding enrollment IDs:** the test looks up the enrollment ID for student 1010 / course 103 with a query inside an exception block instead of assuming it exists.

## 5. Insights Gained

- **Modular design:** standalone functions (GPA, seats left) made the larger procedures shorter and easier to read.
- **Defensive programming:** handling `NO_DATA_FOUND` stops invalid student or course IDs from crashing a run.
- **Audit traceability:** the `CHECK` constraint on log actions keeps the log clean and made debugging easier.
