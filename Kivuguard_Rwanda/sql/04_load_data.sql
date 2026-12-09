-- =====================================================
-- PROJECT: KIVUGUARD RWANDA
-- FILE: 04_load_data.sql
-- PURPOSE: Initialize reference data
-- =====================================================

-- 1. USER ROLES

MERGE INTO roles r
USING (
    SELECT 'FISHERMAN' role_name,
           'Fishing activities and safety monitoring' description
    FROM dual
    UNION ALL
    SELECT 'OFFICER',
           'District fisheries monitoring and enforcement'
    FROM dual
    UNION ALL
    SELECT 'ADMIN',
           'System administration and configuration'
    FROM dual
) s
ON (r.role_name = s.role_name)
WHEN NOT MATCHED THEN
INSERT (role_name, description)
VALUES (s.role_name, s.description);


-- 2. LAKE KIVU DISTRICTS

MERGE INTO districts d
USING (
    SELECT 'Rubavu' district_name,
           -1.70 latitude, 29.25 longitude FROM dual
    UNION ALL
    SELECT 'Karongi', -2.06, 29.35 FROM dual
    UNION ALL
    SELECT 'Rusizi', -2.48, 28.90 FROM dual
    UNION ALL
    SELECT 'Rutsiro', -1.95, 29.32 FROM dual
    UNION ALL
    SELECT 'Nyamasheke', -2.32, 29.14 FROM dual
) s
ON (d.district_name = s.district_name)
WHEN NOT MATCHED THEN
INSERT (district_name, latitude, longitude)
VALUES (s.district_name, s.latitude, s.longitude);


-- 3. VIOLATION TYPES

MERGE INTO violation_types v
USING (
    SELECT 'Fishing without a valid license' violation_name,
           'HIGH' severity FROM dual
    UNION ALL
    SELECT 'Use of prohibited fishing nets', 'HIGH' FROM dual
    UNION ALL
    SELECT 'Fishing in restricted zones', 'HIGH' FROM dual
    UNION ALL
    SELECT 'Use of unregistered boat', 'MEDIUM' FROM dual
    UNION ALL
    SELECT 'Exceeding authorized catch quota', 'MEDIUM' FROM dual
    UNION ALL
    SELECT 'Fishing during official suspension', 'HIGH' FROM dual
) s
ON (v.violation_name = s.violation_name)
WHEN NOT MATCHED THEN
INSERT (violation_name, severity)
VALUES (s.violation_name, s.severity);


-- 4. FISH SPECIES

MERGE INTO fish_species f
USING (
    SELECT 'Lake Kivu Sardine' common_name,
           'Limnothrissa miodon' scientific_name
    FROM dual
    UNION ALL
    SELECT 'Nile Tilapia', 'Oreochromis niloticus'
    FROM dual
) s
ON (f.common_name = s.common_name)
WHEN NOT MATCHED THEN
INSERT (common_name, scientific_name)
VALUES (s.common_name, s.scientific_name);


COMMIT;


-- 5. VERIFY REFERENCE DATA

SELECT * FROM roles;

SELECT * FROM districts;

SELECT * FROM violation_types;

SELECT * FROM fish_species;


-- 6. SUMMARY

SELECT 'ROLES' AS category, COUNT(*) AS total
FROM roles
UNION ALL
SELECT 'DISTRICTS', COUNT(*) FROM districts
UNION ALL
SELECT 'VIOLATION TYPES', COUNT(*) FROM violation_types
UNION ALL
SELECT 'FISH SPECIES', COUNT(*) FROM fish_species;
