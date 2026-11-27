-- ============================================================
-- PHASE 5.2: PACKAGE MANAGEMENT
-- File: 07_package_management.sql
-- Author:[IRADUKUNDA Pacifique] ID:[29752]
-- ============================================================

SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100

-- ------------------------------------------------------------
-- 1. LIST FOUR PACKAGES, THEIR STATUS AND SOURCE LINE COUNTS
-- ------------------------------------------------------------

PROMPT
PROMPT ==========================================
PROMPT 1. PACKAGE STATUS AND SOURCE LINE COUNTS
PROMPT ==========================================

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


-- ------------------------------------------------------------
-- 2. SHOW PACKAGE DEPENDENCIES
-- ------------------------------------------------------------

PROMPT
PROMPT ==========================================
PROMPT 2. PACKAGE DEPENDENCIES
PROMPT ==========================================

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
AND type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY
    referenced_name,
    name,
    type;


-- ------------------------------------------------------------
-- 3. RECOMPILE REGISTRAR_PKG BODY
-- ------------------------------------------------------------

PROMPT
PROMPT ==========================================
PROMPT 3. RECOMPILE REGISTRAR_PKG BODY
PROMPT ==========================================

ALTER PACKAGE registrar_pkg COMPILE BODY;

PROMPT
PROMPT REGISTRAR_PKG STATUS AFTER RECOMPILATION:

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG'
  AND object_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY object_type;


-- ------------------------------------------------------------
-- 4. CHECK DEPENDENCIES ON OLD STANDALONE FUNCTIONS
-- ------------------------------------------------------------

PROMPT
PROMPT ==========================================
PROMPT 4. OLD STANDALONE FUNCTION DEPENDENCIES
PROMPT ==========================================

SELECT
    name AS dependent_object,
    type AS dependent_type,
    referenced_name,
    referenced_type
FROM user_dependencies
WHERE referenced_name IN (
    'FN_LETTER_GRADE',
    'FN_STUDENT_NAME',
    'FN_SEATS_LEFT',
    'FN_STUDENT_AVERAGE',
    'FN_CAN_ENROLL'
)
ORDER BY
    referenced_name,
    name;
-- ------------------------------------------------------------
-- 5. DROP OLD STANDALONE FUNCTIONS
-- ------------------------------------------------------------

PROMPT
PROMPT ==========================================
PROMPT 5. DROP OLD STANDALONE FUNCTIONS
PROMPT ==========================================

DROP FUNCTION fn_letter_grade;

DROP FUNCTION fn_student_name;

DROP FUNCTION fn_seats_left;

DROP FUNCTION fn_student_average;

DROP FUNCTION fn_can_enroll;


-- ------------------------------------------------------------
-- 6. FINAL USER_OBJECTS LIST
-- ------------------------------------------------------------

PROMPT
PROMPT ==========================================
PROMPT 6. FINAL DATABASE OBJECTS
PROMPT ==========================================

SELECT
    object_name,
    object_type,
    status
FROM user_objects
ORDER BY
    object_type,
    object_name;

PROMPT
PROMPT ==========================================
PROMPT PHASE 5.2 COMPLETED
PROMPT ==========================================
