# Assignment 4 
Student: Niyonkuru Aime Theotime | ID: 20251SEN078
Course: INSY 8311 - Database Development with PL/SQL

## 1. How the module is organised
Run the scripts in this order using the lecturer's schema (XEPDB1). In SQL Developer, connect as lecturer, run SET SERVEROUTPUT ON, and then run each file using F5.

| Script | Phase | Content |
|---|---|---|
| 01_setup_and_baseline.sql | 0 | Creates the REGISTRAR_LOG table, REGISTRAR_LOG_SEQ sequence, and three basic queries |
| 02_functions.sql | 1 | Creates fn_letter_grade, fn_student_name, fn_seats_left, fn_student_average, and fn_can_enroll |
| 03_procedures.sql | 2 | Creates pr_log_action, pr_round_score, pr_enroll_student, pr_record_score, and pr_recalculate_gpa |
| 04_batch_and_reports.sql | 3 | Creates pr_recalculate_all_gpas and pr_course_report |
| 05_registration_day_test.sql | 4 | Tests the Registration Day process and ends with ROLLBACK |

An object that uses another object must be created after the object it depends on. For example, fn_can_enroll is created after fn_seats_left, and pr_enroll_student is created after pr_log_action.

## 2. Main design decisions
- Functions only read data. They do not change data, so they can be used inside a SELECT statement.
- No function or procedure uses COMMIT or ROLLBACK (rule R9). Only the test scripts use them.
- All enrollment rules are kept in one function called fn_can_enroll. Other objects call this function instead of repeating the same rules.
- fn_can_enroll returns VARCHAR2 instead of BOOLEAN. BOOLEAN only gives TRUE or FALSE, but the procedure also needs the reason for rejection (for example, 'COURSE FULL') to display a message and save it in the log. Also, the Oracle SQL version used in this assignment does not support calling a BOOLEAN-returning function inside SELECT.
- When I tested it, the SELECT failed with: <<paste the exact error from your test>>.
- Decisions I made where the assignment did not give clear instructions:
  - R2: Any previous enrollment of a student in the same course counts as "already enrolled".
  - R4: A student without a GPA is treated as having a GPA below 3.0.
  - R5: A NULL score is rejected, just like a score outside the range of 0 to 100.
  - If the enrollment ID does not exist, the rejected score is logged without a student ID or course ID.

## 3. Phase 0: Setup and SQL baseline

### 0.1 REGISTRAR_LOG table and sequence
- **What I did:** I created a log table with a primary key and a CHECK constraint that allows only the five action names. I also added default values for logged_by (USER) and logged_at (SYSDATE). The sequence generates a unique log_id for every row. I did not add foreign keys, so the log can also store records about IDs that do not exist, such as student 9999.
- **What I learned:** DEFAULT automatically fills a column when the INSERT statement does not provide a value. CHECK prevents incorrect values from being inserted.
- **Tricky part:** Making the script run again without errors. To do this, I drop the old table and sequence first.
- **With more time:** I would add an index on action and logged_at to make searching the log faster.

### 0.2 (a) Capacity overview
- **What I did:** I used LEFT JOIN to connect courses and enrollments and count only Active enrollments. I placed status = 'Active' inside the ON condition instead of WHERE.
- **What I learned:** Putting a condition in WHERE can remove rows without matching records and make a LEFT JOIN behave like an INNER JOIN.
- **Tricky part:** Making sure courses with zero enrollments still appear and that the fill rate does not divide by zero.
- **With more time:** I would add descriptions such as "Full", "Almost full", and "Open" next to the fill rate.

### 0.2 (b) GPA check
- **What I did:** I calculated GPA using rule R7 (average score divided by 25, with a maximum of 4.00). I used HAVING to find students whose stored GPA differs from the calculated GPA by more than 0.5.
- **What I learned:** WHERE filters rows before grouping, while HAVING filters results after grouping.
- **Tricky part:** Using ABS to find both GPAs that are too high and GPAs that are too low.
- **With more time:** I would also sort students according to the size of the GPA difference.

### 0.2 (c) Waiting for grades
- **What I did:** I used EXISTS to find students who have at least one enrollment without a score. I also used a small subquery to count those enrollments. The assignment did not allow using a JOIN here.
- **What I learned:** EXISTS stops searching as soon as it finds one matching row, making it useful for checking whether a record exists.
- **Tricky part:** Making sure the subquery checks the correct student using the student ID.
- **With more time:** I would also display the names of the courses that are waiting for grades.

## 4. Phase 1: Helper functions

### fn_letter_grade (R6)
- **What I did:** I used one CASE statement to convert scores into grades. NULL returns NULL, scores of 90 and above get A, 80 and above get B, 70 and above get C, 60 and above get D, and all other scores get F.
- **What I learned:** CASE checks conditions from top to bottom, so each condition only needs to check its minimum score.
- **Tricky part:** Checking for NULL first because a comparison with NULL never returns TRUE.
- **With more time:** I would store the grade limits in a table instead of writing them directly in the code.

### fn_student_name
- **What I did:** I used SELECT INTO to get the student's full name. If the student does not exist, NO_DATA_FOUND returns 'Unknown student'.
- **What I learned:** SELECT INTO raises an error when it cannot find a matching row, so I need to handle that situation.
- **Tricky part:** Returning the exact message required by the assignment when the student ID does not exist.
- **With more time:** I would add an option to display the name in the format "Last, First".

### fn_seats_left (R3)
- **What I did:** The function gets max_students, counts Active enrollments, and subtracts the number of enrolled students from the maximum capacity. If the course does not exist, it returns NULL.
- **What I learned:** NULL means the course does not exist, while 0 means the course is full.
- **Tricky part:** Identifying the difference between a missing course (NULL) and a full course (0 or less).
- **With more time:** I would calculate everything using one query instead of two.

### fn_student_average (R7)
- **What I did:** I used ROUND(AVG(score), 2) to calculate the average of scores that have been recorded. If the student has no graded courses, the result is NULL.
- **What I learned:** AVG ignores NULL values and returns NULL when there are no scores to calculate.
- **Tricky part:** The function does not need an exception handler because AVG always returns one row.
- **With more time:** I would add an option to calculate the average for only one semester.

### fn_can_enroll (R1 to R4)
- **What I did:** I checked the enrollment rules in the same order given in the assignment. When a rule fails, the function immediately returns the reason. It also calls fn_seats_left to check whether the course is full. For R4, it reads the first digit in the course code to identify the course level. For example, CS501 is level 5.
- **What I learned:** The order of the checks can affect the result. Reusing my own function also helps me avoid repeating code.
- **Tricky part:** Getting the course level from the course code.
- **With more time:** I would add more rules, such as limiting the number of courses a student can take.

### SELECT proof that the functions work in SQL
- **What I did:** I called every function inside a SELECT statement using real database records and took screenshots to show that they work.

## 5. Phase 2: Core procedures

### pr_log_action (R8)
- **What I did:** I created a procedure that inserts one record into REGISTRAR_LOG using the sequence. I did not include logged_by and logged_at in the INSERT statement because they already have default values.
- **What I learned:** DEFAULT values on parameters allow me to call a procedure without providing every argument.
- **Tricky part:** Leaving out the two columns that already have default values.
- **With more time:** I would add a safe way to delete old log records.

### pr_round_score (R5)
- **What I did:** I used an IN OUT parameter called p_score. The procedure doubles the score, rounds it, and divides it by two again. For example, 87.3 becomes 87.5.
- **What I learned:** IN OUT allows a value to enter a procedure and return with a new value using the same variable.
- **Tricky part:** Finding a simple way to round a score to the nearest 0.5.
- **With more time:** I would make the rounding step (0.5) a parameter so it can be changed.

### pr_enroll_student (R1 to R4, R8)
- **What I did:** The procedure calls fn_can_enroll to check whether a student is allowed to enroll. If the result is 'OK', it inserts the enrollment and records ENROLL in the log. If enrollment is rejected, it does not insert anything. Instead, it records ENROLL_REJECTED with the reason and returns a message through the OUT parameter.
- **What I learned:** An OUT parameter is a good way to return a message from a procedure to the program that called it.
- **Tricky part:** Keeping the enrollment rules inside fn_can_enroll instead of repeating them in this procedure.
- **With more time:** I would add a waiting list for courses that are full.

### pr_record_score (R5, R6, R8)
- **What I did:** The procedure checks whether the score is between 0 and 100. It rejects invalid scores, rounds valid scores using pr_round_score, gets the letter grade using fn_letter_grade, and updates the score and grade. It also uses SQL%ROWCOUNT to check whether the enrollment ID exists.
- **What I learned:** SQL%ROWCOUNT must be checked immediately after an UPDATE statement because the next SQL statement can change its value.
- **Tricky part:** The p_score parameter is IN, but pr_round_score needs an IN OUT variable. Therefore, I copy the score into a local variable before calling the procedure.
- **With more time:** I would prevent scores from being changed after the deadline.

### pr_recalculate_gpa (R7, R8)
- **What I did:** The procedure uses fn_student_average to calculate the student's average, converts it into GPA, limits the result to a maximum of 4.00, and updates and logs the GPA only when it changes. If the student has no graded courses, both OUT parameters return the current GPA.
- **What I learned:** Two OUT parameters allow one procedure call to return both the old GPA and the new GPA.
- **Tricky part:** Making sure that nothing is logged when the GPA has not changed.
- **With more time:** I would add a column in the students table to store the date when the GPA was last changed.

## 6. Phase 3: Batch processing and reports

### pr_recalculate_all_gpas
- **What I did:** I used a cursor FOR loop to go through Active students. For each student who has enough graded courses, the procedure calls pr_recalculate_gpa. It also counts how many GPAs changed and how many stayed the same.
- **What I learned:** A parameter with a default value comes before two OUT parameters without default values. Therefore, I used named notation to pass the OUT parameters while keeping the default value.
- **Numbers from my runs:**
  - Phase 0 GPA check listed <<number>> students.
  - Default call: <<number>> changed and <<number>> unchanged.
  - With p_min_graded => 3: <<number>> changed and <<number>> unchanged.
  - These results are different because: <<your reason in your own words, after you look at the numbers>>.
- **Tricky part:** Counting only students who have at least p_min_graded graded courses.
- **With more time:** I would add a "dry run" option that displays the changes without saving them.

### pr_course_report
- **What I did:** I used an outer explicit cursor (OPEN, FETCH, CLOSE) to go through all courses. Inside it, I used a parameterized cursor to go through the enrollments of each course. A CASE statement inside the inner loop counts grades A, B, C, D, and F. At the end, it displays the department total. I tested it using positional notation, named notation, and no argument.
- **What I learned:** The inner cursor opens again for every course using a new parameter value.
- **Tricky part:** Resetting the grade counters for each course and adding the results to the department total.
- **With more time:** I would display the results in neat columns and include the percentage of each grade.

## 7. Phase 4: Registration Day test
- **What I did:** I created one PL/SQL block that performs all seven steps in one transaction. It sets the test conditions, processes the seven enrollment requests from a query using a cursor FOR loop, records scores, recalculates two GPAs, prints the report, checks the log and object status, and finally runs ROLLBACK.
- **Results:** <<number>> of the 15 tests (T1 to T15) matched the expected results.
  Differences and reasons: <<write them, or "none">>.
- **What I learned:** Because the test ends with ROLLBACK, I can run it again and get the same results without permanently changing the database.
- **Tricky part:** Finding the enrollment ID of a new enrollment using SQL instead of typing the ID manually.
- **With more time:** I would add more test cases, such as scores of exactly 0 or 100 and students who have no scores.

## 8. Lessons learned
- Parameter modes: IN only reads a value, OUT only returns a value, and IN OUT receives a value and returns the modified value.
- Functions can be used inside a SELECT statement only if they do not change data and return an SQL data type.
- Procedures perform actions and can return several values through OUT parameters.
- The program that calls the procedures decides whether to use COMMIT or ROLLBACK (rule R9).
- Reusing my own functions and procedures keeps the rules in one place and avoids repeating code.
- Git: I work on my own branch, check changes using git status, add and commit files, push them to GitHub, and then check that my files are on my branch instead of main.

## 9. Challenges
- Setting up Git on my new laptop: Cloning failed with "Connection was reset". I fixed this by changing my network connection and entering the correct repository address.
- My Desktop folder was not in its normal location because it was inside OneDrive. Therefore, I cloned the repository into my home folder instead.
- After a failed cloning attempt, an old folder remained. Git said the folder already existed, so I deleted it and cloned the repository again.
- Windows was hiding file extensions, which caused some files to have names like file.sql.SQL. I fixed this by making file extensions visible.
- Git does not upload empty folders; it only uploads committed files. I use git ls-tree and check GitHub to make sure my files have been uploaded.
- Errors I got while coding: <<paste the real ORA- or PLS- errors you saw and how you fixed them, or write "none">>.

## 10. What I can do if I have more time
- Move everything into a package (Assignment 5 asks for this).
- Add custom exceptions and clearer error messages.
- Store business rules, such as grade limits and minimum GPA, in a settings table.
- Add more test cases, including incorrect inputs.