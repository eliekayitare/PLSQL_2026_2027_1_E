# INSY 8311 - Database Development with PL/SQL
## Assignment(Project): The AUCA Registrar Module-Procedures and Functions 

**Student Name:** NIYONKURU Patrick  
**Student ID:** 20251SEN018  
**Course:** INSY 8311 - Database Development with PL/SQL  
**Assignment:** Assignment4 - PL/SQL 
## 1. Approach Used

I used the following structured approach to build,test,and verify the AUCA Registrar Module across all five project phases.


###  Understanding the  Database i will use

Firstly, I reviewed the existing tables to check whether the records are clean and accurate before building the module.

The main tables i used are:

- STUDENTS for student information.
- COURSES for course information.
- ENROLLMENTS for students enrolled in courses.
- EMPLOYEES for employee information.
- DEPARTMENTS for department information.
-REGISTRAR_LOG (i created in phase 0) for recording every enrollment,rejection,score,update, and GPA changes.


###1.1 Phase 0: Setup and and SQL Baseline
(01_setup_and_baseline.sql)


For phase 0, I set up the log table and ran starting SQL queries before writing any PL/SQL functions or procedures.

- Created the REGISTRAR_LOG table with a CHECK rule so that action can only be 'ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', or 'GPA_UPDATE'.

- Created REGISTRAR_LOG_SEQ starting at 1 to generate unique log_id numbers.

I Wrote three starting SQL queries to check the database before making changes:

1.Capacity Overview: Used LEFT JOIN and GROUP BY to see active enrollments, seats left, and how full each course was.

2.GPA Check: i Used subqueries and ABS() to find students whose saved GPA differed by more than 0.5 from their calculated Rule R7 average.

3.Waiting for Grades: Used EXISTS to list active students who still had courses without grades (score IS NULL).

### 1.2 Phase 1: Helper Functions
(02_functions.sql)

In Phase 1, I created five read-only functions that calculate values and check rules without changing any table data, so they can be used directly inside SELECT queries:

- fn_letter_grade(p_score): Changes number scores into letter grades (A, B, C, D, F) based on Rule R6, and returns NULL if there is no score.

- fn_student_name(p_student_id): Returns the student's full name (first_name || ' ' || last_name) or 'Unknown student' if the ID is not found.

- fn_seats_left(p_course_id): Subtracts Active enrollments from max_students (Rule R3), and returns NULL if the course does not exist.

- fn_student_average(p_student_id): Finds the average of a student's graded scores (score IS NOT NULL), rounded to 2 decimal places.

- fn_can_enroll(p_student_id, p_course_id): Checks all enrollment rules in a strict order: 'STUDENT NOT FOUND', 'STUDENT NOT ACTIVE' (R1), 'COURSE NOT FOUND', 'ALREADY ENROLLED' (R2), 'COURSE FULL' (R3), 'GPA TOO LOW' for 500-level courses that need GPA >= 3.0 (R4), or 'OK'.

###1.3 Phase 2: Core Stored Procedures 

In Phase 2, I created five main procedures that apply the university rules, update tables safely, and save records in the log table:

- pr_log_action: Adds a new log entry into REGISTRAR_LOG using registrar_log_seq.NEXTVAL (Rule R8).

- pr_round_score: Uses an IN OUT parameter to round any valid score to the nearest 0.5 using ROUND(p_score * 2) / 2 (Rule R5).

- pr_enroll_student: Calls fn_can_enroll. If it returns 'OK', it adds a new 'Active' row into ENROLLMENTS, logs 'ENROLL', and returns 'Enrolled: [name] in [course_code]'. If not, it logs 'ENROLL_REJECTED' and returns 'Rejected: [reason]'.

- pr_record_score: Checks that the enrollment exists and that p_score is between 0 and 100 (Rule R5). It calls pr_round_score and fn_letter_grade, updates ENROLLMENTS, and logs 'SCORE' (or 'SCORE_REJECTED' if the score is invalid).

- pr_recalculate_gpa: Gets the student's current GPA, calculates the new GPA using ROUND(LEAST(AVG(score) / 25, 4.00), 2) if at least one course is graded (Rule R7), updates STUDENTS only if the GPA changed, and logs 'GPA_UPDATE'.



### 1.4 Phase 3: Batch Processing and Reports
(04_batch_and_reports.sql)
In Phase 3, I created two cursor-based procedures for updating many students at once and printing reports:

- pr_recalculate_all_gpas(p_min_graded, p_changed, p_unchanged): Uses a cursor FOR loop to go through all Active students who have at least p_min_graded (default 1) graded courses, calls pr_recalculate_gpa for each one, and counts how many GPAs changed or stayed the same. I tested it using both positional calls (default 1) and named calls (p_min_graded => 3), and compared the results with my Phase 0 GPA check query.

- pr_course_report(p_department): Uses an explicit outer cursor (OPEN, FETCH, CLOSE) for courses (filtered by department, or all departments if NULL) and an inner cursor with a parameter for enrollments to print seats left, average score, and grade counts (A through F) using a CASE statement.



### 1.5 Registration Day Integration Test
(05_registration_day_test.sql)

In Phase 4, I wrote a full test script that acts like a busy Registration Day inside one single transaction:

Set up the test conditions (student_id = 1049 changed to 'Suspended' and course_id = 115 max_students changed to 3).

Ran all 7 enrollment test cases (T1–T7), 4 score test cases (T8–T11), and 2 GPA recalculation cases (T12–T13).

Ran pr_course_report('Computer Science') and checked REGISTRAR_LOG and USER_OBJECTS (T14) to verify log counts and make sure all objects were valid.

Ran ROLLBACK (T15) and checked with SQL SELECT queries that ENROLLMENTS went back to 75 rows and REGISTRAR_LOG had 0 test rows left.

### 1.6 Design Decisions

WHY fn_can_enroll returns VARCHAR2 instead of BOOLEAN ?

Oracle SQL does not understand the PL/SQL BOOLEAN data type. If fn_can_enroll returned a BOOLEAN, trying to use it inside a SQL SELECT query would cause an error. Returning VARCHAR2 lets us call the function inside SQL queries and also gives the exact reason why an enrollment failed ('STUDENT NOT ACTIVE', 'COURSE FULL', 'GPA TOO LOW', etc.) for logs and user messages.


Transaction Control (Rule R9): None of my functions or procedures use COMMIT or ROLLBACK. Letting the main calling script control when to save or undo changes makes it easy to group steps together and roll them back cleanly during testing.

Reusing Code: Instead of writing the same SQL queries over and over, pr_enroll_student uses fn_can_enroll to check rules, pr_record_score uses pr_round_score and fn_letter_grade to format grades, and all procedures use pr_log_action to save logs.
---

## 2. Lessons Learned

This project helped me understand several important PL/SQL ideas:

###2.1  stored functions vs stored procedures

I learned that functions are best for read-only calculations and rule checks that return one value and work inside SQL SELECT queries, while procedures are best for updating tables and returning multiple messages or counts using OUT parameters.
### 2.2 Parameter Modes (IN,OUT,IN OUT) and %TYPE

I learned how to pass values in with IN, send messages and counts back with OUT, and update a value directly with IN OUT (in pr_round_score). Using %TYPE (like students.student_id%TYPE) made sure my variables always matched the exact data types of the table columns.



### 2.3 Positional,Named,and Default Parameter

I learned how default values (p_min_graded IN NUMBER DEFAULT 1, p_department IN VARCHAR2 DEFAULT NULL) make procedures easier to use, and how named parameters (p_min_graded => 3) make procedure calls much clearer to read.

### 2.4 Combining Explicit Cursors with Parameterized Inner Cursors

I learned how to use an explicit outer cursor (OPEN, FETCH, CLOSE with %NOTFOUND) together with a parameterized inner cursor in pr_course_report to print grouped course summaries, and how to close open cursors safely if an error happens.


---
## 3 Challenges Faced

### 3.1 Undeclared Local Variables and OUT Parameters in pr_recalculate_gpa.


When I first wrote pr_recalculate_gpa, I tried to SELECT the student's old GPA into v_old_gpa and save the new GPA into v_new_gpa without declaring them between IS and BEGIN. This caused PLS-00201: identifier 'V_OLD_GPA' must be declared and PLS-00201: identifier 'V_NEW_GPA' must be declared errors.

Solution: I declared both v_old_gpa and v_new_gpa as local variables using students.gpa%TYPE, used them for all queries and math inside the procedure, and copied their final values into the OUT parameters (p_old_gpa and p_new_gpa) at the end.

  
### 3.2 incomplete function Block Error in fn_can_enroll

While testing fn_can_enroll, I closed the inner BEGIN... EXCEPTION...  END; block for the student check, but I forgot to close the main function block with END fn_can_enroll;, which caused a compilation error.

Solution: I checked that every inner BEGIN ... EXCEPTION ... END; block had its own END; and added RETURN 'OK'; and END fn_can_enroll; at the bottom followed by /.


### 3.3 Protecting students with no graded courses (Null Averages)


When writing Rule R7 in pr_recalculate_gpa, students who had no graded courses (score IS NULL) got NULL from AVG(score), which would have replaced their existing GPA with NULL.

Solution: I added a check (v_graded_cnt = 0) so that if a student has zero graded courses, the procedure keeps their current GPA, sets p_new_gpa := v_old_gpa, and stops without writing a false GPA_UPDATE log.