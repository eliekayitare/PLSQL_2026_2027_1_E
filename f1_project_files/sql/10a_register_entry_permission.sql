INSERT INTO role_permissions (action_code, role_id)
SELECT 'REGISTER_ENTRY', r.role_id
FROM roles r
WHERE r.role_name IN ('TEAM_SAFETY_OFFICER', 'FIA_ADMIN')
  AND NOT EXISTS (SELECT 1 FROM role_permissions p
                  WHERE p.action_code = 'REGISTER_ENTRY' AND p.role_id = r.role_id);

COMMIT;

SELECT p.action_code, r.role_name
FROM role_permissions p
JOIN roles r ON r.role_id = p.role_id
WHERE p.action_code = 'REGISTER_ENTRY'
ORDER BY r.role_name;
