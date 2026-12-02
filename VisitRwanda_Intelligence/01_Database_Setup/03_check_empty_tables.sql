-- Check why these two tables are empty

SELECT * FROM TOURISM_ACTIVITY;

SELECT * FROM VISITOR_CATEGORY;

-- Check their table structures
DESC TOURISM_ACTIVITY;

DESC VISITOR_CATEGORY;
-- Check foreign keys referencing the two empty tables

SELECT
    c.table_name,
    c.constraint_name,
    c.r_constraint_name
FROM user_constraints c
WHERE c.constraint_type = 'R'
AND c.r_constraint_name IN (
    SELECT constraint_name
    FROM user_constraints
    WHERE table_name IN (
        'TOURISM_ACTIVITY',
        'VISITOR_CATEGORY'
    )
);