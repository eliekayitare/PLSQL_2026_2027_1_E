
/*
===============================================================================
ASSIGNMENT 5: REGISTRAR MODULE 2.0 – PACKAGES
PHASE 5.2: PACKAGE MANAGEMENT

AUTHOR: Umwali Keza Kenia
STUDENT ID: 29079

PURPOSE:
Verify package compilation, dependencies, recompilation, and removal of
the previous standalone functions and procedures from Assignment 4.
===============================================================================
*/


/*
===============================================================================
STEP 5.2.1: PACKAGE STATUS AND SOURCE LINE COUNTS

PURPOSE:
Display the compilation status and source line count of all four packages.
===============================================================================
*/

/*
Test 1: Verify compilation status and source-line counts
for all four assignment packages using USER_OBJECTS and USER_SOURCE.
*/

SELECT
    o.object_name,
    o.object_type,
    o.status,
    COUNT(s.line) AS source_lines
FROM user_objects o
LEFT JOIN user_source s
    ON s.name = o.object_name
    AND s.type = o.object_type
WHERE o.object_type IN ('PACKAGE', 'PACKAGE BODY')
  AND o.object_name IN (
      'REG_CONSTANTS_PKG',
      'REG_UTIL_PKG',
      'REGISTRAR_PKG',
      'REPORT_PKG'
  )
GROUP BY
    o.object_name,
    o.object_type,
    o.status
ORDER BY
    o.object_name,
    o.object_type;


/*
===============================================================================
STEP 5.2.2: PACKAGE DEPENDENCY VERIFICATION

PURPOSE:
Identify dependencies on REG_CONSTANTS_PKG and REG_UTIL_PKG.
===============================================================================
*/

/*
Test 2: Verify package dependencies on REG_CONSTANTS_PKG
and REG_UTIL_PKG using USER_DEPENDENCIES.
*/

SELECT
    name AS dependent_object,
    type AS dependent_type,
    referenced_name,
    referenced_type
FROM user_dependencies
WHERE referenced_name IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG'
)
ORDER BY
    referenced_name,
    name,
    type;


/*
===============================================================================
STEP 5.2.3: PACKAGE BODY RECOMPILATION

PURPOSE:
Recompile the REGISTRAR_PKG body and verify its compilation status.
===============================================================================
*/

/*
Test 3: Recompile the REGISTRAR_PKG body and verify
that both its specification and body remain VALID.
*/

ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG'
  AND object_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY object_type;


/*
===============================================================================
STEP 5.2.4: IDENTIFICATION OF OLD STANDALONE ROUTINES

PURPOSE:
Identify the existing standalone functions and procedures from Assignment 4.
===============================================================================
*/

/*
Test 4: Identify existing standalone functions and procedures
from Assignment 4 before removing them.
*/

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY
    object_type,
    object_name;


/*
===============================================================================
STEP 5.2.5: VERIFICATION OF OLD ROUTINE DEPENDENCIES

PURPOSE:
Confirm that no package depends on the previous standalone routines.
===============================================================================
*/

/*
Test 5: Verify that no package depends on the previous
standalone functions and procedures from Assignment 4.
*/

SELECT
    name AS dependent_object,
    type AS dependent_type,
    referenced_name,
    referenced_type
FROM user_dependencies
WHERE referenced_name IN (
    'FN_CAN_ENROLL',
    'FN_LETTER_GRADE',
    'FN_SEATS_LEFT',
    'FN_STUDENT_AVERAGE',
    'FN_STUDENT_NAME',
    'PR_COURSE_REPORT',
    'PR_ENROLL_STUDENT',
    'PR_LOG_ACTION',
    'PR_RECALCULATE_ALL_GPAS',
    'PR_RECALCULATE_GPA',
    'PR_RECORD_SCORE',
    'PR_ROUND_SCORE'
)
AND type LIKE 'PACKAGE%'
ORDER BY
    name,
    referenced_name;


/*
===============================================================================
STEP 5.2.6: DROP OLD STANDALONE ROUTINES

PURPOSE:
Remove the standalone functions and procedures replaced by the packages.
===============================================================================
*/

/*
Test 6: Remove the previous standalone functions and procedures
after confirming that no packages depend on them.
*/

DROP FUNCTION fn_can_enroll;
DROP FUNCTION fn_letter_grade;
DROP FUNCTION fn_seats_left;
DROP FUNCTION fn_student_average;
DROP FUNCTION fn_student_name;

DROP PROCEDURE pr_course_report;
DROP PROCEDURE pr_enroll_student;
DROP PROCEDURE pr_log_action;
DROP PROCEDURE pr_recalculate_all_gpas;
DROP PROCEDURE pr_recalculate_gpa;
DROP PROCEDURE pr_record_score;
DROP PROCEDURE pr_round_score;


/*
===============================================================================
STEP 5.2.7: FINAL PACKAGE VERIFICATION

PURPOSE:
Confirm that all four packages remain valid and that the old standalone
functions and procedures have been removed.
===============================================================================
*/

/*
Test 7: Verify that all four packages remain VALID
and that the previous standalone routines have been removed.
*/

-- Query 1: Verify package specifications and bodies.

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_name IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
AND object_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY
    object_name,
    object_type;


-- Query 2: Verify removal of previous standalone routines.

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY
    object_type,
    object_name;


/*
===============================================================================
END OF PHASE 5.2: PACKAGE MANAGEMENT
===============================================================================
*/
