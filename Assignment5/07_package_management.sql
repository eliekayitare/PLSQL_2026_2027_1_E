-- ===========================================
-- PHASE 5.2: Package management script (for the database administrator)
-- Purpose : lists the four packages and their dependencies, recompiles registrar_pkg
--           and retires the old standalone Assignment 4 functions and procedures
-- Note    : DROP is DDL and commits implicitly; this script is not part of the test transaction
-- Author  : Hirwa Imanzi Kelly | ID: 29567
-- ===========================================
set serveroutput on size unlimited

-- 1. the four packages: specification and body, with status and source lines
select o.object_name,
       o.object_type,
       o.status,
       (select count(*)
        from   user_source s
        where  s.name = o.object_name
        and    s.type = o.object_type)  as source_lines
from   user_objects o
where  o.object_type in ('PACKAGE', 'PACKAGE BODY')
and    o.object_name in ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
order by o.object_name, o.object_type;

-- 2. which packages depend on reg_constants_pkg and reg_util_pkg
--    (a body always depends on its own specification, so that self-reference is left out)
select referenced_name as depends_on,
       name            as dependent,
       type            as dependent_type
from   user_dependencies
where  referenced_name in ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
and    referenced_type = 'PACKAGE'
and    type in ('PACKAGE', 'PACKAGE BODY')
and    name <> referenced_name
order by referenced_name, name, type;

-- 3. recompile the body of registrar_pkg and show that everything is still VALID
alter package registrar_pkg compile body;

select object_name, object_type, status,
       to_char(last_ddl_time, 'HH24:MI:SS') as last_compiled
from   user_objects
where  object_type in ('PACKAGE', 'PACKAGE BODY')
and    object_name in ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
order by object_name, object_type;

-- 4a. does any package still use the old standalone objects? (no rows expected)
select name as package_name, type, referenced_name, referenced_type
from   user_dependencies
where  type in ('PACKAGE', 'PACKAGE BODY')
and    referenced_type in ('FUNCTION', 'PROCEDURE')
and    referenced_name in ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT', 'FN_STUDENT_AVERAGE',
                           'FN_CAN_ENROLL', 'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
                           'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA', 'PR_RECALCULATE_ALL_GPAS',
                           'PR_COURSE_REPORT')
order by name, referenced_name;

-- 4b. the old standalone objects that exist before the drop
select object_type, object_name, status
from   user_objects
where  object_type in ('FUNCTION', 'PROCEDURE')
and    object_name in ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT', 'FN_STUDENT_AVERAGE',
                       'FN_CAN_ENROLL', 'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
                       'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA', 'PR_RECALCULATE_ALL_GPAS',
                       'PR_COURSE_REPORT')
order by object_type, object_name;

-- 4c. drop them, but only when no package uses them; each object is found in USER_OBJECTS
--     first, so the block also runs cleanly on a database that never had them
declare
    v_dependents number;
    v_dropped    number := 0;
begin
    select count(*)
    into   v_dependents
    from   user_dependencies
    where  type in ('PACKAGE', 'PACKAGE BODY')
    and    referenced_type in ('FUNCTION', 'PROCEDURE')
    and    referenced_name in ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT', 'FN_STUDENT_AVERAGE',
                               'FN_CAN_ENROLL', 'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
                               'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA', 'PR_RECALCULATE_ALL_GPAS',
                               'PR_COURSE_REPORT');

    if v_dependents > 0 then
        dbms_output.put_line('Stopped: ' || v_dependents || ' package reference(s) still use the old objects');
        return;
    end if;

    -- procedures first, then functions
    for r in (select object_type, object_name
              from   user_objects
              where  object_type in ('FUNCTION', 'PROCEDURE')
              and    object_name in ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT', 'FN_STUDENT_AVERAGE',
                                     'FN_CAN_ENROLL', 'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
                                     'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA', 'PR_RECALCULATE_ALL_GPAS',
                                     'PR_COURSE_REPORT')
              order by object_type desc, object_name) loop
        execute immediate 'drop ' || r.object_type || ' ' || r.object_name;
        dbms_output.put_line('Dropped ' || r.object_type || ' ' || r.object_name);
        v_dropped := v_dropped + 1;
    end loop;

    if v_dropped = 0 then
        dbms_output.put_line('No old standalone objects found: nothing to drop');
    end if;
end;
/

-- 4d. everything that is left
select object_type, object_name, status
from   user_objects
where  object_type in ('FUNCTION', 'PROCEDURE', 'PACKAGE', 'PACKAGE BODY')
order by object_type, object_name;


alter package reg_util_pkg compile specification;

select object_name, object_type, status
from   user_objects
where  object_type in ('PACKAGE', 'PACKAGE BODY')
and    object_name in ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
order by object_name, object_type;

alter package reg_util_pkg compile;
alter package registrar_pkg compile;
alter package report_pkg compile;
