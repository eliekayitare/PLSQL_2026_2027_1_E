-- Step 1: Display package objects, compilation status and source line counts

select o.object_name,
       o.object_type,
       o.status,
       count(s.line) as source_lines
from user_objects o
left join user_source s
    on o.object_name = s.name
    and o.object_type = s.type
where o.object_type in ('PACKAGE', 'PACKAGE BODY')
and o.object_name in (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
group by o.object_name, o.object_type, o.status
order by o.object_name, o.object_type;


-- Step 2: Display packages that depend on reg_constants_pkg and reg_util_pkg

select name as dependent_package,
       referenced_name as referenced_package,
       type
from user_dependencies
where referenced_type = 'PACKAGE'
and referenced_name in (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG'
)
and type in ('PACKAGE', 'PACKAGE BODY')
order by referenced_name, name, type;


-- Step 3: Recompile registrar_pkg package body

alter package registrar_pkg compile body;

-- Verify that the package specification and body remain valid
select object_name, object_type, status
from user_objects
where object_name = 'REGISTRAR_PKG'
and object_type in ('PACKAGE', 'PACKAGE BODY')
order by object_type;


-- Step 4: Check whether any package depends on old standalone routines

select name as dependent_object,
       type as dependent_type,
       referenced_name as old_object,
       referenced_type
from user_dependencies
where referenced_type in ('FUNCTION', 'PROCEDURE')
and type in ('PACKAGE', 'PACKAGE BODY')
order by referenced_name, name;


-- Step 5: Identify standalone functions and procedures from Assignment 4

select object_name, object_type, status
from user_objects
where object_type in ('FUNCTION', 'PROCEDURE')
order by object_type, object_name;

-- Step 6: Drop old standalone routines replaced by Assignment 5 packages

-- Drop old standalone functions
drop function fn_letter_grade;
drop function fn_student_name;
drop function fn_student_average;
drop function fn_seats_left;
drop function fn_can_enroll;


-- Drop old standalone procedures
drop procedure pr_log_action;
drop procedure pr_round_score;
drop procedure pr_enroll_student;
drop procedure pr_record_score;
drop procedure pr_recalculate_gpa;
drop procedure pr_recalculate_all_gpas;
drop procedure pr_course_report;