
-- The owner decides exactly
-- what each role may touch. Nothing else is allowed: no table
-- can be changed directly, only through the packages, which
-- check the rules first.
-- 

-- Website: run the packages + read the two drop-down lists
GRANT EXECUTE ON pkg_users   TO phl_web_role;
GRANT EXECUTE ON pkg_records TO phl_web_role;
GRANT EXECUTE ON pkg_reports TO phl_web_role;
GRANT SELECT  ON districts   TO phl_web_role;
GRANT SELECT  ON crops       TO phl_web_role;

-- Chatbot: read the summary views only (no farmer details)
GRANT SELECT ON v_ai_overview TO phl_ai_role;
GRANT SELECT ON v_ai_category TO phl_ai_role;
GRANT SELECT ON v_ai_crop     TO phl_ai_role;
GRANT SELECT ON v_ai_province TO phl_ai_role;
GRANT SELECT ON v_ai_district TO phl_ai_role;
GRANT SELECT ON v_ai_stage    TO phl_ai_role;

-- Check: who may do what
SELECT grantee, table_name, privilege
FROM   user_tab_privs
WHERE  grantee IN ('PHL_WEB_ROLE', 'PHL_AI_ROLE')
ORDER  BY grantee, table_name;
