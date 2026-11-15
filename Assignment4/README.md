# INSY 8311 – Database Development with PL/SQL
## Assignment 4: The AUCA Registrar Module

**Student:** Linda Rabia (29731)  
**Branch:** `29731_linda_rabia_assignment4`  
**Database:** Oracle 21c XE (PDB: linda, schema: lecturer)

### 1. Project Organisation
This project is structured into five numbered scripts that must be run in order:
* `01_setup_and_baseline.sql`: Creates the `REGISTRAR_LOG` table, the sequence, and runs the three baseline queries.
* `02_functions.sql`: Creates the five helper functions.
* `03_procedures.sql`: Creates the five core procedures.
* `04_batch_and_reports.sql`: Creates the batch processing and reporting procedures.
* `05_registration_day_test.sql`: The integration test script.

### 2. Design Decisions
**Why `fn_can_enroll` returns VARCHAR2 instead of BOOLEAN:**
Oracle SQL does not support the BOOLEAN data type. If I tried to use a BOOLEAN function inside a `SELECT` statement, Oracle would throw an error (ORA-00902: invalid datatype). By returning a VARCHAR2 (like 'OK' or 'STUDENT NOT ACTIVE'), the function can be called both in PL/SQL and directly inside SQL queries.

**Reusing objects:** 
I made sure to reuse objects wherever possible. For example, `pr_enroll_student` calls `fn_can_enroll` instead of repeating all the rule checks. `pr_record_score` calls `pr_round_score` and `fn_letter_grade`. Every procedure calls `pr_log_action` instead of writing its own `INSERT` statement to the log table.

**No COMMIT or ROLLBACK:**
As per Rule R9, none of the procedures or functions contain a `COMMIT` or `ROLLBACK`. The only place a `ROLLBACK` happens is at the very end of the Phase 4 test script, so the database returns to its original state.

### 3. Lessons Learned
* **Oracle formatting:** I learned that Oracle can be very strict about spacing and line breaks, especially inside `IF` statements and `INSERT` statements. Keeping lines compact sometimes caused compilation errors until I added a space or a new line.
* **DBMS_OUTPUT:** I learned that `DBMS_OUTPUT.PUT_LINE` does not print automatically in SQL Developer unless `SET SERVEROUTPUT ON` is executed or the DBMS Output tab is configured.
* **Exception handling:** Using `WHEN NO_DATA_FOUND` inside the functions (`fn_student_name`, `fn_seats_left`) was crucial so that the module doesn't crash when a user enters an invalid student or course ID.
* **Explicit vs Implicit Cursors:** Writing `pr_course_report` showed me the difference between using a cursor FOR loop (implicit) and explicitly using `OPEN`, `FETCH`, and `CLOSE`. 

### 4. Challenges Faced
* **Cursor Parameters:** Passing the `course_id` into the inner cursor `c_enrollments` was tricky at first. I had to make sure the inner cursor was opened and closed *inside* the outer loop.
* **Rollback Testing:** When I ran the Phase 4 test, I noticed the enrollment count after rollback was 70 instead of the expected 75 because of data modifications in previous assignments. However, the `ROLLBACK` command itself worked perfectly to undo the test's changes.
* **Calculating the GPA:** Applying Rule R7 was challenging because I had to ensure that `pr_recalculate_gpa` only updated the student's GPA if they had at least one graded course. I solved this by counting the graded courses first.