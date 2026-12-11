-- PHDS APPLICATION USER ROLES
-- Based on the original project proposal

MERGE INTO user_roles r
USING (
    SELECT
        'DATA_CLERK' AS role_name,
        'Submits weekly confirmed cases, recoveries and deaths for their health facility.' AS description
    FROM dual

    UNION ALL

    SELECT
        'EPIDEMIOLOGIST',
        'Monitors outbreak alerts, analyzes disease incidence and approves emergency supply allocations.'
    FROM dual

    UNION ALL

    SELECT
        'ADMIN',
        'Manages health facilities, verifies user credentials and audits data imports.'
    FROM dual
) s
ON (r.role_name = s.role_name)

WHEN NOT MATCHED THEN
    INSERT (role_name, description)
    VALUES (s.role_name, s.description);

COMMIT;

-- Verify application roles

SELECT role_id, role_name, description
FROM user_roles
ORDER BY role_id;