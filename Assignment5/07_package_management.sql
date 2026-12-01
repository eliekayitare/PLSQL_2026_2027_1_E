-- Assignment 5: Registrar Module 2.0
-- Phase 5.2: Package management
-- Author: Ghislaine Isimbi | ID: 28036

SET SERVEROUTPUT ON
SET VERIFY OFF
SET LINESIZE 160
SET PAGESIZE 50

-- N previews the retirement list. Y drops the listed routines.
DEFINE retire_old_routines = N

-- Use N to preview. Set to Y after reviewing the retirement list.
DEFINE retire_old_routines = N

COLUMN object_name     FORMAT A28
COLUMN object_type     FORMAT A14
COLUMN name            FORMAT A28
COLUMN type            FORMAT A14
COLUMN referenced_name FORMAT A28

PROMPT === Four packages: status and source lines ===

SELECT o.object_name,
       o.object_type,
       o.status,
       COUNT(s.line) AS source_lines
FROM user_objects o
LEFT JOIN user_source s
    ON s.name = o.object_name
   AND s.type = o.object_type
WHERE o.object_name IN (
    'REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG'
)
  AND o.object_type IN ('PACKAGE', 'PACKAGE BODY')
GROUP BY o.object_name, o.object_type, o.status
ORDER BY o.object_name, o.object_type;

PROMPT === Package dependencies on constants and utilities ===

SELECT name, type, referenced_name
FROM user_dependencies
WHERE type IN ('PACKAGE', 'PACKAGE BODY')
  AND referenced_owner = USER
  AND referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
ORDER BY name, type, referenced_name;

PROMPT === Recompile registrar package body ===

ALTER PACKAGE registrar_pkg COMPILE BODY;

SHOW ERRORS PACKAGE BODY registrar_pkg

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG'
  AND object_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY object_type;

PROMPT === Review enrollment helper seen in the installed procedure ===

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'FN_CAN_ENROLL'
  AND object_type = 'FUNCTION';

PROMPT === Check dependents and retire confirmed Assignment 4 routines ===

DECLARE
     v_targets SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST(
        'PR_RECALCULATE_ALL_GPAS',
        'PR_COURSE_REPORT',
        'PR_RECALCULATE_GPA',
        'PR_RECORD_SCORE',
        'PR_ENROLL_STUDENT',
        'PR_ROUND_SCORE',
        'PR_LOG_ACTION',
        'FN_CAN_ENROLL',
        'FN_LETTER_GRADE',
        'FN_STUDENT_NAME',
        'FN_SEATS_LEFT',
        'FN_STUDENT_AVERAGE'
    );

    v_external_dependents NUMBER := 0;
    v_valid_package_parts NUMBER;
BEGIN
    FOR dependency_row IN (
        SELECT DISTINCT name, type, referenced_name
        FROM user_dependencies
        WHERE referenced_owner = USER
          AND referenced_type IN ('FUNCTION', 'PROCEDURE')
          AND referenced_name IN (
              SELECT column_value FROM TABLE(v_targets)
          )
          AND (
              type NOT IN ('FUNCTION', 'PROCEDURE')
              OR name NOT IN (
                  SELECT column_value FROM TABLE(v_targets)
              )
          )
        ORDER BY name, type, referenced_name
    ) LOOP
        DBMS_OUTPUT.PUT_LINE(
            dependency_row.type || ' ' || dependency_row.name
            || ' depends on ' || dependency_row.referenced_name
        );
        v_external_dependents := v_external_dependents + 1;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        'Dependents outside the retirement list: ' || v_external_dependents
    );

    SELECT COUNT(*)
    INTO v_valid_package_parts
    FROM user_objects
    WHERE status = 'VALID'
      AND (
          (object_name = 'REG_CONSTANTS_PKG' AND object_type = 'PACKAGE')
          OR (
              object_name IN ('REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
              AND object_type IN ('PACKAGE', 'PACKAGE BODY')
          )
      );

    IF v_valid_package_parts <> 7 OR v_external_dependents > 0 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Retirement skipped. Review package status and dependencies above.'
        );
    ELSE
        FOR routine_row IN (
            SELECT object_name, object_type
            FROM user_objects
            WHERE object_type IN ('FUNCTION', 'PROCEDURE')
              AND object_name IN (
                  SELECT column_value FROM TABLE(v_targets)
              )
            ORDER BY CASE object_type WHEN 'PROCEDURE' THEN 1 ELSE 2 END,
                     object_name
        ) LOOP
            IF UPPER('&retire_old_routines') = 'Y' THEN
                EXECUTE IMMEDIATE 'DROP ' || routine_row.object_type || ' '
                                  || routine_row.object_name;
                DBMS_OUTPUT.PUT_LINE('Dropped ' || routine_row.object_name);
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'Would drop ' || routine_row.object_type || ' '
                    || routine_row.object_name
                );
            END IF;
        END LOOP;
    END IF;
END;
/

PROMPT === Final package and standalone routine status ===

SELECT object_name, object_type, status
FROM user_objects
WHERE (
    object_name IN (
        'REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG'
    )
    AND object_type IN ('PACKAGE', 'PACKAGE BODY')
)
OR object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;

UNDEFINE retire_old_routines
CLEAR COLUMNS