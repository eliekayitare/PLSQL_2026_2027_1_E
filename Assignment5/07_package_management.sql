-- file: 07_package_management.sql
-- phase 5: dba package inspection, recompilation, and standalone cleanup (INSY 8311)
--
-- purpose: inspects package objects, dependencies, recompiles registrar_pkg body,
--          and drops retired standalone assignment 4 objects
-- author:  ONDO ABESSOLO Diamant Anthony | id: 26237

set serveroutput on;

-- 1. inspect the four packages (spec and body), status, and line counts
select
    o.object_name,
    o.object_type,
    o.status,
    count(s.line) as source_lines
from
    user_objects o
left join
    user_source s
       on o.object_name = s.name
      and o.object_type = s.type
where
    o.object_name in (
        'REG_CONSTANTS_PKG',
        'REG_UTIL_PKG',
        'REGISTRAR_PKG',
        'REPORT_PKG'
    )
    and o.object_type in ('PACKAGE', 'PACKAGE BODY')
group by
    o.object_name,
    o.object_type,
    o.status
order by
    o.object_name,
    o.object_type;

-- 2. check dependencies on reg_constants_pkg and reg_util_pkg
select
    name,
    type,
    referenced_name,
    referenced_type,
    dependency_type
from
    user_dependencies
where
    referenced_name in ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
order by
    referenced_name,
    type,
    name;

-- 3. recompile registrar_pkg body and confirm valid status
alter package registrar_pkg compile body;

select
    object_name,
    object_type,
    status
from
    user_objects
where
    object_name = 'REGISTRAR_PKG'
order by
    object_type;

-- 4. inspect dependencies on old standalone objects before dropping
select
    referenced_name,
    referenced_type,
    name as dependent_name,
    type as dependent_type
from
    user_dependencies
where
    referenced_name in (
        'FN_CALCULATE_GPA',
        'FN_CAN_ENROLL',
        'FN_LETTER_GRADE',
        'FN_ROUND_SCORE',
        'FN_SEATS_LEFT',
        'FN_STUDENT_AVERAGE',
        'FN_STUDENT_NAME',
        'PR_COURSE_REPORT',
        'PR_COURSE_ROSTER_REPORT',
        'PR_ENROLL_STUDENT',
        'PR_LOG_ACTION',
        'PR_RECALCULATE_ALL_GPAS',
        'PR_RECALCULATE_GPA',
        'PR_RECORD_SCORE',
        'PR_REFRESH_GPA',
        'PR_ROUND_SCORE',
        'PR_STUDENT_TRANSCRIPT',
        'PR_UPDATE_SCORE'
    )
    and name not in (
        'REG_CONSTANTS_PKG',
        'REG_UTIL_PKG',
        'REGISTRAR_PKG',
        'REPORT_PKG'
    )
order by
    referenced_name,
    name;

-- 5. drop old standalone registrar functions and procedures
drop function fn_calculate_gpa;
drop function fn_can_enroll;
drop function fn_letter_grade;
drop function fn_round_score;
drop function fn_seats_left;
drop function fn_student_average;
drop function fn_student_name;

drop procedure pr_course_report;
drop procedure pr_course_roster_report;
drop procedure pr_enroll_student;
drop procedure pr_log_action;
drop procedure pr_recalculate_all_gpas;
drop procedure pr_recalculate_gpa;
drop procedure pr_record_score;
drop procedure pr_refresh_gpa;
drop procedure pr_round_score;
drop procedure pr_student_transcript;
drop procedure pr_update_score;

-- 6. check user_objects after cleanup
select
    object_name,
    object_type,
    status
from
    user_objects
where
    object_type in ('FUNCTION', 'PROCEDURE', 'PACKAGE', 'PACKAGE BODY')
    and object_name in (
        'REG_CONSTANTS_PKG',
        'REG_UTIL_PKG',
        'REGISTRAR_PKG',
        'REPORT_PKG',
        'FN_CALCULATE_GPA',
        'FN_CAN_ENROLL',
        'FN_LETTER_GRADE',
        'FN_ROUND_SCORE',
        'FN_SEATS_LEFT',
        'FN_STUDENT_AVERAGE',
        'FN_STUDENT_NAME',
        'PR_COURSE_REPORT',
        'PR_COURSE_ROSTER_REPORT',
        'PR_ENROLL_STUDENT',
        'PR_LOG_ACTION',
        'PR_RECALCULATE_ALL_GPAS',
        'PR_RECALCULATE_GPA',
        'PR_RECORD_SCORE',
        'PR_REFRESH_GPA',
        'PR_ROUND_SCORE',
        'PR_STUDENT_TRANSCRIPT',
        'PR_UPDATE_SCORE'
    )
order by
    object_type,
    object_name;