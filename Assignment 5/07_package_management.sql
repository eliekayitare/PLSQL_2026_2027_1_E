
-- ============================================================
-- AUCA REGISTRAR MODULE 2.0
-- ASSIGNMENT 5 - PHASE 5.2
-- FILE: 07_package_management.sql
-- PACKAGE MANAGEMENT
-- ============================================================

SET SERVEROUTPUT ON;
SET FEEDBACK ON;
SET VERIFY OFF;

PROMPT ============================================================
PROMPT PHASE 5.2 - PACKAGE MANAGEMENT
PROMPT ============================================================

-- ------------------------------------------------------------
-- 1. LIST FOUR PACKAGES AND THEIR STATUS
-- ------------------------------------------------------------

PROMPT
PROMPT 1. PACKAGE OBJECTS AND STATUS
PROMPT ------------------------------------------------------------

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_type IN ('PACKAGE', 'PACKAGE BODY')
  AND object_name IN (
      'REG_CONSTANTS_PKG',
      'REG_UTIL_PKG',
      'REGISTRAR_PKG',
      'REPORT_PKG'
  )
ORDER BY object_name, object_type;

-- ------------------------------------------------------------
-- 2. COUNT SOURCE LINES FOR EACH PACKAGE
-- ------------------------------------------------------------

PROMPT
PROMPT 2. PACKAGE SOURCE LINE COUNTS
PROMPT ------------------------------------------------------------

SELECT name AS package_name,
       type AS source_type,
       COUNT(*) AS source_lines
FROM user_source
WHERE name IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
GROUP BY name, type
ORDER BY name, type;

-- ------------------------------------------------------------
-- 3. SHOW PACKAGE DEPENDENCIES
-- ------------------------------------------------------------

PROMPT
PROMPT 3. PACKAGE DEPENDENCIES
PROMPT ------------------------------------------------------------

SELECT name AS dependent_object,
       type AS dependent_type,
       referenced_name,
       referenced_type
FROM user_dependencies
WHERE referenced_name IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG'
)
AND type LIKE 'PACKAGE%'
ORDER BY referenced_name, name;

-- ------------------------------------------------------------
-- 4. RECOMPILE REGISTRAR PACKAGE BODY
-- ------------------------------------------------------------

PROMPT
PROMPT 4. RECOMPILE REGISTRAR_PKG BODY
PROMPT ------------------------------------------------------------

ALTER PACKAGE registrar_pkg COMPILE BODY;

-- Verify package status

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG'
  AND object_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY object_type;

-- Check compilation errors

PROMPT
PROMPT REGISTRAR_PKG COMPILATION ERRORS
PROMPT ------------------------------------------------------------

SELECT name,
       type,
       line,
       position,
       text
FROM user_errors
WHERE name = 'REGISTRAR_PKG'
ORDER BY sequence;

-- ------------------------------------------------------------
-- 5. CHECK DEPENDENCIES OF OLD ASSIGNMENT 4 OBJECTS
-- ------------------------------------------------------------

PROMPT
PROMPT 5. OLD ASSIGNMENT 4 OBJECT DEPENDENCIES
PROMPT ------------------------------------------------------------

SELECT name AS dependent_object,
       type AS dependent_type,
       referenced_name AS old_object,
       referenced_type
FROM user_dependencies
WHERE referenced_name IN (
    'FN_LETTER_GRADE',
    'FN_STUDENT_NAME',
    'FN_SEATS_LEFT',
    'FN_STUDENT_AVERAGE',
    'FN_CAN_ENROLL',
    'PR_LOG_ACTION',
    'PR_ROUND_SCORE',
    'PR_ENROLL_STUDENT',
    'PR_RECORD_SCORE',
    'PR_RECALCULATE_GPA',
    'PR_RECALCULATE_ALL_GPAS',
    'PR_COURSE_REPORT'
)
AND type LIKE 'PACKAGE%'
ORDER BY referenced_name, name;

-- ------------------------------------------------------------
-- 6. SAFELY DROP OLD STANDALONE PROCEDURES AND FUNCTIONS
-- ------------------------------------------------------------

PROMPT
PROMPT 6. RETIRING OLD ASSIGNMENT 4 OBJECTS
PROMPT ------------------------------------------------------------

DECLARE
    v_package_dependencies NUMBER;

    PROCEDURE drop_old_object(
        p_object_name IN VARCHAR2,
        p_object_type IN VARCHAR2
    )
    IS
        v_count NUMBER;
    BEGIN
        SELECT COUNT(*)
        INTO v_count
        FROM user_objects
        WHERE object_name = p_object_name
          AND object_type = p_object_type;

        IF v_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE(
                p_object_name || ' does not exist - skipped.'
            );
        ELSE
            EXECUTE IMMEDIATE
                'DROP ' || p_object_type || ' ' || p_object_name;

            DBMS_OUTPUT.PUT_LINE(
                p_object_type || ' ' || p_object_name || ' dropped.'
            );
        END IF;
    END;

BEGIN
    SELECT COUNT(*)
    INTO v_package_dependencies
    FROM user_dependencies
    WHERE referenced_name IN (
        'FN_LETTER_GRADE',
        'FN_STUDENT_NAME',
        'FN_SEATS_LEFT',
        'FN_STUDENT_AVERAGE',
        'FN_CAN_ENROLL',
        'PR_LOG_ACTION',
        'PR_ROUND_SCORE',
        'PR_ENROLL_STUDENT',
        'PR_RECORD_SCORE',
        'PR_RECALCULATE_GPA',
        'PR_RECALCULATE_ALL_GPAS',
        'PR_COURSE_REPORT'
    )
    AND type LIKE 'PACKAGE%';

    IF v_package_dependencies > 0 THEN
        DBMS_OUTPUT.PUT_LINE(
            'DROP CANCELLED: Package dependencies still exist.'
        );
        DBMS_OUTPUT.PUT_LINE(
            'Review USER_DEPENDENCIES before retiring old objects.'
        );
    ELSE
        -- Drop procedures first
        drop_old_object('PR_COURSE_REPORT', 'PROCEDURE');
        drop_old_object('PR_RECALCULATE_ALL_GPAS', 'PROCEDURE');
        drop_old_object('PR_RECALCULATE_GPA', 'PROCEDURE');
        drop_old_object('PR_RECORD_SCORE', 'PROCEDURE');
        drop_old_object('PR_ENROLL_STUDENT', 'PROCEDURE');
        drop_old_object('PR_ROUND_SCORE', 'PROCEDURE');
        drop_old_object('PR_LOG_ACTION', 'PROCEDURE');

        -- Drop functions after procedures
        drop_old_object('FN_CAN_ENROLL', 'FUNCTION');
        drop_old_object('FN_STUDENT_AVERAGE', 'FUNCTION');
        drop_old_object('FN_SEATS_LEFT', 'FUNCTION');
        drop_old_object('FN_STUDENT_NAME', 'FUNCTION');
        drop_old_object('FN_LETTER_GRADE', 'FUNCTION');
    END IF;
END;
/

-- ------------------------------------------------------------
-- 7. LIST USER_OBJECTS AFTER RETIRING OLD OBJECTS
-- ------------------------------------------------------------

PROMPT
PROMPT 7. OBJECTS AFTER PACKAGE MANAGEMENT
PROMPT ------------------------------------------------------------

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_type IN (
    'PACKAGE',
    'PACKAGE BODY',
    'FUNCTION',
    'PROCEDURE'
)
ORDER BY object_type, object_name;

PROMPT
PROMPT ============================================================
PROMPT PHASE 5.2 PACKAGE MANAGEMENT COMPLETED
PROMPT ============================================================
