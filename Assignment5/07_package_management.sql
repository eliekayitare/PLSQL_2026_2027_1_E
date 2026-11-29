

set serveroutput on


prompt PACKAGE STATUS AND LINE COUNTS


select o.object_name, o.object_type, o.status, count(s.line) as source_lines
from user_objects o
join user_source s on o.object_name = s.name and o.object_type = s.type
where o.object_name in ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
group by o.object_name, o.object_type, o.status
order by o.object_name, o.object_type;



prompt 2. PACKAGE DEPENDENCIES

select name as dependent_package, referenced_name as referenced_package, referenced_type
from user_dependencies
where referenced_name in ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG') and name in ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
order by name, referenced_name;


prompt 3. RECOMPILE REGISTRAR_PKG

alter package registrar_pkg compile body;

select object_name, object_type, status 
from user_objects 
where object_name = 'REGISTRAR_PKG';


prompt 4. RETIRING OLD STANDALONE OBJECTS

-- Checking for dependencies on old Assignment 4 objects.
select name as dependent_package, referenced_name as old_standalone_object
from user_dependencies
where type = 'PACKAGE BODY' 
  and referenced_name not in ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
  and referenced_type in ('FUNCTION', 'PROCEDURE');

prompt -> Dropping old objects from Assignment 4:
drop function FN_CAN_ENROLL;
drop function FN_LETTER_GRADE;
drop function FN_SEATS_LEFT;
drop function FN_STUDENT_AVERAGE;
drop function FN_STUDENT_NAME;

drop procedure PR_COURSE_REPORT;
drop procedure PR_ENROLL_STUDENT;
drop procedure PR_LOG_ACTION;
drop procedure PR_RECALCULATE_ALL_GPAS;
drop procedure PR_RECALCULATE_GPA;
drop procedure PR_RECORD_SCORE;
drop procedure PR_ROUND_SCORE;

drop function FUNC_EMPLOYEE_DETAILS;
drop function FUNC_GREETINGS;
drop procedure GET_STUDENTS;
drop procedure PROC_COURSE_STUDENT;
drop procedure PROC_DEPARTMENT_EMPLOYEES;
drop procedure PROC_EMPLOYEE_CATEGORY;
drop procedure PROC_EMPLOYEE_DETAILS;
drop procedure PROC_EVEN_ODD;
drop procedure PROC_GREETINGS;
drop procedure PROC_SQUARE_NUM;
drop procedure PROC_SQUARE_NUM2;
drop procedure PROC_SUB;
drop procedure PROC_SWAP_NUMBERS;

prompt -> List of USER_OBJECTS after dropping:
select object_name, object_type, status 
from user_objects 
where object_type in ('FUNCTION', 'PROCEDURE', 'PACKAGE', 'PACKAGE BODY')
  and object_name not like 'SYS_%' 
  and object_name not like 'DBMS_%'
order by object_type, object_name;