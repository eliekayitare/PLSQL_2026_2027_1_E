-- ============================================================
-- Project: Global Commodity Price Prediction and Early Warning System
-- File: 47_add_data_loading_permission.sql
-- Author: MANZI KEVIN
-- Purpose: Add permission for controlled historical data loading
-- ============================================================

SET DEFINE OFF;

-- 1. Create the data-loading permission if it does not exist.

MERGE INTO permissions p
USING (
    SELECT
        'LOAD_PRICE_DATA' AS permission_code,
        'Load Price Data' AS permission_name,
        'Allows authorized users to load and process historical price data.'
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

-- 2. Assign the permission to the ADMINISTRATOR role.

MERGE INTO role_permissions rp
USING (
    SELECT
        r.role_id,
        p.permission_id
    FROM roles r
    CROSS JOIN permissions p
    WHERE r.role_name = 'ADMINISTRATOR'
      AND p.permission_code = 'LOAD_PRICE_DATA'
) src
ON (
    rp.role_id = src.role_id
    AND rp.permission_id = src.permission_id
)

WHEN NOT MATCHED THEN
    INSERT (
        role_id,
        permission_id,
        granted_at,
        granted_by
    )
    VALUES (
        src.role_id,
        src.permission_id,
        SYSTIMESTAMP,
        NULL
    );

COMMIT;

-- 3. Verify the permission assignment.

SELECT
    r.role_name,
    p.permission_code,
    p.permission_name
FROM roles r
JOIN role_permissions rp
    ON r.role_id = rp.role_id
JOIN permissions p
    ON rp.permission_id = p.permission_id
WHERE p.permission_code = 'LOAD_PRICE_DATA';