-- ============================================
-- Assignment 5 - Phase 5.2: Package management (DBA script)
-- Author : Obay Eljinaid Benoof Abbas | ID: 28801
-- ============================================
SET SERVEROUTPUT ON

-- 1. The four packages (specification and body) with status and source lines
SELECT o.object_name,
       o.object_type,
       o.status,
       (SELECT COUNT(*)
        FROM   user_source s
        WHERE  s.name = o.object_name
        AND    s.type = o.object_type) AS source_lines
FROM   user_objects o
WHERE  o.object_name IN ('REG_CONSTANTS_PKG','REG_UTIL_PKG',
                         'REGISTRAR_PKG','REPORT_PKG')
ORDER BY o.object_name, o.object_type;









-- 2. Which packages depend on reg_constants_pkg and reg_util_pkg
SELECT referenced_name AS depends_on,
       name            AS dependent_object,
       type            AS dependent_type
FROM   user_dependencies
WHERE  referenced_name IN ('REG_CONSTANTS_PKG','REG_UTIL_PKG')
AND    name IN ('REG_UTIL_PKG','REGISTRAR_PKG','REPORT_PKG')
ORDER BY referenced_name, name, type;





-- 3. Recompile the body of registrar_pkg and show that everything is still VALID
ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name IN ('REG_CONSTANTS_PKG','REG_UTIL_PKG',
                       'REGISTRAR_PKG','REPORT_PKG')
ORDER BY object_name, object_type;







-- 4a. No package may still use the old standalone objects (expected: no rows)
SELECT name AS package_name, referenced_name AS old_object
FROM   user_dependencies
WHERE  name IN ('REG_CONSTANTS_PKG','REG_UTIL_PKG','REGISTRAR_PKG','REPORT_PKG')
AND    referenced_name IN ('FN_CAN_ENROLL','FN_LETTER_GRADE','FN_SEATS_LEFT',
                           'FN_STUDENT_AVERAGE','FN_STUDENT_NAME',
                           'PR_COURSE_REPORT','PR_ENROLL_STUDENT','PR_LOG_ACTION',
                           'PR_RECALCULATE_ALL_GPAS','PR_RECALCULATE_GPA',
                           'PR_RECORD_SCORE','PR_ROUND_SCORE');

-- 4b. The old objects that will be dropped (expected: 12 rows)
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name IN ('FN_CAN_ENROLL','FN_LETTER_GRADE','FN_SEATS_LEFT',
                       'FN_STUDENT_AVERAGE','FN_STUDENT_NAME',
                       'PR_COURSE_REPORT','PR_ENROLL_STUDENT','PR_LOG_ACTION',
                       'PR_RECALCULATE_ALL_GPAS','PR_RECALCULATE_GPA',
                       'PR_RECORD_SCORE','PR_ROUND_SCORE')
ORDER BY object_type, object_name;




-- 5. Retire the old standalone Assignment 4 objects (only those that exist)
BEGIN
  FOR r IN (SELECT object_name, object_type
            FROM   user_objects
            WHERE  object_type IN ('FUNCTION','PROCEDURE')
            AND    object_name IN ('FN_CAN_ENROLL','FN_LETTER_GRADE','FN_SEATS_LEFT',
                                   'FN_STUDENT_AVERAGE','FN_STUDENT_NAME',
                                   'PR_COURSE_REPORT','PR_ENROLL_STUDENT','PR_LOG_ACTION',
                                   'PR_RECALCULATE_ALL_GPAS','PR_RECALCULATE_GPA',
                                   'PR_RECORD_SCORE','PR_ROUND_SCORE')) LOOP
    EXECUTE IMMEDIATE 'DROP ' || r.object_type || ' ' || r.object_name;
    DBMS_OUTPUT.PUT_LINE('Dropped ' || r.object_type || ' ' || r.object_name);
  END LOOP;
END;
/




-- 6. List the objects again
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION','PROCEDURE','PACKAGE','PACKAGE BODY')
ORDER BY object_type, object_name;