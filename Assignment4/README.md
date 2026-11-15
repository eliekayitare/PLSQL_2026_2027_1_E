# **NAME: SEBATWARE BONNY | ID: 28321 | ASSIGNMENT 4**

## **SETUP AND SQL BASELINE**

This project is organized into five sequential SQL scripts that build a complete, rule-enforcing PL/SQL module for the Registrar's Office:

1. `01_setup_and_baseline.sql`
2. `02_functions.sql`
3. `03_procedures.sql`
4. `04_batch_and_reports.sql`
5. `05_registration_day_test.sql`

## **DESIGN DECISION**

I designed `fn_can_enroll` to return `VARCHAR2` rather than `BOOLEAN` for two reasons:

1. First, returning a string allows the function to provide exact descriptive error messages ('COURSE FULL', 'GPA TOO LOW', etc.) rather than just a generic True/False, making debugging and user feedback much easier.
2. Second, and more importantly, up until Oracle 21c, SQL does not support the `BOOLEAN` data type natively. If I had used a `BOOLEAN` return type, calling `fn_can_enroll` from a `SELECT` statement would immediately cause an "inconsistent datatypes" error. Returning a `VARCHAR2` guarantees SQL compatibility.

## **GETTING ALL PROJECT OBJECTS**

To get all objects used in our project:

```
SELECT object_name, object_type, status
FROM user_objects
WHERE object_name IN (
    'FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT', 'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL',
    'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT', 'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA',
    'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT'
)
ORDER BY object_type, object_name;
```

The Registrar Module replaces hand-written INSERT and UPDATE statements with 5 functions and 7 procedures. The rules R1–R9 are now checked on every call, every change is logged with the user and time, and the caller decides when to COMMIT or ROLLBACK. All twelve objects compile and are VALID.

## **LESSONS LEARNED AND CHALLENGES**

Functions and procedures are stored and reusable when called. They played a key role in automating operations and preventing users from writing traditional queries, which require advanced knowledge.

This was a wonderful hands-on experience. It was challenging to implement because it covered previous topics and required combining knowledge of anonymous blocks, functions, and procedures. It was tough at the start, with many errors that required debugging and sometimes external assistance tools.

Other challenges encountered while running the scripts:

- `pr_course_report`**&#x20;initially failed:** It returned ORA-00904 "C"."DEPARTMENT_ID": invalid identifier. I used `DESCRIBE courses` and saw that the COURSE table has a `department` column, so I filtered using that column instead of joining DEPARTMENTS.
- **GPA_UPDATE initially showed 49, and student 1001's old GPA remained 3.54:** Explain what caused it and how you fixed it.
- **T11 was not logged initially (SCORE_REJECTED 1 instead of 2):** Explain the fix.
- **Enrollment count discrepancy:** My database had 70 enrollments instead of 75 because of class practice. I used to perform DDL operations without ROLLBACK, which I suspect caused my enrollment count to remain at 71 even after correction.