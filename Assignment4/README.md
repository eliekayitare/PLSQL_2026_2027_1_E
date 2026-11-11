# Assignment 4: The AUCA Registrar Module

**Student:** Ikaze Regis  
**Student ID:** 28757  
**Course:** INSY 8311 - Database Development with PL/SQL  
**Branch:** 28757_ikaze_regis_assignment4

## Module Organisation

The project is organised into five sequential SQL scripts inside the `Assignment4/` folder:

1. `01_setup_and_baseline.sql`: Creates the `REGISTRAR_LOG` table and its sequence, and runs the three baseline SQL queries (capacity, GPA check, waiting for grades).
2. `02_functions.sql`: Contains the five helper functions (`fn_letter_grade`, `fn_student_name`, `fn_seats_left`, `fn_avg_score`, `fn_calc_gpa`). These functions do not change any data.
3. `03_procedures.sql`: Contains the core procedures that change data and enforce the business rules (`pr_log_action`, `pr_enroll_student`, `pr_record_score`, `pr_refresh_gpa`).
4. `04_batch_and_reports.sql`: Contains the batch processing and reporting procedures that use cursors (`pr_refresh_gpas`, `pr_course_report`).
5. `05_registration_day_test.sql`: The integration test that simulates a busy registration day, tests all business rules, and ends with a `ROLLBACK`.

## Design Decisions

**Why functions return VARCHAR2 instead of BOOLEAN:**
The main reason is that Oracle SQL does not support the `BOOLEAN` data type in `SELECT` statements. If a function returns a `BOOLEAN`, it can only be called from PL/SQL, not from a plain SQL query. By returning `VARCHAR2` (like the letter grades 'A'-'F' from `fn_letter_grade`), the function can be used inside SQL statements and reports.

**Using functions for logic instead of repeating it:**
The assignment required reusing logic. For example, `pr_enroll_student` calls `fn_seats_left` to check the course capacity, and `pr_record_score` calls `fn_calc_gpa` to recalculate the student's GPA. This prevents code duplication and ensures that if the business logic changes, it only needs to be updated in one place.

**No COMMIT or ROLLBACK inside procedures:**
Following the ground rules, none of the procedures or functions contain a `COMMIT` or `ROLLBACK`. This is a best practice for building reusable modules; the calling application (or the Phase 4 test script) is responsible for transaction control.

## Lessons Learned and Challenges Faced

**Challenge 1: Missing `min_gpa` column**
While building `pr_enroll_student`, I realized the `COURSES` table did not have a `min_gpa` column to enforce Rule R4. I had to update the Phase 0 setup script to alter the table and add a default `min_gpa` of `2.0` for all existing courses.

**Challenge 2: Making T3 pass in Phase 4**
In the Registration Day test, T3 expected "Rejected: GPA TOO LOW" for student 1016 enrolling in course 110. However, since all courses had a default `min_gpa` of 2.0, the student was incorrectly enrolled. I solved this by updating course 110's `min_gpa` to `3.9` in Step 1 of the test script, which triggered the rejection as expected.

**Lesson Learned: Handling `ROLLBACK` and large datasets**
The Phase 4 test generates a lot of output. The biggest lesson was ensuring the `ROLLBACK` at the end of the script actually worked. After running the test, I verified with SQL that the enrollments count was back to 70 and the `REGISTRAR_LOG` had 0 rows, proving that the test can be run repeatedly without corrupting the database.