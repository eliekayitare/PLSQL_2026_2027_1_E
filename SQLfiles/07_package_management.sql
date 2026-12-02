

--  display settings 
SET SERVEROUTPUT ON
SET ECHO ON
SET LINESIZE 200
COLUMN object_name     FORMAT A20
COLUMN object_type     FORMAT A15
COLUMN name            FORMAT A20
COLUMN type            FORMAT A15
COLUMN referenced_name FORMAT A20
COLUMN referenced_type FORMAT A15

--   p5_mgmt_packages
-- 1) The four packages: spec + body, status, number of source lines
SELECT o.object_name,
       o.object_type,
       o.status,
       (SELECT COUNT(*)
        FROM   user_source s
        WHERE  s.name = o.object_name
        AND    s.type = o.object_type) AS source_lines
FROM   user_objects o
WHERE  o.object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG',
                         'REGISTRAR_PKG', 'REPORT_PKG')
ORDER  BY o.object_name, o.object_type;

--   p5_mgmt_dependencies =====
--  Who depends on reg_constants_pkg and reg_util_pkg?
SELECT name, type, referenced_name, referenced_type
FROM   user_dependencies
WHERE  referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
ORDER  BY referenced_name, name, type;

--  p5_mgmt_recompile

ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REGISTRAR_PKG';

--   p5_mgmt_retire_check
--  Which old Assignment 4 routines still exist?
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
AND    object_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME',
                       'FN_SEATS_LEFT', 'FN_STUDENT_AVERAGE',
                       'FN_CAN_ENROLL', 'PR_LOG_ACTION',
                       'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
                       'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA',
                       'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT');

-- 4b) Does any object still use them? (must be "no rows")
SELECT name, type, referenced_name, referenced_type
FROM   user_dependencies
WHERE  referenced_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME',
                           'FN_SEATS_LEFT', 'FN_STUDENT_AVERAGE',
                           'FN_CAN_ENROLL', 'PR_LOG_ACTION',
                           'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
                           'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA',
                           'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT');

-- screenshot p5_mgmt_retire_drop.png 
--  Drop each old routine that exists (DROP is DDL -> EXECUTE IMMEDIATE).
--     Only these exact A4 names are touched; nothing else is dropped.
DECLARE
    v_dropped NUMBER := 0;
BEGIN
    FOR r IN (SELECT object_name, object_type
              FROM   user_objects
              WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
              AND    object_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME',
                                     'FN_SEATS_LEFT', 'FN_STUDENT_AVERAGE',
                                     'FN_CAN_ENROLL', 'PR_LOG_ACTION',
                                     'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
                                     'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA',
                                     'PR_RECALCULATE_ALL_GPAS',
                                     'PR_COURSE_REPORT'))
    LOOP
        EXECUTE IMMEDIATE 'DROP ' || r.object_type || ' ' || r.object_name;
        DBMS_OUTPUT.PUT_LINE('Dropped ' || r.object_type || ' '
                             || r.object_name);
        v_dropped := v_dropped + 1;
    END LOOP;

    IF v_dropped = 0 THEN
        DBMS_OUTPUT.PUT_LINE('No Assignment 4 standalone routines found '
                             || '- nothing to drop.');
    END IF;
END;
/

-- 4d) Objects after retiring: only the packages should remain
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE', 'PACKAGE', 'PACKAGE BODY')
ORDER  BY object_type, object_name;