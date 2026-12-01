SET SERVEROUTPUT ON;

SELECT o.object_name,
       o.object_type,
       o.status,
       (SELECT COUNT(*)
        FROM   user_source s
        WHERE  s.name = o.object_name
        AND    s.type = o.object_type)  AS source_lines
FROM user_objects o
WHERE o.object_type IN ('PACKAGE', 'PACKAGE BODY')
AND   o.object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
ORDER BY o.object_name, o.object_type;

SELECT referenced_name AS depends_on,
       name            AS dependent_object,
       type            AS dependent_type
FROM user_dependencies
WHERE referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
AND   type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY referenced_name, name, type;

ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG'
ORDER BY object_type;

SELECT name            AS package_object,
       type,
       referenced_name AS old_standalone_object,
       referenced_type
FROM user_dependencies
WHERE referenced_type IN ('FUNCTION', 'PROCEDURE')
AND   referenced_name IN ('FN_CAN_ENROLL', 'FN_LETTER_GRADE', 'FN_SEATS_LEFT',
                          'FN_STUDENT_AVERAGE', 'FN_STUDENT_NAME',
                          'PR_COURSE_REPORT', 'PR_ENROLL_STUDENT', 'PR_LOG_ACTION',
                          'PR_RECALCULATE_ALL_GPAS', 'PR_RECALCULATE_GPA',
                          'PR_RECORD_SCORE', 'PR_ROUND_SCORE')
AND   type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY name, referenced_name;

DECLARE
    v_dependents NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO   v_dependents
    FROM   user_dependencies
    WHERE  referenced_type IN ('FUNCTION', 'PROCEDURE')
    AND    referenced_name IN ('FN_CAN_ENROLL', 'FN_LETTER_GRADE', 'FN_SEATS_LEFT',
                               'FN_STUDENT_AVERAGE', 'FN_STUDENT_NAME',
                               'PR_COURSE_REPORT', 'PR_ENROLL_STUDENT', 'PR_LOG_ACTION',
                               'PR_RECALCULATE_ALL_GPAS', 'PR_RECALCULATE_GPA',
                               'PR_RECORD_SCORE', 'PR_ROUND_SCORE')
    AND    type IN ('PACKAGE', 'PACKAGE BODY');

    IF v_dependents > 0 THEN
        DBMS_OUTPUT.PUT_LINE('STOP: a package still uses an old object - nothing was dropped.');
    ELSE
        FOR rec IN (SELECT object_name, object_type
                    FROM   user_objects
                    WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
                    AND    object_name IN ('FN_CAN_ENROLL', 'FN_LETTER_GRADE', 'FN_SEATS_LEFT',
                                           'FN_STUDENT_AVERAGE', 'FN_STUDENT_NAME',
                                           'PR_COURSE_REPORT', 'PR_ENROLL_STUDENT', 'PR_LOG_ACTION',
                                           'PR_RECALCULATE_ALL_GPAS', 'PR_RECALCULATE_GPA',
                                           'PR_RECORD_SCORE', 'PR_ROUND_SCORE')
                    ORDER  BY object_type, object_name)
        LOOP
            EXECUTE IMMEDIATE 'DROP ' || rec.object_type || ' ' || rec.object_name;
            DBMS_OUTPUT.PUT_LINE('Dropped ' || rec.object_type || ' ' || rec.object_name);
        END LOOP;
    END IF;
END;
/

SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE', 'PACKAGE', 'PACKAGE BODY')
ORDER BY object_type, object_name;
