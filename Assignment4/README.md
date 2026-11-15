**Student Name:** Nelia Pius Okumu  
**Student ID:** 28215
**Course:** Database with PL/SQL  
**Project:** Registrar Module

## 1. Project Overview

This project implements a Registrar Module using Oracle SQL and PL/SQL. The system helps the Registrar Office manage student course enrollment, validate registration requirements, record student scores, calculate grades, update student GPAs, and maintain an activity log.

The main purpose is to apply business rules consistently and keep records of important registrar activities.

## 2. Technologies Used

- Oracle Database
- Oracle SQL Developer
- SQL
- PL/SQL

## 3. Project Structure

The project contains the following SQL scripts:

| File | Description |
|---|---|
| `01_setup_and_baseline.sql` | Creates the registrar log table and sequence and runs baseline queries. |
| `02_functions.sql` | Contains five helper functions for checking student and course information. |
| `03_procedures.sql` | Contains procedures for logging actions, rounding scores, enrolling students, recording scores and recalculating GPA. |
| `04_batch_and_reports.sql` | Contains procedures for recalculating multiple student GPAs and generating course reports. |
| `05_registration_day_test.sql` | Tests the registrar module using different enrollment and score scenarios. |

## 4. Business Rules Implemented

The module implements the following rules:

1. Only active students can enroll in courses.
2. A student cannot enroll in the same course twice.
3. Active enrollments cannot exceed the course capacity.
4. Students must have a GPA of at least 3.0 to enroll in 500-level courses.
5. Scores must be between 0 and 100 and are rounded to the nearest 0.5.
6. Letter grades are assigned according to the student's score.
7. Student GPA is calculated from graded courses, rounded to two decimal places and capped at 4.00.
8. Important enrollment, score and GPA activities are recorded in `REGISTRAR_LOG`.
9. Procedures and functions do not commit or roll back transactions. Transaction control is handled by the caller.

## 5. Functions Implemented

The project contains five standalone functions:

- `fn_letter_grade` – returns a letter grade based on a score.
- `fn_student_name` – returns a student's full name.
- `fn_seats_left` – calculates the remaining seats in a course.
- `fn_student_average` – calculates a student's average score.
- `fn_can_enroll` – checks whether a student meets the enrollment requirements.

The functions return values that can be reused by other procedures.

## 6. Procedures Implemented

The project contains seven standalone procedures:

- `pr_log_action` – records registrar activities in the log table.
- `pr_round_score` – rounds scores to the nearest 0.5.
- `pr_enroll_student` – validates and registers students in courses.
- `pr_record_score` – validates, rounds and records student scores.
- `pr_recalculate_gpa` – recalculates an individual student's GPA.
- `pr_recalculate_all_gpas` – recalculates GPAs for eligible active students.
- `pr_course_report` – generates reports containing course enrollment and grade information.

## 7. Testing

The SQL scripts include tests for the functions and procedures.

The tests cover:
- Student and course validation.
- Successful and rejected enrollment requests.
- Score validation and rounding.
- Letter grade assignment.
- GPA recalculation.
- Registrar activity logging.
- Course reports.
- Database transaction rollback.

**Testing observations:** All 12 standalone functions and procedures compiled successfully and showed `VALID` in Oracle SQL Developer.

The final test also displayed 70 enrollment records and 47 GPA update log records after rollback. These were the observed database results and should be considered alongside the assignment's expected results.

## 8. Design Decisions

- Standalone functions and procedures were used instead of packages.
- Existing database tables were reused.
- Helper functions were called inside procedures to avoid repeating validation logic.
- `%TYPE` was used for parameters and variables that correspond to existing table columns.
- `REGISTRAR_LOG` was used to maintain a record of registrar activities.
- Transaction control was kept outside the stored functions and procedures.

## 9. Challenges and Lessons Learned

During this project, I practiced writing standalone PL/SQL functions and procedures, using cursors, handling exceptions, working with SQL statements inside PL/SQL, and testing database operations.

I also learned how to apply business rules during student enrollment, validate scores, calculate GPA and record activities using a log table.

## 10. Conclusion

The project demonstrates how Oracle PL/SQL can be used to implement registrar operations and enforce database business rules. It combines functions, procedures, cursors, SQL queries and transaction management to support student enrollment and academic record management.
