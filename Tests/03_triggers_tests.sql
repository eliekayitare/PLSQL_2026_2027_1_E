SELECT trigger_name, status FROM user_triggers 
WHERE trigger_name = 'TRG_AUDIT_ALL_CHANGES';
-- Expected: ENABLED