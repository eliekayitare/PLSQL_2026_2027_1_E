-- ============================================================
-- RWANDA AGROCONNECT
-- File: 02_agro_seed_data.sql
-- Purpose: Insert application roles and agricultural products
-- ============================================================

-- ------------------------------------------------------------
-- 1. APPLICATION ROLES
-- ------------------------------------------------------------

INSERT INTO AGRO_ROLES (ROLE_NAME, DESCRIPTION)
VALUES (
    'FARMER',
    'Explores agricultural markets and receives market recommendations.'
);

INSERT INTO AGRO_ROLES (ROLE_NAME, DESCRIPTION)
VALUES (
    'AGRICULTURE_OFFICER',
    'Monitors agricultural market information and data quality.'
);

INSERT INTO AGRO_ROLES (ROLE_NAME, DESCRIPTION)
VALUES (
    'ADMINISTRATOR',
    'Manages users, system configuration and application data.'
);

-- ------------------------------------------------------------
-- 2. AGRICULTURAL PRODUCTS
-- All prices are represented in RWF per KG.
-- ------------------------------------------------------------

INSERT INTO AGRO_PRODUCTS
    (PRODUCT_NAME, PRODUCT_CODE, UNIT_OF_MEASURE, CURRENCY, DESCRIPTION, IS_ACTIVE)
VALUES
    ('Bananas', 'bananas', 'KG', 'RWF',
     'Bananas measured per kilogram.', 'Y');

INSERT INTO AGRO_PRODUCTS
    (PRODUCT_NAME, PRODUCT_CODE, UNIT_OF_MEASURE, CURRENCY, DESCRIPTION, IS_ACTIVE)
VALUES
    ('Beans', 'beans', 'KG', 'RWF',
     'Beans measured per kilogram.', 'Y');

INSERT INTO AGRO_PRODUCTS
    (PRODUCT_NAME, PRODUCT_CODE, UNIT_OF_MEASURE, CURRENCY, DESCRIPTION, IS_ACTIVE)
VALUES
    ('Cabbage', 'cabbage', 'KG', 'RWF',
     'Cabbage measured per kilogram.', 'Y');

INSERT INTO AGRO_PRODUCTS
    (PRODUCT_NAME, PRODUCT_CODE, UNIT_OF_MEASURE, CURRENCY, DESCRIPTION, IS_ACTIVE)
VALUES
    ('Cassava', 'cassava', 'KG', 'RWF',
     'Cassava measured per kilogram.', 'Y');

INSERT INTO AGRO_PRODUCTS
    (PRODUCT_NAME, PRODUCT_CODE, UNIT_OF_MEASURE, CURRENCY, DESCRIPTION, IS_ACTIVE)
VALUES
    ('Cassava Flour', 'cassava_flour', 'KG', 'RWF',
     'Cassava flour measured per kilogram.', 'Y');

INSERT INTO AGRO_PRODUCTS
    (PRODUCT_NAME, PRODUCT_CODE, UNIT_OF_MEASURE, CURRENCY, DESCRIPTION, IS_ACTIVE)
VALUES
    ('Cassava Leaves', 'cassava_leaves', 'KG', 'RWF',
     'Cassava leaves measured per kilogram.', 'Y');

INSERT INTO AGRO_PRODUCTS
    (PRODUCT_NAME, PRODUCT_CODE, UNIT_OF_MEASURE, CURRENCY, DESCRIPTION, IS_ACTIVE)
VALUES
    ('Maize', 'maize', 'KG', 'RWF',
     'Maize measured per kilogram.', 'Y');

INSERT INTO AGRO_PRODUCTS
    (PRODUCT_NAME, PRODUCT_CODE, UNIT_OF_MEASURE, CURRENCY, DESCRIPTION, IS_ACTIVE)
VALUES
    ('Maize FAO', 'maize_fao', 'KG', 'RWF',
     'Maize FAO price series measured per kilogram.', 'Y');

INSERT INTO AGRO_PRODUCTS
    (PRODUCT_NAME, PRODUCT_CODE, UNIT_OF_MEASURE, CURRENCY, DESCRIPTION, IS_ACTIVE)
VALUES
    ('Maize Flour', 'maize_flour', 'KG', 'RWF',
     'Maize flour measured per kilogram.', 'Y');

INSERT INTO AGRO_PRODUCTS
    (PRODUCT_NAME, PRODUCT_CODE, UNIT_OF_MEASURE, CURRENCY, DESCRIPTION, IS_ACTIVE)
VALUES
    ('Beef', 'meat_beef', 'KG', 'RWF',
     'Beef measured per kilogram.', 'Y');

INSERT INTO AGRO_PRODUCTS
    (PRODUCT_NAME, PRODUCT_CODE, UNIT_OF_MEASURE, CURRENCY, DESCRIPTION, IS_ACTIVE)
VALUES
    ('Potatoes', 'potatoes', 'KG', 'RWF',
     'Potatoes measured per kilogram.', 'Y');

INSERT INTO AGRO_PRODUCTS
    (PRODUCT_NAME, PRODUCT_CODE, UNIT_OF_MEASURE, CURRENCY, DESCRIPTION, IS_ACTIVE)
VALUES
    ('Rice', 'rice', 'KG', 'RWF',
     'Rice measured per kilogram.', 'Y');

INSERT INTO AGRO_PRODUCTS
    (PRODUCT_NAME, PRODUCT_CODE, UNIT_OF_MEASURE, CURRENCY, DESCRIPTION, IS_ACTIVE)
VALUES
    ('Sorghum', 'sorghum', 'KG', 'RWF',
     'Sorghum measured per kilogram.', 'Y');

COMMIT;

-- End of seed data script.
