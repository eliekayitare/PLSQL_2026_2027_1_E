-- =========================================
-- Phase 5.2: Package Management
-- Student: Ikaze Regis | ID: 28757
-- =========================================
set serveroutput on;

-- 1. List the 4 packages and their line counts
prompt =========================================
prompt 1. PACKAGES IN THE SCHEMA
prompt =========================================
select o.object_name, 
       o.object_type, 
       o.status,
       count(s.line) as line_count
from user_objects o
left join user_source s on o.object_name = s.name and o.object_type = s.type
where o.object_name in ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
group by o.object_name, o.object_type, o.status
order by o.object_name, o.object_type;

-- 2. Show dependencies on reg_constants_pkg and reg_util_pkg
prompt =========================================
prompt 2. PACKAGE DEPENDENCIES
prompt =========================================
select name, referenced_name, referenced_type
from user_dependencies
where referenced_name in ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
and name in ('REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
order by name, referenced_name;

-- 3. Recompile registrar_pkg body and show it is VALID
prompt =========================================
prompt 3. RECOMPILING registrar_pkg BODY
prompt =========================================
alter package registrar_pkg compile body;

select object_name, object_type, status
from user_objects
where object_name = 'REGISTRAR_PKG'
order by object_type;

-- 4. Check if any packages still depend on old standalone functions
prompt =========================================
prompt 4. CHECKING FOR DEPENDENCIES ON OLD FUNCTIONS
prompt =========================================
select name, referenced_name, referenced_type
from user_dependencies
where referenced_name in (
 'FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT', 
 'FN_AVG_SCORE', 'FN_CALC_GPA', 
 'PR_LOG_ACTION', 'PR_ENROLL_STUDENT', 
 'PR_RECORD_SCORE', 'PR_REFRESH_GPA', 'PR_REFRESH_GPAS', 'PR_COURSE_REPORT'
)
order by name;

-- 5. Drop the old standalone functions and procedures
prompt =========================================
prompt 5. DROPPING OLD STANDALONE OBJECTS
prompt =========================================
begin
 -- Drop old functions
 for f in (select object_name from user_objects where object_type = 'FUNCTION' 
           and object_name in ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT', 'FN_AVG_SCORE', 'FN_CALC_GPA')) loop
  execute immediate 'drop function ' || f.object_name;
  dbms_output.put_line('Dropped function: ' || f.object_name);
 end loop;
 
 -- Drop old procedures
 for p in (select object_name from user_objects where object_type = 'PROCEDURE' 
           and object_name in ('PR_LOG_ACTION', 'PR_ENROLL_STUDENT', 'PR_RECORD_SCORE', 
                               'PR_REFRESH_GPA', 'PR_REFRESH_GPAS', 'PR_COURSE_REPORT')) loop
  execute immediate 'drop procedure ' || p.object_name;
  dbms_output.put_line('Dropped procedure: ' || p.object_name);
 end loop;
end;
/

-- 6. List remaining user objects
prompt =========================================
prompt 6. FINAL OBJECT LIST
prompt =========================================
select object_name, object_type, status
from user_objects
where object_type in ('FUNCTION', 'PROCEDURE', 'PACKAGE', 'PACKAGE BODY')
and object_name not like 'SYS_%'
order by object_type, object_name;