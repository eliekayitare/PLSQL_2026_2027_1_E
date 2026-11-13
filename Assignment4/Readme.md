# Assignment 4: AUCA Registrar Module – Procedures and Functions

**Course:** INSY 8311 – Database Development with PL/SQL  
**Student:** Djamaladine Salim  
**Student ID:** 25962  
**University:** Adventist University of Central Africa (AUCA)

## 1. Introduction

This assignment focuses on developing PL/SQL functions and procedures for common registrar activities. The system handles student enrollment, score recording, grade calculation, GPA updates, logging, and course reports.

The scripts use the existing `STUDENTS`, `COURSES`, and `ENROLLMENTS` tables. A registrar log table and sequence are also used to record system activities.

## 2. Assignment Files

The SQL scripts are organized in the following execution order:

1. `01_setup_and_baseline.sql` – Creates the registrar log objects and checks the initial database data.
2. `02_functions.sql` – Creates and tests five functions.
3. `03_procedures.sql` – Creates and tests five procedures.
4. `04_batch_and_reports.sql` – Creates the batch GPA and course report procedures.
5. `05_registration_day_test.sql` – Runs the registration-day integration test and checks rollback.

## 3. Functions and Procedures

### Functions

- `fn_letter_grade` – Returns a letter grade based on a score.
- `fn_student_name` – Returns a student's full name.
- `fn_seats_left` – Calculates the remaining seats in a course.
- `fn_student_average` – Calculates a student's average score.
- `fn_can_enroll` – Checks whether a student can enroll and returns the reason if enrollment is rejected.

### Procedures

- `pr_log_action` – Records actions in the registrar log.
- `pr_round_score` – Rounds scores to the nearest 0.5.
- `pr_enroll_student` – Validates and processes student enrollment.
- `pr_record_score` – Validates and records student scores.
- `pr_recalculate_gpa` – Recalculates a student's GPA.
- `pr_recalculate_all_gpas` – Recalculates GPAs for multiple students.
- `pr_course_report` – Generates course reports.

## 4. Tests and Results

The tests covered score validation, score rounding, grade calculation, enrollment validation, GPA recalculation, and course reports.

Some actual results were:

- Score 87.3 was rounded to 87.5.
- Score 91.2 was stored as 91 with grade A.
- Score 105 was rejected.
- The default batch GPA run changed 48 students and left 2 unchanged.
- With a minimum of three graded courses, 0 students were changed and 6 were unchanged.
- The all-departments report showed 15 courses, 72 graded records, and an average score of 85.18.

## 5. Registration-Day Test

The integration test checked seven enrollment requests. All seven were rejected based on the validation rules.

One score update was recorded, and two score attempts were rejected. No GPA update was recorded because the recalculated values did not change.

After the test, a `ROLLBACK` was performed. The database returned to its initial state:

- Enrollments: 76
- Registrar log records: 7
- Student 1049 status: Active
- Course 115 capacity: 35

## 6. Final Validation

All 12 PL/SQL functions and procedures were valid during the final validation. The `USER_ERRORS` query returned no compilation errors.

## 7. Note

The assignment reference scenario showed 75 starting enrollments, while the database used for this execution contained 76. The report records the actual results obtained during testing.

## 8. Conclusion

The registrar functions and procedures were successfully created and tested. The tests covered enrollment, score recording, grade calculation, GPA updates, logging, and course reporting.

The final validation confirmed that all 12 PL/SQL objects were valid and no compilation errors were reported.
