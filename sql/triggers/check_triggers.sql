-- Check: all 5 triggers exist and are switched on.

SELECT trigger_name, triggering_event, table_name, status
FROM   user_triggers
ORDER  BY trigger_name;


