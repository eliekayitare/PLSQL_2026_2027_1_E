# AUCA Registrar Module – PL/SQL Assignment 4

## 1. Project overview
The AUCA Registrar Module is a database-side application developed in Oracle PL/SQL. It supports key academic administration activities: checking course capacity, validating student registration, recording assessment scores, assigning letter grades, recalculating student GPAs, producing course reports, and maintaining an audit trail.
The solution is organized into five SQL scripts. Each script builds on the database objects created in the previous script. The implementation uses the existing `students`, `courses`, and `enrollments` tables inspected in the database.

## 2. Database schema used
The scripts use the following columns confirmed during database inspection.

### 2.1 `students`
Column: Purpose 
`student_id`: Unique student identifier 
`first_name`: Student's first name 
`last_name`: Student's last name 
`email`: Student email address 
`phone`: Student phone number 
`date_of_birth`: Student date of birth 
`enrollment_date`: Student's initial registration date 
`gpa`: Student's stored grade point average 
`status`: Student status, such as `Active` 
`advisor_id`: Assigned academic advisor 

### 2.2 `courses`
Column: Purpose 
`course_id`:Unique course identifier 
`course_name`: Course title 
`course_code`: Course code; the first character is used to identify 500-level courses 
`credits`: Course credit value 
`instructor`: Course instructor 
`department`: Department offering the course 
`max_students`: Maximum course capacity 
`semester`: Academic semester 

### 2.3 `enrollments`
Column: Purpose 
`enrollment_id`: Unique enrollment identifier 
`student_id`: Student associated with the enrollment 
`course_id`: Course associated with the enrollment 
`enrollment_date`: Date of course enrollment 
`grade`: Letter grade 
`score`: Numerical assessment score 
`status`: Enrollment status; `Active` is used for active capacity counts 
The scripts do not recreate these three existing tables.

## 3. Project files and execution order
Runing the scripts in the following order:
Order  File  Main responsibility 
1 `26091_01_setup_and_baseline.sql`:Creates the audit table and sequence; runs baseline reports 
2 `26091_02_functions.sql`: Creates and tests five reusable helper functions 
3 `26091_03_procedures.sql`: Creates five procedures for logging, enrollment, scores and GPA updates 
4 `26091_04_batch_and_reports.sql`: Creates batch GPA processing and course reporting procedures 
5 `26091_05_registration_day_test.sql`: Runs an integration test and rolls back test data changes 

# 4. Detailed explanation of each SQL file
## 4.1 `01_setup_and_baseline.sql` – Setup and baseline
### Purpose
This file prepares the database for Registrar Module auditing and captures baseline information about course capacity, GPA accuracy and outstanding grades.

### A. Creates `registrar_log`
The audit table stores important Registrar Module activities.
Column and Description 
`log_id`: Unique audit record identifier and primary key 
`action`: Type of operation recorded 
`student_id`: Related student, where applicable 
`course_id`: Related course, where applicable 
`details`: Additional information about the operation 
`logged_by`: Database username, supplied by the `USER` default 
`logged_at`: Date and time of logging, supplied by the `SYSDATE` default 
The `chk_registrar_action` CHECK constraint restricts the action value to:
- `ENROLL`
- `ENROLL_REJECTED`
- `SCORE`
- `SCORE_REJECTED`
- `GPA_UPDATE`
This prevents unrelated or misspelled action categories from being inserted into the audit table.

### B. Creates `registrar_log_seq`
The sequence generates a new `log_id` for each audit record. The `pr_log_action` procedure uses `registrar_log_seq.nextval` when inserting a log row.

### C. Tests the audit objects
The first SELECT displays the audit table. The second SELECT obtains a sequence value from `DUAL`, demonstrating that the sequence can generate an identifier. Obtaining a sequence value advances it, even if that value is not inserted into the table.

### D. Baseline Query 1 – Course capacity overview
This query reports each course's maximum capacity, number of active enrollments, remaining seats and fill rate.
Key SQL concepts:
- `LEFT JOIN` retains courses that currently have no active enrollments.
- The active-status condition is placed in the join condition so courses with no active enrollments are still retained.
- `COUNT(e.enrollment_id)` counts matching active enrollment records.
- `NULLIF(max_students, 0)` prevents division by zero.
- `ROUND(..., 1)` displays the fill rate to one decimal place.
- `ORDER BY ... DESC` puts the highest fill rates first.
Observation: The capacity overview establishes the initial registration position for each course. It shows how many active students are registered, how many seats remain, and what percentage of the course capacity is occupied. Keeping courses with zero active enrollments in the report makes the overview complete and helps the Registrar's Office identify both full courses and courses with available spaces.

### E. Baseline Query 2 – GPA discrepancy check
This query compares the GPA stored in `students.gpa` with a GPA calculated from the student's graded enrollment scores.
The calculation used is:
`calculated_gpa = least(round(avg(score) / 25, 2), 4.00)`
The query:
- Excludes enrollments whose `score` is NULL.
- Calculates the average numerical score.
- Divides the average by 25.
- Rounds the calculated GPA to two decimal places.
- Limits the GPA to a maximum of 4.00 using `LEAST`.
- Uses `HAVING` to display only students whose absolute GPA difference is greater than 0.5.
Observation: The GPA discrepancy query establishes a baseline for academic-record accuracy. It identifies students whose stored GPA differs materially from the GPA calculated from their graded course scores. The results help identify records that may need review or recalculation before the Registrar Module is used operationally.

### F. Baseline Query 3 – Students waiting for grades
This query identifies students who have at least one enrollment with a NULL score and counts the number of such enrollments for each student.
It uses:
- `EXISTS` to check whether a student has at least one ungraded enrollment.
- A correlated scalar subquery to count the ungraded enrollments for that student.
- No JOIN, as required for this baseline query.
Observation: The waiting-for-grades query identifies students with outstanding assessment records. The `EXISTS` condition ensures that only students with at least one ungraded enrollment are returned, while the correlated subquery counts the number of courses still awaiting scores. This report can help the Registrar's Office follow up on missing assessment information.


## 4.2 `02_functions.sql` – Helper functions
### Purpose
This file creates five reusable functions. Each function performs a focused calculation or validation and returns a value to its caller.

### Function 1: `fn_letter_grade`
**Input:** `p_score` – a numerical score.
**Return:** A letter grade as `VARCHAR2`.
Score range and Returned grade 
90–100 return A 
80–less than 90 return B 
70–less than 80 return C 
60–less than 70 return D 
Below 60 return F 
NULL return NULL 
The function uses an IF/ELSIF decision structure. It does not update the enrollment table; it only returns the corresponding grade.

### Function 2: `fn_student_name`
**Input:** `p_student_id`.
**Return:** The student's first and last names joined into one string.
The function uses `SELECT ... INTO` to retrieve the name. If the student ID does not exist, the `NO_DATA_FOUND` exception is handled and the function returns `Unknown student`.

### Function 3: `fn_seats_left`
**Input:** `p_course_id`.
**Return:** Course capacity minus the number of active enrollment records.
The function uses a `LEFT JOIN` so that a course with zero active enrollments still returns its full capacity as available seats. If the course ID does not exist, the function catches `NO_DATA_FOUND` and returns NULL.

### Function 4: `fn_student_average`
**Input:** `p_student_id`.
**Return:** The average of the student's non-NULL enrollment scores, rounded to two decimal places.
The `AVG` aggregate ignores NULL scores. If the student has no graded enrollment, the average is NULL. This function returns the average numerical score, not the GPA.

### Function 5: `fn_can_enroll`
**Inputs:** `p_student_id` and `p_course_id`.
**Return:** `OK` when the request passes validation, or a text reason identifying the first failed check.
The function checks the rules in this order:
1. The student must exist.
2. The student must have `Active` status.
3. The requested course must exist.
4. The student must not already have an enrollment for that course.
5. The course must have at least one seat remaining.
6. A course whose code begins with `5` requires a student GPA of at least 3.0.
Possible return messages include:
- `OK`
- `STUDENT NOT FOUND`
- `STUDENT NOT ACTIVE`
- `COURSE NOT FOUND`
- `ALREADY ENROLLED`
- `COURSE FULL`
- `GPA TOO LOW`
The function calls `fn_seats_left` rather than repeating the capacity calculation. This demonstrates function reuse and keeps the capacity rule in one place.

### Function test queries
The end of the file contains SELECT statements that test:
- Score-to-grade conversion.
- Student full-name retrieval.
- Remaining course seats.
- Student average scores.
- Enrollment eligibility results for selected student/course combinations.
The test queries use existing database rows. The final test creates a small set of student/course combinations using a CROSS JOIN and limits the displayed test set to ten rows.
Observation: The five helper functions centralize commonly required Registrar Module calculations and validations. They make the business logic reusable, reduce repeated SQL code and provide consistent results to the procedures. The test queries demonstrate how the functions can be called from SQL statements and how they respond to the existing database records.



## 4.3 `03_procedures.sql` – Core procedures
### Purpose
This file creates five procedures that perform the main Registrar Module operations. Unlike the helper functions, these procedures can insert or update database records.

### Procedure 1: `pr_log_action`
**Inputs:**
- `p_action`
- `p_student_id`
- `p_course_id`, default NULL
- `p_details`, default NULL
The procedure inserts an audit record into `registrar_log`. It obtains a unique identifier from `registrar_log_seq.nextval`. The database defaults automatically populate `logged_by` and `logged_at`.
Other procedures call this procedure so that audit insertion is handled consistently.

### Procedure 2: `pr_round_score`
**Parameter:** `p_score IN OUT NUMBER`.
The procedure rounds a score to the nearest 0.5 using:
`round(p_score * 2) / 2`
For example, 87.3 becomes 87.5 and 91.2 becomes 91.0.
The `IN OUT` mode means the procedure receives the original value and returns the rounded value through the same parameter. A NULL input remains NULL.
A PL/SQL test block displays the value before and after rounding.

### Procedure 3: `pr_enroll_student`
**Inputs:** Student ID and course ID.
**Output:** `p_message`, which communicates the result to the caller.
The procedure:
1. Calls `fn_can_enroll` to validate the request.
2. If the result is `OK`, inserts a new row into `enrollments`.
3. Generates the enrollment ID with the existing `enrollment_seq.nextval`.
4. Sets the enrollment date to `SYSDATE`.
5. Sets the enrollment status to `Active`.
6. Leaves `grade` and `score` NULL until assessment information is entered.
7. Records a successful enrollment in the audit table.
8. If validation fails, records an `ENROLL_REJECTED` audit action and returns the validation reason.
The procedure does not commit the transaction. The calling program controls whether the transaction is committed or rolled back.

### Procedure 4: `pr_record_score`
**Inputs:** Enrollment ID and proposed numerical score.
**Output:** `p_message`.
The procedure:
1. Retrieves the enrollment's student ID, course ID and previous score.
2. Rejects a NULL score or a score below 0 or above 100.
3. Calls `pr_round_score` to round a valid score to the nearest 0.5.
4. Updates the enrollment's `score`.
5. Calls `fn_letter_grade` to determine and store the letter grade.
6. Uses `SQL%ROWCOUNT` to detect whether the requested enrollment ID matched a row.
7. Logs successful score updates as `SCORE`.
8. Logs rejected score operations as `SCORE_REJECTED`.
A score outside the permitted range is not written to the enrollment record. If the enrollment ID does not exist, the procedure returns an enrollment-not-found message.

### Procedure 5: `pr_recalculate_gpa`
**Input:** Student ID.
**Outputs:** `p_old_gpa` and `p_new_gpa`.
The procedure retrieves the student's stored GPA and calls `fn_student_average` to calculate the average of graded scores.
The GPA formula is:
`new_gpa = least(round(average_score / 25, 2), 4.00)`
If the student has no graded scores, the procedure leaves the stored GPA unchanged. If the calculated GPA differs from the old GPA, the procedure updates `students.gpa` and records a `GPA_UPDATE` audit entry. If the student ID does not exist, both OUT parameters are set to NULL.


## 4.4 `04_batch_and_reports.sql` – Batch processing and reports
### Procedure 1: `pr_recalculate_all_gpas`
**Input:** `p_min_graded`, with a default value of 1.
**Outputs:**
- `p_changed`: number of eligible students whose GPA changed.
- `p_unchanged`: number of eligible students whose GPA remained unchanged.
The cursor selects students whose status is `Active` and whose number of non-NULL enrollment scores is at least the specified minimum.
A cursor FOR loop processes each qualifying student. For each student, the procedure calls `pr_recalculate_gpa`, compares the old and new GPA values, and increments the appropriate counter.
The procedure is tested using:
- Positional parameter notation with the default minimum.
- Named parameter notation with a minimum of three graded courses.
This demonstrates both parameter-passing styles and the use of a default parameter value.

### Procedure 2: `pr_course_report`
**Input:** `p_department`, which defaults to NULL.
**Output:** A formatted report printed using `DBMS_OUTPUT.PUT_LINE`.
When a department is supplied, the report includes courses belonging to that department. When the parameter is omitted or NULL, the report includes all departments.
The procedure uses two cursors:
1. An explicit outer cursor retrieves course information.
2. A parameterized inner cursor retrieves enrollment scores for the current course.
For each course, the procedure calculates:
- Remaining seats, by calling `fn_seats_left`.
- Number of graded enrollments.
- Average numerical score.
- Number of A, B, C, D and F grades.
A CASE statement classifies scores:
Score range and Grade 
90 and above = A 
80 to below 90 = B 
70 to below 80 = C 
60 to below 70 = D 
Below 60 = F 
The report also calculates department-level totals, including the number of courses, graded enrollments, overall average score and total grade distribution.
The inner cursor retrieves all enrollments for the course. Only non-NULL scores are included in the graded count, average and grade distribution. The capacity function, separately, counts only enrollments whose status is `Active`.
The procedure is tested using:
- Positional notation for the Computer Science department.
- Named notation for the English department.
- Default parameter notation to report all departments.


## 4.5 `05_registration_day_test.sql` – Registration Day integration test
### Purpose
This file brings the functions and procedures together in one integration test. It simulates a registration-day workload containing valid and invalid enrollment requests, score submissions, GPA recalculations, reporting and audit verification.

### Step 1 – Prepare test conditions
The script:
- Changes student `1049` to `Suspended`.
- Changes course `115` capacity to 3.
These changes are intended to create conditions for testing the inactive-student and full-course validation rules.

### Step 2 – Process seven enrollment requests
The cursor contains seven student/course combinations:
Student ID Course ID Intended validation scenario 
| 1010 | 103 = Valid enrollment, if the supplied data meets all rules 
| 1001 | 101 = Duplicate enrollment scenario 
| 1016 | 110 = GPA eligibility scenario 
| 1049 | 104 = Suspended student scenario 
| 1020 | 115 = Course capacity scenario 
| 9999 | 101 = Student does not exist 
| 1030 | 999 = Course does not exist 
The procedure prints the message returned by `pr_enroll_student` for each request.
The exact result depends on the existing database contents. For example, the duplicate scenario requires student 1001 to already have an enrollment in course 101. The full-course scenario requires course 115 to have at least three active enrollments after its capacity is set to 3.

### Step 3 – Test score recording
The script tests four score operations:
1. Finds the enrollment ID for the newly created enrollment of student 1010 in course 103, then attempts to record 87.3. The score should be rounded to 87.5 if the enrollment was created.
2. Attempts to record 91.2 for enrollment ID 3. If that enrollment exists, the score should be rounded to 91.0.
3. Attempts to record 105 for enrollment ID 5. This should be rejected because the score is above 100.
4. Attempts to record 80 for enrollment ID 9999. This should be rejected if that enrollment ID does not exist.
The first enrollment ID is looked up rather than assumed, because `enrollment_seq.nextval` determines the generated ID.

### Step 4 – Recalculate selected GPAs
The script calls `pr_recalculate_gpa` for students 1001 and 1010. It prints each student's old GPA and new GPA.
The actual values depend on the scores stored in the database and on the result of the earlier score-processing operations.

### Step 5 – Generate the Computer Science report
The script calls `pr_course_report('Computer Science')` to display the course report for that department.
The department value must match the value stored in `courses.department`. If the database uses a different department name, change the test argument to the exact stored value.

### Step 6 – Verify audit actions and stored objects
The script counts audit rows for each action category:
- `ENROLL`
- `ENROLL_REJECTED`
- `SCORE`
- `SCORE_REJECTED`
- `GPA_UPDATE`
It also lists the required functions and procedures from `USER_OBJECTS`, showing whether each object is `VALID` or `INVALID`. A final count reports the number of invalid required objects.

### Step 7 – Roll back test data changes
The final `ROLLBACK` reverses uncommitted DML performed by the integration test, including its enrollment, score, GPA, audit and test setup updates.
The script then displays:
- The enrollment count after rollback.
- The number of remaining audit rows.
- The audit records remaining in the table.
The expected original enrollment count must be confirmed from the database before testing. If the initial count was 75 and the test ran in the same transaction without an intervening commit, the count should return to 75.
The audit table should return to its pre-test state. It should show zero rows only if it was empty before the test.


# 9. Conclusion
The AUCA Registrar Module demonstrates the use of Oracle PL/SQL to implement database business logic for academic administration. The five scripts provide a structured solution that begins with audit setup and baseline reporting, continues through reusable functions and operational procedures, and concludes with batch processing, academic reporting and integration testing.
The project demonstrates important database programming concepts, including:
- Stored functions and procedures.
- IN, OUT and IN OUT parameters.
- Conditional statements and CASE expressions.
- Explicit, parameterized and cursor FOR loops.
- Aggregate functions and correlated subqueries.
- Exception handling.
- Sequences and primary-key generation.
- Audit logging.
- SQL%ROWCOUNT.
- Transaction management and rollback.

Together, these components provide a foundation for a maintainable Registrar Module that supports accurate student registration, assessment processing, GPA management and academic reporting.
