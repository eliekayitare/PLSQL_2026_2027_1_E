# AUCA Registrar Module --- Assignment 4

**Course:** INSY 8311 --- Database Development with PL/SQL\
**Student Name:** Mugabe Alexis\
**Student ID:** 20251SEN154\
**Database:** Oracle XEPDB1\
**Project:** AUCA Registrar Module

------------------------------------------------------------------------

## 1. Project Overview

The AUCA Registrar Module is a database development project implemented
using Oracle PL/SQL. It focuses on managing student enrollment,
recording academic scores, calculating student GPAs, generating course
reports, and maintaining an audit trail of database activities.

The project uses PL/SQL functions and procedures to organize database
operations, apply business rules, handle exceptions, and maintain data
consistency.

## 2. Project Structure

  -----------------------------------------------------------------------
  File                                Description
  ----------------------------------- -----------------------------------
  `01_setup_and_baseline.sql`         Creates the audit table and
                                      sequence and executes three
                                      baseline queries.

  `02_functions.sql`                  Creates five read-only helper
                                      functions.

  `03_procedures.sql`                 Implements logging, score rounding,
                                      enrollment, score recording, and
                                      GPA procedures.

  `04_batch_and_reports.sql`          Implements batch GPA recalculation
                                      and course reporting procedures.

  `05_registration_day_test.sql`      Runs the registration-day
                                      integration scenario and rolls back
                                      its data changes.
  -----------------------------------------------------------------------

## 3. Database Requirements

The following tables and sequence must already exist in the correct
Oracle schema.

**STUDENTS:** `STUDENT_ID`, `FIRST_NAME`, `LAST_NAME`, `STATUS`, `GPA`

**COURSES:** `COURSE_ID`, `COURSE_CODE`, `COURSE_NAME`, `MAX_STUDENTS`,
`INSTRUCTOR`, `DEPARTMENT`

**ENROLLMENTS:** `ENROLLMENT_ID`, `STUDENT_ID`, `COURSE_ID`,
`ENROLLMENT_DATE`, `STATUS`, `SCORE`, `GRADE`

**Required sequence:** `ENROLLMENT_SEQ`

### Schema verification

Run these commands in SQL Developer or SQL\*Plus before executing the
project:

``` sql
DESC students;
DESC courses;
DESC enrollments;

SELECT sequence_name
FROM user_sequences
ORDER BY sequence_name;
```

Confirm that the actual columns match the names used in the scripts. Pay
particular attention to the `INSTRUCTOR` and `DEPARTMENT` columns in
`COURSES`, and confirm that `ENROLLMENT_SEQ` exists.

If the schema uses different column names, update the relevant
references consistently. Do not run an assumed version against the
graded schema.

## 4. Installation and Execution

Connect to the correct Oracle database using the `XEPDB1` service and
the appropriate schema.

Execute the scripts individually, in this order:

1.  `01_setup_and_baseline.sql`
2.  `02_functions.sql`
3.  `03_procedures.sql`
4.  `04_batch_and_reports.sql`
5.  `05_registration_day_test.sql`

Check the output after each script before proceeding.

### Compilation verification

After creating the database objects, execute:

``` sql
SHOW ERRORS;

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_name LIKE 'FN\_%' ESCAPE '\'
   OR object_name LIKE 'PR\_%' ESCAPE '\'
ORDER BY object_type, object_name;
```

Verify the compilation status and resolve any errors before running the
integration tests.

## 5. Implementation and Design Decisions

### 5.1 Enrollment validation

The `fn_can_enroll` function returns `VARCHAR2` instead of a simple
Boolean result. This allows the enrollment process to provide a specific
reason when a student cannot register.

Possible reasons include:

-   `ALREADY ENROLLED`
-   `GPA TOO LOW`
-   `STUDENT NOT ACTIVE`
-   `COURSE FULL`
-   `STUDENT NOT FOUND`
-   `COURSE NOT FOUND`

### 5.2 Separation of responsibilities

Helper functions are designed to read and evaluate database information.
Procedures handle data changes and audit inserts. This separation makes
the project easier to understand, maintain, and test.

### 5.3 Centralized audit logging

The `pr_log_action` procedure provides a centralized mechanism for
recording database activities. This avoids repeating audit-logging code
across different procedures.

### 5.4 Score rounding

The `pr_round_score` procedure uses:

``` sql
ROUND(score * 2) / 2
```

This rounds a score to the nearest 0.5.

### 5.5 Transaction management

The procedures and functions do not independently execute `COMMIT` or
`ROLLBACK`. Transaction control is left to the calling program or user,
allowing multiple operations to be managed as one transaction.

## 6. Testing and Verification

The integration test script is designed to verify successful enrollment,
rejected enrollment scenarios, score recording, GPA recalculation, audit
logging, and batch processing.

  -----------------------------------------------------------------------
  Test                    Expected Result         Actual Result
  ----------------------- ----------------------- -----------------------
  T1                      Enrolled                Pending

  T2                      Rejected: ALREADY       Pending
                          ENROLLED                

  T3                      Rejected: GPA TOO LOW   Pending

  T4                      Rejected: STUDENT NOT   Pending
                          ACTIVE                  

  T5                      Rejected: COURSE FULL   Pending

  T6                      Rejected: STUDENT NOT   Pending
                          FOUND                   

  T7                      Rejected: COURSE NOT    Pending
                          FOUND                   

  T8                      Score saved: 87.5 (B)   Pending

  T9                      Score saved: 91 (A)     Pending

  T10                     Rejected, score         Pending
                          unchanged               

  T11                     Rejected, enrollment    Pending
                          not found               

  T12                     GPA: 3.80 → 3.57        Pending

  T13                     GPA: 2.80 → 3.05        Pending

  T14                     ENROLL: 1,              Pending
                          ENROLL_REJECTED: 6,     
                          SCORE: 2,               
                          SCORE_REJECTED: 2,      
                          GPA_UPDATE: 2           

  T15                     75 enrollments, no test Pending
                          log rows                
  -----------------------------------------------------------------------

**Testing note:** Replace each `Pending` entry with the actual result
from your Oracle database. Include relevant screenshots as evidence. Do
not report a test as successful unless the output confirms the expected
result.

## 7. Lessons Learned and Challenges

Complete this section after implementing and testing the project.
Describe your own experience and understanding of:

1.  **Parameter modes:** How `IN`, `OUT`, and `IN OUT` parameters pass
    information between procedures and their callers.
2.  **Cursor loops:** How cursor loops retrieve and process multiple
    database records.
3.  **SQL%ROWCOUNT:** How it identifies the number of rows affected by
    SQL statements.
4.  **Exception handling:** How PL/SQL exceptions identify and handle
    database errors.
5.  **Function calls from SQL:** How functions can be used in SQL
    statements to retrieve calculated values.
6.  **Transaction control:** Why `COMMIT` and `ROLLBACK` must be managed
    appropriately.
7.  **Audit logging:** How audit records help track database activities.

### Challenges encountered

Record the actual compilation or execution errors experienced and
explain how each was resolved.

  Challenge / Error   Cause             Solution
  ------------------- ----------------- -----------------
  To be completed     To be completed   To be completed

## 8. Project Conclusion

The AUCA Registrar Module demonstrates the application of Oracle PL/SQL
in developing a structured database management solution.

Through procedures, functions, exception handling, cursor processing,
transaction management, and audit logging, the project addresses
registrar operations involving student enrollment, academic scores, GPA
calculations, and course reporting.

The implementation and testing results will provide practical evidence
of how PL/SQL supports organized database operations.

------------------------------------------------------------------------

**AUCA --- INSY 8311**\
**Database Development with PL/SQL**\
**Assignment 4 --- Mugabe Alexis**
