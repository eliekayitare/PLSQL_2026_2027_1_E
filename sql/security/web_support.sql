
-- What the new website pages need. Run ONCE as rwanda_phl_v2,
-- after the views, pkg_records and pkg_reports.


-- The admin manages reference data (crops). Role 1 = ADMIN.
INSERT INTO role_permissions VALUES (1, 'MANAGE_DATA');
COMMIT;

-- The dashboard shows the same summary totals as the chatbot
-- (read only, no farmer details), plus the category list for
-- the "add a crop" form.
GRANT SELECT ON v_ai_overview   TO phl_web_role;
GRANT SELECT ON v_ai_category   TO phl_web_role;
GRANT SELECT ON v_ai_crop       TO phl_web_role;
GRANT SELECT ON v_ai_province   TO phl_web_role;
GRANT SELECT ON v_ai_district   TO phl_web_role;
GRANT SELECT ON v_ai_stage      TO phl_web_role;
GRANT SELECT ON crop_categories TO phl_web_role;

-- Check
SELECT table_name, privilege FROM user_tab_privs
WHERE  grantee = 'PHL_WEB_ROLE' ORDER BY table_name;
