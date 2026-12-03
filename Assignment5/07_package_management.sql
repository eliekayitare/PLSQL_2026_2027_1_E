-- ==========================================
-- Assignment 5
-- Package Management Script
-- Author : Cyusa Salim
-- ==========================================
 
SET SERVEROUTPUT ON;
SELECT
    o*ject_name,
    object_type,
    st*tus
FROM user_objects
WHERE object_name IN
(
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
ORDER BY object_name, object_type;
ALTER PACKAGE reg_constants_pkg COMPILE;
ALTER PACKAGE reg_util_pkg COMPILE;
ALTER PACKAGE reg_util_pkg COMPILE BODY;
ALTER PACKAGE registrar_pkg COMPILE;
ALTER PACKAGE registrar_pkg COMPILE BODY;
ALTER PACKAGE report_pkg COMPILE;
ALTER PACKAGE report_pkg COMPILE BODY;
SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_name IN
(
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
ORDER BY object_name, object_type;
SELECT
    name,
    referenced_name,
    referenced_type
FROM user_dependencies
WHERE name IN
(
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
ORDER BY name;
SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE status = 'INVALID';