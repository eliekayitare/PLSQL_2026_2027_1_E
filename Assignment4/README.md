--=============================================================================================
--                   NAME: SEBATWARE BONNY ID: 28321 ASSIGNMENT 4
--                               SETUP AND SQL BASELINE
--=============================================================================================

-- PHASE 0: SETUP AND SQL BASELINE





-- for Helpers and Functions
I designed fn_can_enroll to return VARCHAR2 rather than BOOLEAN for two reasons. 
1. First, returning a string allows the function to provide exact descriptive error messages ('COURSE FULL', 'GPA TOO LOW', etc.) rather than just a generic True/False, making debugging and user feedback much easier. 
2. Second, and more importantly, up until Oracle 21c, SQL does not support the BOOLEAN data type natively. If I had used a BOOLEAN return type, calling fn_can_enroll from a SELECT statement would immediately crash with an "inconsistent datatypes" error. Returning a VARCHAR2 guarantees SQL compatibility.


To get all objects used in our project
SELECT object_name, object_type, status
FROM user_objects
WHERE object_name IN (
    'FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT', 'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL', 
    'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT', 'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA', 
    'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT'
)
ORDER BY object_type, object_name;

