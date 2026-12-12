-- ============================================================
-- Project: Global Commodity Price Prediction and Early Warning System
-- File: 60_view_price_data_for_administrator.sql
-- Author: Manzi Kevin
-- Purpose: Ensure VIEW_PRICE_DATA permission exists and is
--          assigned to the ADMINISTRATOR role.
--          Idempotent: safe to run more than once.
-- Connection: COMMODITY_PROJECT schema owner (or DBA)
-- ============================================================

-- 1. Ensure VIEW_PRICE_DATA exists in PERMISSIONS.

MERGE INTO permissions p
USING (
    SELECT
        'VIEW_PRICE_DATA'          AS permission_code,
        'View Price Data'          AS permission_name,
        'Allows viewing commodity price information and the dashboard.'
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

-- 2. Assign VIEW_PRICE_DATA to the ADMINISTRATOR role.

MERGE INTO role_permissions rp
USING (
    SELECT r.role_id, p.permission_id
    FROM roles r
    CROSS JOIN permissions p
    WHERE r.role_name    = 'ADMINISTRATOR'
      AND p.permission_code = 'VIEW_PRICE_DATA'
) src
ON (
    rp.role_id      = src.role_id
    AND rp.permission_id = src.permission_id
)
WHEN NOT MATCHED THEN
    INSERT (role_id, permission_id, granted_at, granted_by)
    VALUES (src.role_id, src.permission_id, SYSTIMESTAMP, NULL);

COMMIT;

-- 3. Verify.

SELECT
    r.role_name,
    p.permission_code,
    p.permission_name
FROM roles r
JOIN role_permissions rp ON r.role_id      = rp.role_id
JOIN permissions p       ON rp.permission_id = p.permission_id
WHERE r.role_name        = 'ADMINISTRATOR'
  AND p.permission_code  = 'VIEW_PRICE_DATA';
