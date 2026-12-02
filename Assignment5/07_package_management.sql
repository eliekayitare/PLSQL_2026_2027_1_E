-- ==========================================
-- FILE: 07_package_management.sql
-- ==========================================
SET SERVEROUTPUT ON

PROMPT ===== 1. LIST PACKAGES, STATUS, AND SOURCE LINES =====
SELECT o.object_name, o.object_type, o.status,
       (SELECT COUNT(*) FROM user_source s WHERE s.name=o.object_name AND s.type=o.object_type) source_lines
FROM user_objects o
WHERE o.object_type IN ('PACKAGE','PACKAGE BODY')
  AND o.object_name IN ('REG_CONSTANTS_PKG','REG_UTIL_PKG','REGISTRAR_PKG','REPORT_PKG')
ORDER BY o.object_name, o.object_type;

PROMPT ===== 2. SHOW DEPENDENCIES ON CONSTANTS AND UTIL PACKAGES =====
SELECT name, referenced_name, referenced_type
FROM user_dependencies
WHERE referenced_name IN ('REG_CONSTANTS_PKG','REG_UTIL_PKG')
ORDER BY name;

PROMPT ===== 3. RECOMPILE REGISTRAR_PKG BODY =====
ALTER PACKAGE registrar_pkg COMPILE BODY;
SELECT object_name, object_type, status FROM user_objects WHERE object_name='REGISTRAR_PKG';

PROMPT ===== 4. CHECK FOR OLD STANDALONE OBJECTS (TO DROP) =====
SELECT * FROM user_dependencies WHERE referenced_type IN ('FUNCTION','PROCEDURE');
-- (If you had standalone Assignment 4 functions, you would DROP them here. 
-- Since we started fresh, there are none to drop.)

PROMPT ===== 5. LIST REMAINING OBJECTS =====
SELECT object_name, object_type, status FROM user_objects
WHERE object_type IN ('FUNCTION','PROCEDURE','PACKAGE','PACKAGE BODY')
ORDER BY object_type, object_name;