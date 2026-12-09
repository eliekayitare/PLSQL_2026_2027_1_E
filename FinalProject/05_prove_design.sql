-- 05_prove_design.sql
-- Purpose: Prove the database design (tables, constraints) exists in Oracle.

SELECT table_name, constraint_name, constraint_type
FROM user_constraints
WHERE table_name IN ('DISTRICTS', 'ROLES', 'FARMERS', 'LAND_PARCELS', 'AGRO_DEALER_HUBS', 'OFFICERS', 'INPUTS', 'INVENTORY', 'DISTRIBUTIONS', 'AUDIT_LOG', 'ALERTS')
ORDER BY table_name, constraint_type;



