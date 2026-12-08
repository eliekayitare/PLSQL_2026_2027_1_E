-- Phase 2.2: data profiling. Read-only: it changes nothing.
-- It MEASURES the problems in the staged EICV7 data, so the cleaning rules in
-- PKG_IMPORT are based on facts, not guesses. Each line: check, rows found.
-- Run as URUGO from the db folder:  sqlplus urugo@localhost:1521/XEPDB1 '@tests/phase2_profile.sql'
SET LINESIZE 140 PAGESIZE 100 FEEDBACK OFF
COLUMN area  FORMAT A10
COLUMN check_name FORMAT A62
COLUMN rows_found FORMAT 999,999,999

PROMPT ===== 1. Keys: duplicates and orphans (a household or person that does not exist)
SELECT 'KEYS' area, 'poverty: hhid repeated' check_name, COUNT(*) rows_found
  FROM (SELECT hhid FROM stg_poverty GROUP BY hhid HAVING COUNT(*) > 1)
UNION ALL SELECT 'KEYS', 'person: (hhid, pid) repeated', COUNT(*)
  FROM (SELECT hhid, pid FROM stg_person GROUP BY hhid, pid HAVING COUNT(*) > 1)
UNION ALL SELECT 'KEYS', 'person: hhid not in poverty file (orphan)', COUNT(*)
  FROM stg_person p WHERE NOT EXISTS (SELECT 1 FROM stg_poverty v WHERE v.hhid = p.hhid)
UNION ALL SELECT 'KEYS', 'household: hhid not in poverty file (orphan)', COUNT(*)
  FROM stg_household h WHERE NOT EXISTS (SELECT 1 FROM stg_poverty v WHERE v.hhid = h.hhid)
UNION ALL SELECT 'KEYS', 'services: (hhid, service) repeated', COUNT(*)
  FROM (SELECT hhid, s5fq0 FROM stg_services GROUP BY hhid, s5fq0 HAVING COUNT(*) > 1)
UNION ALL SELECT 'KEYS', 'vup_ds: hhid repeated', COUNT(*)
  FROM (SELECT hhid FROM stg_vup_ds GROUP BY hhid HAVING COUNT(*) > 1)
UNION ALL SELECT 'KEYS', 'vup_epw: hhid repeated', COUNT(*)
  FROM (SELECT hhid FROM stg_vup_epw GROUP BY hhid HAVING COUNT(*) > 1)
UNION ALL SELECT 'KEYS', 'nsds: hhid repeated', COUNT(*)
  FROM (SELECT hhid FROM stg_nsds GROUP BY hhid HAVING COUNT(*) > 1)
UNION ALL SELECT 'KEYS', 'transfers_in: hhid not in poverty file', COUNT(*)
  FROM stg_transfers_in t WHERE NOT EXISTS (SELECT 1 FROM stg_poverty v WHERE v.hhid = t.hhid);

PROMPT ===== 2. Types: text that is not a number (VALIDATE_CONVERSION = 0)
SELECT 'TYPES' area, 'poverty: weight / consumption not numeric' check_name, COUNT(*) rows_found
  FROM stg_poverty
 WHERE VALIDATE_CONVERSION(weight AS NUMBER) = 0 OR VALIDATE_CONVERSION(cons1 AS NUMBER) = 0
UNION ALL SELECT 'TYPES', 'person: age not numeric', COUNT(*)
  FROM stg_person WHERE VALIDATE_CONVERSION(s1q3y AS NUMBER) = 0
UNION ALL SELECT 'TYPES', 'services: hours / minutes / distance not numeric', COUNT(*)
  FROM stg_services
 WHERE VALIDATE_CONVERSION(s5fq3a AS NUMBER) = 0 OR VALIDATE_CONVERSION(s5fq3b AS NUMBER) = 0
    OR VALIDATE_CONVERSION(s5fq4 AS NUMBER) = 0;

PROMPT ===== 3. Missing values in columns UHIS needs
SELECT 'MISSING' area, 'poverty: district missing' check_name, COUNT(*) rows_found
  FROM stg_poverty WHERE district IS NULL
UNION ALL SELECT 'MISSING', 'poverty: weight missing', COUNT(*)  FROM stg_poverty WHERE weight IS NULL
UNION ALL SELECT 'MISSING', 'poverty: consumption missing', COUNT(*) FROM stg_poverty WHERE cons1 IS NULL
UNION ALL SELECT 'MISSING', 'household: water source missing', COUNT(*) FROM stg_household WHERE s5cq1 IS NULL
UNION ALL SELECT 'MISSING', 'person: sex missing', COUNT(*) FROM stg_person WHERE s1q1 IS NULL
UNION ALL SELECT 'MISSING', 'person: age missing', COUNT(*) FROM stg_person WHERE s1q3y IS NULL
-- s5fq1: 1 = not at all, 2-4 = sometimes/often/regularly, 5 = not aware of service
UNION ALL SELECT 'MISSING', 'services: travel time missing (service used)', COUNT(*)
  FROM stg_services WHERE s5fq1 IN ('2','3','4') AND s5fq3a IS NULL AND s5fq3b IS NULL
UNION ALL SELECT 'MISSING', 'services: travel time missing (service NOT used)', COUNT(*)
  FROM stg_services WHERE s5fq1 IN ('1','5') AND s5fq3a IS NULL AND s5fq3b IS NULL;

PROMPT ===== 4. Values outside the allowed range or code list
SELECT 'RANGE' area, 'poverty: district code not in LOCATION' check_name, COUNT(*) rows_found
  FROM stg_poverty p
 WHERE NOT EXISTS (SELECT 1 FROM location l
                    WHERE l.location_type = 'DISTRICT' AND l.location_code = p.district)
UNION ALL SELECT 'RANGE', 'poverty: weight <= 0', COUNT(*)
  FROM stg_poverty WHERE TO_NUMBER(weight DEFAULT NULL ON CONVERSION ERROR) <= 0
UNION ALL SELECT 'RANGE', 'poverty: household size not 1-30', COUNT(*)
  FROM stg_poverty WHERE TO_NUMBER(member DEFAULT NULL ON CONVERSION ERROR) NOT BETWEEN 1 AND 30
UNION ALL SELECT 'RANGE', 'poverty: poverty code not 1/2/3', COUNT(*)
  FROM stg_poverty WHERE poverty NOT IN ('1','2','3') OR poverty IS NULL
UNION ALL SELECT 'RANGE', 'person: age not 0-120', COUNT(*)
  FROM stg_person WHERE TO_NUMBER(s1q3y DEFAULT NULL ON CONVERSION ERROR) NOT BETWEEN 0 AND 120
UNION ALL SELECT 'RANGE', 'person: sex (s1q1) not 1/2', COUNT(*)
  FROM stg_person WHERE s1q1 NOT IN ('1','2')
UNION ALL SELECT 'RANGE', 'person: relation to head (s1q2) not 1-14', COUNT(*)
  FROM stg_person WHERE TO_NUMBER(s1q2 DEFAULT NULL ON CONVERSION ERROR) NOT BETWEEN 1 AND 14
-- travel time = hours x 60 + minutes
UNION ALL SELECT 'RANGE', 'services: travel time > 600 minutes (10 hours)', COUNT(*)
  FROM stg_services
 WHERE NVL(TO_NUMBER(s5fq3a DEFAULT NULL ON CONVERSION ERROR), 0) * 60
     + NVL(TO_NUMBER(s5fq3b DEFAULT NULL ON CONVERSION ERROR), 0) > 600
UNION ALL SELECT 'RANGE', 'services: minutes part (s5fq3b) not 0-59', COUNT(*)
  FROM stg_services WHERE TO_NUMBER(s5fq3b DEFAULT NULL ON CONVERSION ERROR) NOT BETWEEN 0 AND 59
UNION ALL SELECT 'RANGE', 'services: distance (s5fq4, metres) > 50 km', COUNT(*)
  FROM stg_services WHERE TO_NUMBER(s5fq4 DEFAULT NULL ON CONVERSION ERROR) > 50000
UNION ALL SELECT 'RANGE', 'other_exp: amount < 0', COUNT(*)
  FROM stg_other_exp WHERE TO_NUMBER(s9cq2 DEFAULT NULL ON CONVERSION ERROR) < 0;

PROMPT ===== 5. Consistency between files
SELECT 'CONSIST' area, 'household size <> persons listed in person file' check_name, COUNT(*) rows_found
  FROM stg_poverty v
 WHERE TO_NUMBER(v.member DEFAULT NULL ON CONVERSION ERROR)
       <> (SELECT COUNT(*) FROM stg_person p WHERE p.hhid = v.hhid);

PROMPT ===== 6. Outliers: consumption per adult equivalent (RWF / year)
COLUMN measure FORMAT A34
COLUMN value   FORMAT 999,999,999,990
SELECT 'minimum' measure, MIN(c) value FROM (SELECT TO_NUMBER(cons1ae DEFAULT NULL ON CONVERSION ERROR) c FROM stg_poverty)
UNION ALL SELECT 'median', MEDIAN(c) FROM (SELECT TO_NUMBER(cons1ae DEFAULT NULL ON CONVERSION ERROR) c FROM stg_poverty)
UNION ALL SELECT 'maximum', MAX(c) FROM (SELECT TO_NUMBER(cons1ae DEFAULT NULL ON CONVERSION ERROR) c FROM stg_poverty)
UNION ALL SELECT 'above Q3 + 3 x IQR (households)', COUNT(*)
  FROM (SELECT TO_NUMBER(cons1ae DEFAULT NULL ON CONVERSION ERROR) c FROM stg_poverty),
       (SELECT PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY TO_NUMBER(cons1ae DEFAULT NULL ON CONVERSION ERROR)) q1,
               PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY TO_NUMBER(cons1ae DEFAULT NULL ON CONVERSION ERROR)) q3
          FROM stg_poverty)
 WHERE c > q3 + 3 * (q3 - q1);
EXIT
