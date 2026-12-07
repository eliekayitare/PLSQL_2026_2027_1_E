-- Step 6A: Geography reference data from NISR RDHS 2025.
-- Codes and names checked in both individual survey files.
-- Run as HEHE_RW_PROJECT using F5.
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

BEGIN
    IF USER <> 'HEHE_RW' THEN
        RAISE_APPLICATION_ERROR(-20001, 'Connect as HEHE_RW first.');
    END IF;
END;
/

-- Insert the five province-level geographical units.
INSERT INTO provinces (province_id, province_name) VALUES (1, 'City of Kigali');
INSERT INTO provinces (province_id, province_name) VALUES (2, 'Southern Province');
INSERT INTO provinces (province_id, province_name) VALUES (3, 'Western Province');
INSERT INTO provinces (province_id, province_name) VALUES (4, 'Northern Province');
INSERT INTO provinces (province_id, province_name) VALUES (5, 'Eastern Province');

-- Insert all 30 districts with their original survey codes.
INSERT INTO districts (district_id, district_name, province_id) VALUES (11, 'Nyarugenge', 1);
INSERT INTO districts (district_id, district_name, province_id) VALUES (12, 'Gasabo', 1);
INSERT INTO districts (district_id, district_name, province_id) VALUES (13, 'Kicukiro', 1);
INSERT INTO districts (district_id, district_name, province_id) VALUES (21, 'Nyanza', 2);
INSERT INTO districts (district_id, district_name, province_id) VALUES (22, 'Gisagara', 2);
INSERT INTO districts (district_id, district_name, province_id) VALUES (23, 'Nyaruguru', 2);
INSERT INTO districts (district_id, district_name, province_id) VALUES (24, 'Huye', 2);
INSERT INTO districts (district_id, district_name, province_id) VALUES (25, 'Nyamagabe', 2);
INSERT INTO districts (district_id, district_name, province_id) VALUES (26, 'Ruhango', 2);
INSERT INTO districts (district_id, district_name, province_id) VALUES (27, 'Muhanga', 2);
INSERT INTO districts (district_id, district_name, province_id) VALUES (28, 'Kamonyi', 2);
INSERT INTO districts (district_id, district_name, province_id) VALUES (31, 'Karongi', 3);
INSERT INTO districts (district_id, district_name, province_id) VALUES (32, 'Rutsiro', 3);
INSERT INTO districts (district_id, district_name, province_id) VALUES (33, 'Rubavu', 3);
INSERT INTO districts (district_id, district_name, province_id) VALUES (34, 'Nyabihu', 3);
INSERT INTO districts (district_id, district_name, province_id) VALUES (35, 'Ngororero', 3);
INSERT INTO districts (district_id, district_name, province_id) VALUES (36, 'Rusizi', 3);
INSERT INTO districts (district_id, district_name, province_id) VALUES (37, 'Nyamasheke', 3);
INSERT INTO districts (district_id, district_name, province_id) VALUES (41, 'Rulindo', 4);
INSERT INTO districts (district_id, district_name, province_id) VALUES (42, 'Gakenke', 4);
INSERT INTO districts (district_id, district_name, province_id) VALUES (43, 'Musanze', 4);
INSERT INTO districts (district_id, district_name, province_id) VALUES (44, 'Burera', 4);
INSERT INTO districts (district_id, district_name, province_id) VALUES (45, 'Gicumbi', 4);
INSERT INTO districts (district_id, district_name, province_id) VALUES (51, 'Rwamagana', 5);
INSERT INTO districts (district_id, district_name, province_id) VALUES (52, 'Nyagatare', 5);
INSERT INTO districts (district_id, district_name, province_id) VALUES (53, 'Gatsibo', 5);
INSERT INTO districts (district_id, district_name, province_id) VALUES (54, 'Kayonza', 5);
INSERT INTO districts (district_id, district_name, province_id) VALUES (55, 'Kirehe', 5);
INSERT INTO districts (district_id, district_name, province_id) VALUES (56, 'Ngoma', 5);
INSERT INTO districts (district_id, district_name, province_id) VALUES (57, 'Bugesera', 5);

COMMIT;

-- Verify the number of provinces and districts.
SELECT COUNT(*) AS total_provinces FROM provinces;
SELECT COUNT(*) AS total_districts FROM districts;

SELECT p.province_name, COUNT(d.district_id) AS district_count
FROM provinces p JOIN districts d ON p.province_id = d.province_id
GROUP BY p.province_id, p.province_name
ORDER BY p.province_id;
