

-- 1. The staging table: the 22 CSV columns the project uses
CREATE TABLE raw_harvest (
    id            VARCHAR2(50),    -- row number in the CSV
    segment_id    VARCHAR2(50),    -- survey area
    s1q1          VARCHAR2(100),   -- province
    s1q2          VARCHAR2(100),   -- district
    s1q6          VARCHAR2(50),    -- farmer number
    s2q1          VARCHAR2(50),    -- plot number
    s2q2          VARCHAR2(50),    -- plot area (m2)
    s2q4          VARCHAR2(100),   -- crop
    cropcategory  VARCHAR2(100),   -- crop category
    s2q19_1       VARCHAR2(50),    -- harvest unit (Kg, Pieces ...)
    s2q21         VARCHAR2(50),    -- plot harvest
    s2q22         VARCHAR2(50),    -- crop harvest
    s2q26         VARCHAR2(50),    -- sold
    s2q29         VARCHAR2(50),    -- household use
    s2q36         VARCHAR2(50),    -- stored
    s2q39         VARCHAR2(50),    -- total post-harvest loss
    s2q45         VARCHAR2(50),    -- harvesting loss (separate)
    s2q46         VARCHAR2(50),    -- loss: transport
    s2q47         VARCHAR2(50),    -- loss: storage
    s2q48         VARCHAR2(50),    -- loss: processing
    s2q49         VARCHAR2(50),    -- loss: packaging
    s2q50         VARCHAR2(50)     -- loss: sales
);




-- 2. Check: the survey has 35,584 rows
SELECT COUNT(*) AS raw_rows FROM raw_harvest;

-- 3. Eight demo rows, each with ONE problem, to show in the
--    demo that the pipeline catches every kind of bad row.
INSERT INTO raw_harvest VALUES ('900001','99999','Kigali',NULL,'1','1','500',
  'Maize','Maize','Kg','100','100','50','30','10','10','0','2','3','5','0','0');
INSERT INTO raw_harvest VALUES ('900002','99999','Kigali','Gasabo','2','1','500',
  'Maize','Maize','Kg',NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL);
INSERT INTO raw_harvest VALUES ('900003','99999','Kigali','Gasabo','3','1','500',
  'Maize','Maize','Kg','100','abc','50','30','10','10','0','2','3','5','0','0');
INSERT INTO raw_harvest VALUES ('900004','99999','Kigali','Gasabo','4','1','500',
  'Maize','Maize','Bundle/Bulk','100','100','50','30','10','10','0','2','3','5','0','0');
INSERT INTO raw_harvest VALUES ('900005','99999','Kigali','Gasabo','5','1','0',
  'Maize','Maize','Kg','100','100','50','30','10','10','0','2','3','5','0','0');
INSERT INTO raw_harvest VALUES ('900006','99999','Kigali','Gasabo','6','1','500',
  'Maize','Maize','Kg','100','100','-20','30','10','10','0','2','3','5','0','0');
INSERT INTO raw_harvest VALUES ('900007','99999','Kigali','Gasabo','7','1','500',
  'Maize','Maize','Kg','100','100','50','30','10','500','0','100','100','100','100','100');
-- Same segment, farmer, plot and crop as CSV row 1: a duplicate
INSERT INTO raw_harvest VALUES ('900008','12001','Kigali','Gasabo','55','1','500',
  'Maize for fodder','Fodder crops','Kg','100','100','50','30','10','10','0',
  '2','3','5','0','0');
COMMIT;

-- Expected: 35,592 rows (35,584 + 8 demo rows)
SELECT COUNT(*) AS raw_rows FROM raw_harvest;
