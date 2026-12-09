
-- ============================================================
-- Project: Global Commodity Price Prediction and Early Warning System
-- File: 46_create_admin_alert_threshold_permission.sql
-- Author: MANZI KEVIN
-- Purpose: Create Administrator role and alert threshold permission
-- ============================================================

-- 1. Create the Administrator role if it does not exist.

MERGE INTO ROLES r
USING (
    SELECT
        'ADMINISTRATOR' AS role_name,
        'Manage project administration and commodity price alert thresholds.'
            AS role_description
    FROM dual
) src
ON (UPPER(r.role_name) = src.role_name)
WHEN NOT MATCHED THEN
    INSERT (role_name, role_description, created_at)
    VALUES (src.role_name, src.role_description, SYSTIMESTAMP);

-- 2. Create the threshold-management permission if it does not exist.

MERGE INTO PERMISSIONS p
USING (
    SELECT
        'MANAGE_ALERT_THRESHOLDS' AS permission_code,
        'Manage Alert Thresholds' AS permission_name,
        'Create and manage commodity price alert threshold configurations.'
            AS permission_description
    FROM dual
) src
ON (p.permission_code = src.permission_code)
WHEN NOT MATCHED THEN
    INSERT (
        permission_code,
        permission_name,
        permission_description,
        created_at
    )
    VALUES (
        src.permission_code,
        src.permission_name,
        src.permission_description,
        SYSTIMESTAMP
    );

-- 3. Grant the permission to the Administrator role.

MERGE INTO ROLE_PERMISSIONS rp
USING (
    SELECT r.role_id, p.permission_id
    FROM ROLES r
    CROSS JOIN PERMISSIONS p
    WHERE r.role_name = 'ADMINISTRATOR'
      AND p.permission_code = 'MANAGE_ALERT_THRESHOLDS'
) src
ON (
    rp.role_id = src.role_id
    AND rp.permission_id = src.permission_id
)
WHEN NOT MATCHED THEN
    INSERT (role_id, permission_id, granted_at, granted_by)
    VALUES (src.role_id, src.permission_id, SYSTIMESTAMP, NULL);

COMMIT;

-- 4. Verify the role and permission.

SELECT
    r.role_id,
    r.role_name,
    p.permission_id,
    p.permission_code,
    p.permission_name
FROM ROLES r
JOIN ROLE_PERMISSIONS rp
    ON r.role_id = rp.role_id
JOIN PERMISSIONS p
    ON rp.permission_id = p.permission_id
WHERE r.role_name = 'ADMINISTRATOR'
  AND p.permission_code = 'MANAGE_ALERT_THRESHOLDS';
