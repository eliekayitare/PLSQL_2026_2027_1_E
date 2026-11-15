# Assignment 4: The AUCA Registrar Module – Procedures and Functions

## Student Information

- **Student Name:** MUHIRE Daddy
- **Institution:** Adventist University of Central Africa (AUCA)
- **Course:** INSY 8311 – Database Development with PL/SQL
- **Assignment:** Assignment 4

## 1. Project Overview

This project focuses on developing an AUCA Registrar Module using Oracle PL/SQL. The purpose is to manage student registration and course enrollment, record student scores, calculate GPA, and generate reports.

The project uses stored functions, stored procedures, cursors, exception handling, and transaction control to implement the registrar's business rules.

## 2. Implementation Approach

The assignment was completed in five phases.

### Phase 0: Database Preparation

I prepared the database environment and created the required database objects, including the `REGISTRAR_LOG` table, to support the registrar module.

### Phase 1: Stored Functions

I implemented the required stored functions to perform calculations and retrieve information needed by the registrar module. These functions support tasks such as grade-related calculations, GPA calculation, score rounding, and checking available course seats.

### Phase 2: Stored Procedures

I created stored procedures to handle the main registrar operations, including student enrollment, recording scores, recalculating GPA, and recording activities in the log table.

### Phase 3: Batch Processing and Reports

I used cursors to process student and course information in batches. This phase supports GPA processing and the generation of course-related reports.

### Phase 4: Registration Day Integration Test

I performed the final integration test to check how the different functions and procedures work together. The test was used to verify registration operations and the enforcement of the registrar module's business rules.

## 3. Testing and Verification

I used Oracle Database tools to execute and verify the PL/SQL program.

The verification work covered:

- Database object creation.
- Stored function and procedure execution.
- Student enrollment operations.
- Score recording and validation.
- GPA calculation and recalculation.
- Cursor-based processing and reporting.
- Registration log records.
- Integration testing and transaction handling.

**Actual test results:** Add a short description of your observed results here, including any successful operations, rejected operations, and important output from your Registration Day test.

## 4. Challenges Encountered

During implementation, I encountered the following challenges:

- **Challenge 1:** [Ensuring the exact string matches for constraint conditions so they wouldn't reject legitimate log types during execution.]
- **How I solved it:** [Add indexing on frequently searched columns like student_id and course_id inside REGISTRAR_LOG to optimize performance as log volume grows.]

- **Challenge 2:** [Capturing old and new states correctly for logging score changes and GPA updates without running into aggregate function scoping issues.]
- **How I solved it:** [Implement more robust custom exception handling blocks across all procedures to capture unexpected system-level errors more cleanly.]

## 5. Lessons Learned

Through this assignment, I improved my understanding of:

- Creating and using stored functions and procedures in Oracle PL/SQL.
- Applying exception handling to manage errors.
- Using cursors to process multiple database records.
- Implementing business rules in database operations.
- Using transactions and rollback to manage database changes.
- Testing and verifying PL/SQL programs.

## 6. Conclusion

This assignment provided practical experience in developing a database application using Oracle PL/SQL. By completing the five phases, I gained experience working with functions, procedures, cursors, exception handling, GPA calculations, student enrollment, and transaction management.

The project helped me understand how PL/SQL can be used to implement database operations and business rules in a registrar system.