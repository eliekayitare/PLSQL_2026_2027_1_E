# Assignment 4: The AUCA Registrar Module

- **Student Name:** Izere Umwali Christa
- **Student ID:** 28285
- **Course Code & Name:** INSY 8311 - Database Development with PL/SQL
- **Date:** November 14, 2026
- **Branch Name:** `28285_izere_umwali_christa_assignment4`

---

## 1. How the Module is Organised

To keep my code clean, modular, and easy to test, I separated the registrar module into five sequential SQL scripts rather than dumping everything into one big file:

- **`01_setup_and_baseline.sql` (Phase 0):** Sets up the `REGISTRAR_LOG` audit table and its sequence (`REGISTRAR_LOG_SEQ`), along with baseline SQL queries to verify initial capacities, GPAs, and pending grades.
- **`02_functions.sql` (Phase 1):** Contains the standalone helper functions (`fn_letter_grade`, `fn_student_name`, `fn_seats_left`, `fn_student_average`, and `fn_can_enroll`) that handle calculations and eligibility checks without modifying any table data.
- **`03_procedures.sql` (Phase 2):** Contains the core transactional procedures (`pr_log_action`, `pr_round_score`, `pr_enroll_student`, `pr_record_score`, and `pr_recalculate_gpa`) that enforce business rules, update records, and log actions.
- **`04_batch_and_reports.sql` (Phase 3):** Contains batch processing and reporting procedures (`pr_recalculate_all_gpas` and `pr_course_report`) using explicit and parameterized cursors.
- **`05_registration_day_test.sql` (Phase 4):** A single integration test block that simulates a busy registration day (Tests T1 to T15) and finishes with a `ROLLBACK` so the test can be repeated cleanly.

---

## 2. Design Decisions I Made

- **Why `fn_can_enroll` returns `VARCHAR2` instead of `BOOLEAN`:** In Oracle PL/SQL, a function that returns a `BOOLEAN` cannot be called directly inside a standard SQL `SELECT` query. Returning a descriptive `VARCHAR2` (such as `'OK'`, `'ALREADY ENROLLED'`, `'COURSE FULL'`, or `'GPA TOO LOW'`) lets me test the function directly in SQL queries and also pass the exact rejection reason straight to the user and the audit log.
- **Reusing Functions and Procedures:** Instead of repeating the same logic in multiple places, I designed my procedures to call my helper functions. For example, `pr_enroll_student` calls `fn_can_enroll` and `pr_log_action`, while `pr_recalculate_all_gpas` reuses `pr_recalculate_gpa`. This keeps the code shorter and ensures rules are consistent everywhere.
- **Using `%TYPE` and `%ROWTYPE` Anchors:** I declared parameters and local variables using `%TYPE` (like `students.student_id%TYPE`) so that if table column sizes or data types change later in the database, the PL/SQL objects will adapt automatically without breaking.
- **Keeping Transaction Control Outside Subprograms:** Following Rule R9, I avoided putting `COMMIT` or `ROLLBACK` inside my functions and procedures so that the calling script controls when transactions are saved or undone—which made the Phase 4 `ROLLBACK` test work cleanly.

---

## 3. Lessons I Learned

- I was able to understand where each function, procedure, and cursor is applied and why separating read-only helper functions from data-modifying procedures makes a database module much easier to build and debug.

---

## 4. Challenges I Faced

- I had little time to very well understand each and every PL/SQL construct, cursor, and exception rule to the point that whenever I see a question I can immediately know what to use; I still have to master it.
- **SQL Developer Substitution Variable Prompts:** When running the Phase 4 test script, SQL Developer kept popping up a window asking to enter a value for `LOG` because of the `REGISTRAR_LOG` table name. I fixed this by adding `SET DEFINE OFF;` at the top of the test script.

---

### File Verification Checklist

- All 5 modular `.sql` script files (`01_setup_and_baseline.sql` through `05_registration_day_test.sql`).
- PDF report named properly (`28285_izere_umwali_christa_assignment4.pdf`) containing all code blocks, execution screenshots, and the completed T1–T15 test table.
- This `README.md` file explaining how the module is organised, my design decisions, lessons learned, and challenges.



