-- NTAIMS: Verify all foreign key constraints
-- Purpose: Confirm relationships between project tables.

SELECT
    table_name,
    constraint_name,
    constraint_type,
    status
FROM user_constraints
WHERE constraint_type = 'R'
ORDER BY table_name, constraint_name;