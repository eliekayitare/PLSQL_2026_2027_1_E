
-- ============================================================
-- INSY 8311 - Assignment 5
-- Phase 6: Package Management
-- Student: Isaro Rubagumya Roxane
-- Student ID: 28762
-- ============================================================

SET SERVEROUTPUT ON;

-- ============================================================
-- 1. CHECK PACKAGE STATUS
-- ============================================================

PROMPT
PROMPT ===== PACKAGE STATUS =====

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY object_name, object_type;


-- ============================================================
-- 2. CHECK PACKAGE SOURCE LINE COUNTS
-- ============================================================

PROMPT
PROMPT ===== PACKAGE SOURCE LINE COUNTS =====

SELECT name AS package_name,
       type AS source_type,
       COUNT(*) AS total_lines
FROM user_source
WHERE type IN ('PACKAGE', 'PACKAGE BODY')
  AND name IN (
      'REG_CONSTANTS_PKG',
      'REG_UTIL_PKG',
      'REGISTRAR_PKG',
      'REPORT_PKG'
  )
GROUP BY name, type
ORDER BY name, type;


-- ============================================================
-- 3. CHECK PACKAGE DEPENDENCIES
-- ============================================================

PROMPT
PROMPT ===== PACKAGE DEPENDENCIES =====

SELECT name AS dependent_object,
       type AS dependent_type,
       referenced_name,
       referenced_type
FROM user_dependencies
WHERE name IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
ORDER BY name, type, referenced_name;


-- ============================================================
-- 4. RECOMPILE REGISTRAR PACKAGE BODY
-- ============================================================

PROMPT
PROMPT ===== RECOMPILE REGISTRAR PACKAGE BODY =====

ALTER PACKAGE registrar_pkg COMPILE BODY;


-- ============================================================
-- 5. VERIFY REGISTRAR PACKAGE BODY
-- ============================================================

PROMPT
PROMPT ===== REGISTRAR PACKAGE BODY STATUS =====

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG'
ORDER BY object_type;


-- ============================================================
-- 6. INSPECT OLD STANDALONE OBJECTS
-- ============================================================

PROMPT
PROMPT ===== OLD STANDALONE OBJECTS =====

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;


-- ============================================================
-- 7. CHECK DEPENDENCIES ON OLD ASSIGNMENT 4 OBJECTS
-- ============================================================

PROMPT
PROMPT ===== OLD ASSIGNMENT 4 DEPENDENCY CHECK =====

SELECT name AS dependent_object,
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
ORDER BY referenced_name, name;



-- ============================================================
-- 8. REMOVE OLD ASSIGNMENT 4 PROCEDURES
-- Drop only when the procedure exists.
-- ============================================================

PROMPT
PROMPT ===== REMOVING OLD ASSIGNMENT 4 PROCEDURES =====

BEGIN
    FOR obj IN (
        SELECT object_name
        FROM user_objects
        WHERE object_type = 'PROCEDURE'
        AND object_name IN (
            'PR_RECALCULATE_ALL_GPAS',
            'PR_ENROLL_STUDENT',
            'PR_RECORD_SCORE',
            'PR_COURSE_REPORT',
            'PR_RECALCULATE_GPA',
            'PR_LOG_ACTION',
            'PR_ROUND_SCORE'
        )
    )
    LOOP
        EXECUTE IMMEDIATE 'DROP PROCEDURE ' || obj.object_name;
        DBMS_OUTPUT.PUT_LINE('Dropped procedure: ' || obj.object_name);
    END LOOP;
END;
/

-- ============================================================
-- 9. REMOVE OLD ASSIGNMENT 4 FUNCTIONS
-- Drop only when the function exists.
-- ============================================================

PROMPT
PROMPT ===== REMOVING OLD ASSIGNMENT 4 FUNCTIONS =====

BEGIN
    FOR obj IN (
        SELECT object_name
        FROM user_objects
        WHERE object_type = 'FUNCTION'
        AND object_name IN (
            'FN_CAN_ENROLL',
            'FN_LETTER_GRADE',
            'FN_SEATS_LEFT',
            'FN_STUDENT_AVERAGE',
            'FN_STUDENT_NAME'
        )
    )
    LOOP
        EXECUTE IMMEDIATE 'DROP FUNCTION ' || obj.object_name;
        DBMS_OUTPUT.PUT_LINE('Dropped function: ' || obj.object_name);
    END LOOP;
END;
/



-- ============================================================
-- 10. VERIFY FINAL PACKAGE STATUS
-- ============================================================

PROMPT
PROMPT ===== FINAL PACKAGE STATUS =====

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY object_name, object_type;


-- ============================================================
-- 11. LIST REMAINING STANDALONE OBJECTS
-- These unrelated objects are intentionally retained.
-- ============================================================

PROMPT
PROMPT ===== REMAINING STANDALONE OBJECTS =====

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;


-- ============================================================
-- 12. FINAL CHECK: NO OLD ASSIGNMENT 4 OBJECTS REMAIN
-- ============================================================

PROMPT
PROMPT ===== OLD ASSIGNMENT 4 OBJECT CHECK =====

SELECT object_name,
       object_type
FROM user_objects
WHERE object_name IN (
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
ORDER BY object_type, object_name;

