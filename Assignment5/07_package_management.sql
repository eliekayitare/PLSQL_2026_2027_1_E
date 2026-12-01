-- ===========================================
-- ASSIGNMENT 5: PACKAGE MANAGEMENT
-- Step 1: List the four packages and their status
-- ===========================================

SELECT
    o.object_name,
    o.object_type,
    o.status,
    COUNT(s.line) AS source_lines
FROM user_objects o
LEFT JOIN user_source s
    ON o.object_name = s.name
    AND o.object_type = s.type
WHERE o.object_type IN ('PACKAGE', 'PACKAGE BODY')
  AND o.object_name IN (
      'REG_CONSTANTS_PKG',
      'REG_UTIL_PKG',
      'REGISTRAR_PKG',
      'REPORT_PKG'
  )
GROUP BY o.object_name, o.object_type, o.status
ORDER BY o.object_name, o.object_type;