set serveroutput on;

-- List all four packages
select
    object_name,
    object_type,
    status
from user_objects
where object_name in (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
order by object_name, object_type;

-- count source line
select
    name,
    type,
    count(*) as total_lines
from user_source
where name in (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
group by name, type
order by name, type;

-- checks package dependencies
select
    name,
    type,
    referenced_name,
    referenced_type
from user_dependencies
where referenced_name in (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG'
)
order by name;