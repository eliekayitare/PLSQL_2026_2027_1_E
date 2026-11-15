

# PL/SQL Assignment 4: The AUCA Registrar Module

**Student Name:** RWANGABWOBA IGIRANEZA MARIE PAUL  
**Student ID:** 28210  
**Branch:** 28210_rwangabwoba_igiraneza_assignment4

## Steps to Run the Project
1. Open Oracle SQL Developer and connect to the XEPDB1 database as the `lecturer` user.
2. Open the files in the exact numbered order (from 01 to 05).
3. For each file, highlight the entire block and press **F5** (Run Script) or click the "Run Script" notepad icon to compile and execute.
4. Check the "Script Output" tab at the bottom to see the `DBMS_OUTPUT` results.
5. Note: The Phase 4 script ends with a `ROLLBACK`, so you can run it multiple times and get the exact same results without permanently changing the database.

## How the Module is Organised
The project is broken down into 5 separate SQL scripts to keep the code clean and organized:
*   **`01_setup_and_baseline.sql`**: Creates the `REGISTRAR_LOG` table, the sequence, and runs the 3 baseline queries.
*   **`02_functions.sql`**: Contains the 5 helper functions (including `fn_can_enroll`).
*   **`03_procedures.sql`**: Contains the 5 core procedures for logging, rounding, enrolling, scoring, and GPA calculation.
*   **`04_batch_and_reports.sql`**: Contains the batch GPA processing loop and the course report.
*   **`05_registration_day_test.sql`**: The final integration test that simulates a busy registration day and cleans up with a rollback.

## Design Decisions
*   **Why `fn_can_enroll` returns VARCHAR2 instead of BOOLEAN:** I designed `fn_can_enroll` to return a `VARCHAR2` (like 'OK' or 'ALREADY ENROLLED') because Oracle SQL does not support the `BOOLEAN` data type in standard `SELECT` statements. If I tried to call a function returning a `BOOLEAN` directly from a SQL query (e.g., `SELECT fn_can_enroll(...) FROM dual`), Oracle would throw an error (ORA-00902: invalid datatype). By returning a `VARCHAR2`, I can easily call the function in both SQL and PL/SQL, and I can directly display the exact rejection reason to the user.
*   **No COMMIT/ROLLBACK in procedures:** Following Rule R9, none of my functions or procedures contain `COMMIT` or `ROLLBACK`. The program that calls them (like the Phase 4 test block) is the only thing that decides whether to save or undo the work.
*   **Rounding to nearest 0.5 (R5):** In `pr_round_score`, I used the formula `ROUND(p_score * 2) / 2`. This is a clean mathematical way to round any number to the nearest 0.5 without writing long `IF` statements.

## Phase 0 vs Phase 3 Comparison
In Phase 0, my GPA check query returned **0 rows**, meaning all stored GPAs were already perfectly accurate based on the lab data. 
When I ran `pr_recalculate_all_gpas` in Phase 3, it returned **Changed: 0 | Unchanged: 0**. This aligns perfectly with the Phase 0 baseline. The procedure correctly calculated the GPAs, saw that they did not need to be updated, and logged no changes to the database. 

## Lessons Learned
*   I learned how to design functions that do not modify data, and how to reuse them inside procedures (for example, calling `fn_seats_left` inside `fn_can_enroll`, and `fn_letter_grade` inside `pr_record_score`). 
*   I learned the difference between `IN` and `OUT` parameters. Using `OUT` parameters was very helpful for sending messages (like `p_message` in `pr_enroll_student`) and old/new GPA values back to the caller.
*   I learned how to use `RAISE_APPLICATION_ERROR` restrictions by instead handling business logic (like R1-R4) using simple `IF/ELSIF` statements and returning custom text strings.

## Challenges Faced
*   **Handling missing test data in Phase 4:** When I first ran the Phase 4 integration test, every request was rejected with "STUDENT NOT FOUND" and the code crashed with an `ORA-01403: no data found` error. I realized that the student IDs used in the assignment PDF (like 1010, 1016) were not present in my specific database because my sequences started at different numbers. 
*   **The Solution:** I added a "Step 0" at the top of my Phase 4 script. This step safely inserts the required students and courses only if they don't already exist. Because the script ends with a `ROLLBACK`, this test data is wiped out at the end, leaving my database exactly as it was. This taught me how to write safe, repeatable test scripts.
*   **Managing Cursors:** In `pr_course_report`, it was a bit challenging to keep track of the inner cursor's calculations (counting A, B, C, D, F) for each course. I had to make sure to reset the counter variables back to 0 at the very start of the outer loop for each new course.