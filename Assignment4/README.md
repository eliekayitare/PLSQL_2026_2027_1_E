# PLSQL_2026_2027_1_E 

# Phase 1 question:
    Why does fn_can_enroll return VARCHAR2 instead of BOOLEAN?

The function returns VARCHAR2 because the Registrar Module needs to communicate the exact reason why an enrollment is rejected.

For example:
- STUDENT NOT FOUND
- STUDENT NOT ACTIVE
- COURSE NOT FOUND
- ALREADY ENROLLED
- COURSE FULL
- GPA TOO LOW
- OK
A BOOLEAN function can only return TRUE, FALSE, or NULL. It cannot directly return descriptive messages.

Another important reason is Oracle SQL compatibility. PL/SQL BOOLEAN values cannot be used directly as return values in ordinary SQL SELECT statements. Therefore, a function returning BOOLEAN cannot be called in the same way as our VARCHAR2 function from a SELECT statement.

Returning VARCHAR2 makes the function easier to test and integrate with other database operations.

# Registrar Module - PL/SQL Assignment 4

# Project Overview

The Registrar Module is a database application developed using Oracle PL/SQL to automate student course registration, score management, GPA calculation, and academic reporting.

The system enforces registration rules, validates student eligibility, prevents invalid enrollment requests, calculates grades and GPAs, and records important activities in a logging table.

The main goal of this project is to reduce manual work in the university registrar's office while improving the accuracy and consistency of academic records.

# Project Objectives

- Enforce student enrollment rules.
- Prevent students from enrolling in the same course twice.
- Prevent courses from exceeding their maximum capacity.
- Apply GPA requirements for 500-level courses.
- Validate and round student scores.
- Automatically calculate letter grades and GPAs.
- Maintain a record of important database activities.
- Generate reports for individual departments and all courses.
- Test the complete system using a registration day simulation.


# Project Structure

The `Assignment4` folder contains the following files:

```text
Assignment4/
│
├── 01_setup_and_baseline.sql
├── 02_functions.sql
├── 03_procedures.sql
├── 04_batch_and_reports.sql
├── 05_registration_day_test.sql
├── README.md
└── student_id_firstname_lastname_assignment4.pdf
```

## Project Phases

# Phase 0: Database Setup and Baseline

This phase prepares the database for the Registrar Module.

Main activities:
- Create the REGISTRAR_LOG table.
- Create the logging sequence.
- Run baseline queries to examine course capacity.
- Check existing student GPAs.
- Identify enrollments waiting for grades.

# Phase 1: Functions

This phase creates reusable functions for calculations and validations.

Functions developed:

1. fn_letter_grade  Converts scores into letter grades.
2. fn_student_name  Retrieves a student's full name.
3. fn_seats_left  Calculates available seats in a course.
4. fn_student_average  Calculates a student's average graded score.
5. fn_can_enroll  Checks whether a student is eligible to enroll.

# Phase 2: Procedures

This phase creates procedures that perform database operations.

Procedures developed:

1. pr_log_action Records system activities in REGISTRAR_LOG.
2. pr_round_score  Rounds scores to the nearest 0.5.
3. pr_enroll_student  Processes student enrollment requests.
4. pr_record_score  Validates, rounds, and records student scores.
5. pr_recalculate_gpa Recalculates and updates student GPAs.

# Phase 3: Batch Processing and Reports

This phase uses cursors to process multiple records and generate reports.

Procedures developed:

1. pr_recalculate_all_gpas Recalculates GPAs for Active students who have the required minimum number of graded courses.
2. pr_course_report Generates course reports containing course information, instructors, available seats, graded enrollment counts, average scores, and letter-grade distributions.

Cursor techniques used:
- Cursor FOR loops.
- Explicit cursors using OPEN, FETCH, and CLOSE.
- Parameterized cursors.
- CASE statements for grade distribution.

# Phase 4: Registration Day Integration Test

This phase tests the complete Registrar Module.

The integration test performs:
1. Test condition preparation.
2. Seven enrollment requests.
3. Four score-recording operations.
4. GPA recalculation for students 1001 and 1010.
5. Computer Science course reporting.
6. Logging and object validity verification.
7. ROLLBACK and database restoration verification.

The test uses ROLLBACK to ensure that the database returns to its original state after the simulation.

# Technologies Used

- Oracle Database
- Oracle PL/SQL
- SQL Developer
- SQL and PL/SQL cursors
- Functions and procedures
- Sequences
- DBMS_OUTPUT

# Installation and Execution

# 1. Clone the Repository

```bash
git clone <repository-url>
```

# 2. Open the Project

Open Oracle SQL Developer and connect to the Oracle database containing the student, course, and enrollment tables.

# 3. Execute SQL Scripts in Order

Run the scripts in the following order:

 1. 01_setup_and_baseline.sql
 2. 02_functions.sql
 3. 03_procedures.sql
 4. 04_batch_and_reports.sql
 5. 05_registration_day_test.sql

**Important:** Enable DBMS Output in SQL Developer to see messages printed by `DBMS_OUTPUT.PUT_LINE`.

Use F5 (Run Script) to execute the scripts and view their output.

## Testing and Verification

The project is tested using individual function and procedure tests as well as an integration test.

The tests verify:
- Valid and invalid enrollment requests.
- Duplicate enrollment prevention.
- Student status validation.
- Course capacity validation.
- GPA requirements for advanced courses.
- Score validation and rounding.
- Letter-grade assignment.
- GPA recalculation.
- Activity logging.
- Course reporting.
- Database restoration after ROLLBACK.

The actual test outputs and screenshots are documented in the accompanying PDF report.

# Learning Outcomes

Through this project, the following PL/SQL concepts are practiced:

- Creating and calling functions and procedures.
- Using `%TYPE` for column-based variables and parameters.
- Using IN, OUT, and IN OUT parameters.
- Working with explicit and parameterized cursors.
- Processing records using cursor FOR loops.
- Handling exceptions.
- Using SQL%ROWCOUNT.
- Using CASE statements.
- Creating and using database sequences.
- Implementing transaction management.
- Generating reports using DBMS_OUTPUT.


# Conclusion

The Registrar Module demonstrates how Oracle PL/SQL can be used to automate important university registration activities. By combining functions, procedures, cursors, logging, and transaction management, the system provides a structured way to validate enrollment requests, record scores, calculate GPAs, and generate academic reports.

The integration test brings the different components together and verifies that the system can handle both successful and rejected requests while preserving the original database records through rollback.
