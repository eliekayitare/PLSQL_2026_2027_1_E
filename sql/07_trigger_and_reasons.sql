CREATE TABLE ext_gbif_raw (
  gbif_id                       VARCHAR2(30),
  dataset_key                   VARCHAR2(40),
  occurrence_id                 VARCHAR2(1000),
  kingdom                       VARCHAR2(255),
  phylum                        VARCHAR2(255),
  class_name                    VARCHAR2(255),
  order_name                    VARCHAR2(255),
  family                        VARCHAR2(255),
  genus                         VARCHAR2(255),
  species                       VARCHAR2(500),
  infraspecific_epithet         VARCHAR2(255),
  taxon_rank                    VARCHAR2(50),
  scientific_name               VARCHAR2(1000),
  verbatim_scientific_name      VARCHAR2(1000),
  verbatim_sci_name_authorship  VARCHAR2(500),
  country_code                  VARCHAR2(10),
  locality                      VARCHAR2(4000),
  state_province                VARCHAR2(500),
  occurrence_status             VARCHAR2(50),
  individual_count              VARCHAR2(50),
  publishing_org_key            VARCHAR2(40),
  decimal_latitude              VARCHAR2(50),
  decimal_longitude             VARCHAR2(50),
  coordinate_uncertainty_m      VARCHAR2(50),
  coordinate_precision          VARCHAR2(50),
  elevation                     VARCHAR2(50),
  elevation_accuracy            VARCHAR2(50),
  depth                         VARCHAR2(50),
  depth_accuracy                VARCHAR2(50),
  event_date                    VARCHAR2(100),
  event_day                     VARCHAR2(10),
  event_month                   VARCHAR2(10),
  event_year                    VARCHAR2(10),
  taxon_key                     VARCHAR2(30),
  species_key                   VARCHAR2(30),
  basis_of_record               VARCHAR2(50),
  institution_code              VARCHAR2(255),
  collection_code               VARCHAR2(255),
  catalog_number                VARCHAR2(500),
  record_number                 VARCHAR2(500),
  identified_by                 VARCHAR2(1000),
  date_identified               VARCHAR2(100),
  license                       VARCHAR2(100),
  rights_holder                 VARCHAR2(1000),
  recorded_by                   VARCHAR2(4000),
  type_status                   VARCHAR2(500),
  establishment_means           VARCHAR2(100),
  last_interpreted              VARCHAR2(100),
  media_type                    VARCHAR2(255),
  issue                         VARCHAR2(2000)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY raw_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY 0X'0A'
    CHARACTERSET AL32UTF8
    SKIP 1
    FIELDS TERMINATED BY 0X'09'
    MISSING FIELD VALUES ARE NULL
    (
      gbif_id CHAR(30), dataset_key CHAR(40), occurrence_id CHAR(1000),
      kingdom CHAR(255), phylum CHAR(255), class_name CHAR(255),
      order_name CHAR(255), family CHAR(255), genus CHAR(255),
      species CHAR(500), infraspecific_epithet CHAR(255), taxon_rank CHAR(50),
      scientific_name CHAR(1000), verbatim_scientific_name CHAR(1000),
      verbatim_sci_name_authorship CHAR(500), country_code CHAR(10),
      locality CHAR(4000), state_province CHAR(500), occurrence_status CHAR(50),
      individual_count CHAR(50), publishing_org_key CHAR(40),
      decimal_latitude CHAR(50), decimal_longitude CHAR(50),
      coordinate_uncertainty_m CHAR(50), coordinate_precision CHAR(50),
      elevation CHAR(50), elevation_accuracy CHAR(50), depth CHAR(50),
      depth_accuracy CHAR(50), event_date CHAR(100), event_day CHAR(10),
      event_month CHAR(10), event_year CHAR(10), taxon_key CHAR(30),
      species_key CHAR(30), basis_of_record CHAR(50), institution_code CHAR(255),
      collection_code CHAR(255), catalog_number CHAR(500), record_number CHAR(500),
      identified_by CHAR(1000), date_identified CHAR(100), license CHAR(100),
      rights_holder CHAR(1000), recorded_by CHAR(4000), type_status CHAR(500),
      establishment_means CHAR(100), last_interpreted CHAR(100),
      media_type CHAR(255), issue CHAR(2000)
    )
  )
  LOCATION ('RWST.csv')
)
REJECT LIMIT UNLIMITED;


SELECT COUNT(*) FROM ext_gbif_raw;

SELECT gbif_id, species, scientific_name, event_date FROM ext_gbif_raw 
FETCH FIRST 5 ROWS ONLY;











DROP TABLE ext_gbif_raw;

CREATE TABLE ext_gbif_raw (
  gbif_id                       VARCHAR2(30),
  dataset_key                   VARCHAR2(40),
  occurrence_id                 VARCHAR2(1000),
  kingdom                       VARCHAR2(255),
  phylum                        VARCHAR2(255),
  class_name                    VARCHAR2(255),
  order_name                    VARCHAR2(255),
  family                        VARCHAR2(255),
  genus                         VARCHAR2(255),
  species                       VARCHAR2(500),
  infraspecific_epithet         VARCHAR2(255),
  taxon_rank                    VARCHAR2(50),
  scientific_name               VARCHAR2(1000),
  verbatim_scientific_name      VARCHAR2(1000),
  verbatim_sci_name_authorship  VARCHAR2(500),
  country_code                  VARCHAR2(10),
  locality                      VARCHAR2(4000),
  state_province                VARCHAR2(500),
  occurrence_status             VARCHAR2(50),
  individual_count              VARCHAR2(50),
  publishing_org_key            VARCHAR2(40),
  decimal_latitude              VARCHAR2(50),
  decimal_longitude             VARCHAR2(50),
  coordinate_uncertainty_m      VARCHAR2(50),
  coordinate_precision          VARCHAR2(50),
  elevation                     VARCHAR2(50),
  elevation_accuracy            VARCHAR2(50),
  depth                         VARCHAR2(50),
  depth_accuracy                VARCHAR2(50),
  event_date                    VARCHAR2(100),
  event_day                     VARCHAR2(10),
  event_month                   VARCHAR2(10),
  event_year                    VARCHAR2(10),
  taxon_key                     VARCHAR2(30),
  species_key                   VARCHAR2(30),
  basis_of_record               VARCHAR2(50),
  institution_code              VARCHAR2(255),
  collection_code               VARCHAR2(255),
  catalog_number                VARCHAR2(500),
  record_number                 VARCHAR2(500),
  identified_by                 VARCHAR2(1000),
  date_identified               VARCHAR2(100),
  license                       VARCHAR2(100),
  rights_holder                 VARCHAR2(1000),
  recorded_by                   VARCHAR2(4000),
  type_status                   VARCHAR2(500),
  establishment_means           VARCHAR2(100),
  last_interpreted              VARCHAR2(100),
  media_type                    VARCHAR2(4000),   -- changed
  issue                         VARCHAR2(2000)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY raw_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY 0X'0A'
    CHARACTERSET AL32UTF8
    SKIP 1
    FIELDS TERMINATED BY 0X'09'
    MISSING FIELD VALUES ARE NULL
    (
      gbif_id CHAR(30), dataset_key CHAR(40), occurrence_id CHAR(1000),
      kingdom CHAR(255), phylum CHAR(255), class_name CHAR(255),
      order_name CHAR(255), family CHAR(255), genus CHAR(255),
      species CHAR(500), infraspecific_epithet CHAR(255), taxon_rank CHAR(50),
      scientific_name CHAR(1000), verbatim_scientific_name CHAR(1000),
      verbatim_sci_name_authorship CHAR(500), country_code CHAR(10),
      locality CHAR(4000), state_province CHAR(500), occurrence_status CHAR(50),
      individual_count CHAR(50), publishing_org_key CHAR(40),
      decimal_latitude CHAR(50), decimal_longitude CHAR(50),
      coordinate_uncertainty_m CHAR(50), coordinate_precision CHAR(50),
      elevation CHAR(50), elevation_accuracy CHAR(50), depth CHAR(50),
      depth_accuracy CHAR(50), event_date CHAR(100), event_day CHAR(10),
      event_month CHAR(10), event_year CHAR(10), taxon_key CHAR(30),
      species_key CHAR(30), basis_of_record CHAR(50), institution_code CHAR(255),
      collection_code CHAR(255), catalog_number CHAR(500), record_number CHAR(500),
      identified_by CHAR(1000), date_identified CHAR(100), license CHAR(100),
      rights_holder CHAR(1000), recorded_by CHAR(4000), type_status CHAR(500),
      establishment_means CHAR(100), last_interpreted CHAR(100),
      media_type CHAR(4000), issue CHAR(2000)   -- changed
    )
  )
  LOCATION ('RWST.csv')
)
REJECT LIMIT UNLIMITED;

SELECT COUNT(*) FROM ext_gbif_raw;





CREATE TABLE stg_gbif_raw AS
SELECT ROWNUM AS stg_row_id,
       e.*,
       SYSTIMESTAMP AS loaded_at
FROM ext_gbif_raw e;



ALTER TABLE stg_gbif_raw ADD CONSTRAINT pk_stg_gbif_raw 
PRIMARY KEY (stg_row_id);


SELECT COUNT(*) AS total_rows, COUNT(DISTINCT gbif_id) AS distinct_gbif_ids 
FROM stg_gbif_raw;




SELECT COUNT(*)                                         AS total_rows,
       COUNT(DISTINCT gbif_id)                    AS distinct_gbif_ids,
       SUM(CASE WHEN species IS NULL THEN 1 ELSE 0 END)           AS missing_species,
       SUM(CASE WHEN decimal_latitude IS NULL
                  OR decimal_longitude IS NULL THEN 1 ELSE 0 END) AS missing_coordinates,
       SUM(CASE WHEN event_date IS NULL THEN 1 ELSE 0 END)        AS missing_event_date,
       SUM(CASE WHEN individual_count IS NULL THEN 1 ELSE 0 END)  AS missing_individual_count
FROM stg_gbif_raw;








SELECT 'occurrence_status' AS field, occurrence_status AS value, COUNT(*) AS rows_count
FROM stg_gbif_raw GROUP BY occurrence_status
UNION ALL
SELECT 'basis_of_record', basis_of_record, COUNT(*) FROM stg_gbif_raw GROUP BY basis_of_record
UNION ALL
SELECT 'taxon_rank', taxon_rank, COUNT(*) FROM stg_gbif_raw GROUP BY taxon_rank
ORDER BY 1, 3 DESC;


SELECT COUNT(*) AS rows_with_coordinates,
       SUM(CASE WHEN VALIDATE_CONVERSION(decimal_latitude AS NUMBER) = 0
                  OR VALIDATE_CONVERSION(decimal_longitude AS NUMBER) = 0
                THEN 1 ELSE 0 END) AS not_numeric,
       SUM(CASE WHEN VALIDATE_CONVERSION(decimal_latitude AS NUMBER) = 1
                  AND VALIDATE_CONVERSION(decimal_longitude AS NUMBER) = 1
                  AND (TO_NUMBER(decimal_latitude)  NOT BETWEEN -2.84 AND -1.05
                    OR TO_NUMBER(decimal_longitude) NOT BETWEEN 28.86 AND 30.90)
                THEN 1 ELSE 0 END) AS outside_rwanda_box
FROM stg_gbif_raw
WHERE decimal_latitude IS NOT NULL AND decimal_longitude IS NOT NULL;








SELECT gbif_id, species, locality, state_province, decimal_latitude, decimal_longitude
FROM stg_gbif_raw
WHERE VALIDATE_CONVERSION(decimal_latitude AS NUMBER) = 1
  AND VALIDATE_CONVERSION(decimal_longitude AS NUMBER) = 1
  AND (TO_NUMBER(decimal_latitude)  NOT BETWEEN -2.84 AND -1.05
    OR TO_NUMBER(decimal_longitude) NOT BETWEEN 28.86 AND 30.90)
FETCH FIRST 15 ROWS ONLY;







WITH outside AS (
  SELECT * FROM stg_gbif_raw
  WHERE VALIDATE_CONVERSION(decimal_latitude AS NUMBER) = 1
    AND VALIDATE_CONVERSION(decimal_longitude AS NUMBER) = 1
    AND (TO_NUMBER(decimal_latitude)  NOT BETWEEN -2.84 AND -1.05
      OR TO_NUMBER(decimal_longitude) NOT BETWEEN 28.86 AND 30.90)
)
SELECT state_province, COUNT(*) AS rows_count
FROM outside GROUP BY state_province ORDER BY rows_count DESC






WITH outside AS (
  SELECT * FROM stg_gbif_raw
  WHERE VALIDATE_CONVERSION(decimal_latitude AS NUMBER) = 1
    AND VALIDATE_CONVERSION(decimal_longitude AS NUMBER) = 1
    AND (TO_NUMBER(decimal_latitude)  NOT BETWEEN -2.84 AND -1.05
      OR TO_NUMBER(decimal_longitude) NOT BETWEEN 28.86 AND 30.90)
)
SELECT decimal_latitude, decimal_longitude, COUNT(*) AS rows_count
FROM outside GROUP BY decimal_latitude, decimal_longitude
ORDER BY rows_count DESC FETCH FIRST 10 ROWS ONLY;



SELECT date_format, COUNT(*) AS rows_count
FROM (
  SELECT CASE
    WHEN event_date IS NULL THEN 'missing'
    WHEN REGEXP_LIKE(event_date, '^[0-9]{4}-[0-9]{2}-[0-9]{2}$') THEN 'YYYY-MM-DD'
    WHEN REGEXP_LIKE(event_date, '^[0-9]{4}-[0-9]{2}-[0-9]{2}T') THEN 'date with time'
    WHEN REGEXP_LIKE(event_date, '^[0-9]{4}-[0-9]{2}-[0-9]{2}/[0-9]{4}-[0-9]{2}-[0-9]{2}$') THEN 'date range'
    WHEN REGEXP_LIKE(event_date, '^[0-9]{4}-[0-9]{2}$') THEN 'year-month only'
    WHEN REGEXP_LIKE(event_date, '^[0-9]{4}$') THEN 'year only'
    ELSE 'other'
  END AS date_format
  FROM stg_gbif_raw
)
GROUP BY date_format
ORDER BY rows_count DESC;




SELECT event_date, COUNT(*) AS rows_count
FROM stg_gbif_raw
WHERE event_date IS NOT NULL
  AND NOT REGEXP_LIKE(event_date,
      '^[0-9]{4}(-[0-9]{2}(-[0-9]{2}(T.*|/[0-9]{4}-[0-9]{2}-[0-9]{2})?)?)?$')
GROUP BY event_date
ORDER BY rows_count DESC
FETCH FIRST 15 ROWS ONLY;




SELECT MIN(TO_NUMBER(event_year)) AS min_year,
       MAX(TO_NUMBER(event_year)) AS max_year,
       SUM(CASE WHEN TO_NUMBER(event_year) > EXTRACT(YEAR FROM SYSDATE) THEN 1 ELSE 0 END) AS future_years
FROM stg_gbif_raw
WHERE VALIDATE_CONVERSION(event_year AS NUMBER) = 1;



SELECT event_year, COUNT(*) AS rows_count
FROM stg_gbif_raw
WHERE VALIDATE_CONVERSION(event_year AS NUMBER) = 1
  AND TO_NUMBER(event_year) < 1900
GROUP BY event_year
ORDER BY TO_NUMBER(event_year);





SELECT COUNT(*) AS rows_with_count,
       SUM(CASE WHEN VALIDATE_CONVERSION(individual_count AS NUMBER) = 0
                THEN 1 ELSE 0 END) AS not_numeric,
       SUM(CASE WHEN VALIDATE_CONVERSION(individual_count AS NUMBER) = 1
                 AND TO_NUMBER(individual_count) <= 0
                THEN 1 ELSE 0 END) AS zero_or_negative,
       SUM(CASE WHEN VALIDATE_CONVERSION(individual_count AS NUMBER) = 1
                 AND TO_NUMBER(individual_count) > 1000
                THEN 1 ELSE 0 END) AS over_1000,
       MAX(CASE WHEN VALIDATE_CONVERSION(individual_count AS NUMBER) = 1
                THEN TO_NUMBER(individual_count) END) AS max_count
FROM stg_gbif_raw
WHERE individual_count IS NOT NULL;





SELECT gbif_id, species, individual_count, event_date, locality
FROM stg_gbif_raw
WHERE VALIDATE_CONVERSION(individual_count AS NUMBER) = 1
  AND (TO_NUMBER(individual_count) <= 0 OR TO_NUMBER(individual_count) > 1000)
ORDER BY TO_NUMBER(individual_count);


SELECT COUNT(*) AS duplicate_groups,
       SUM(cnt) AS rows_in_groups,
       SUM(cnt - 1) AS extra_rows
FROM (
  SELECT COUNT(*) AS cnt
  FROM stg_gbif_raw
  WHERE species IS NOT NULL AND event_date IS NOT NULL
    AND decimal_latitude IS NOT NULL AND decimal_longitude IS NOT NULL
    AND recorded_by IS NOT NULL
  GROUP BY species, decimal_latitude, decimal_longitude, event_date, recorded_by
  HAVING COUNT(*) > 1
);





SELECT COUNT(*) AS duplicate_groups,
       SUM(cnt) AS rows_in_groups,
       SUM(cnt - 1) AS extra_rows
FROM (
  SELECT COUNT(*) AS cnt
  FROM stg_gbif_raw
  WHERE species IS NOT NULL AND event_date IS NOT NULL
    AND decimal_latitude IS NOT NULL AND decimal_longitude IS NOT NULL
    AND recorded_by IS NOT NULL
  GROUP BY species, decimal_latitude, decimal_longitude, event_date, recorded_by
  HAVING COUNT(*) > 1
);




SELECT species, event_date,
       COUNT(*) AS rows_count,
       COUNT(DISTINCT dataset_key) AS datasets,
       COUNT(DISTINCT individual_count) AS distinct_counts
FROM stg_gbif_raw
WHERE species IS NOT NULL AND event_date IS NOT NULL
  AND decimal_latitude IS NOT NULL AND decimal_longitude IS NOT NULL
  AND recorded_by IS NOT NULL
GROUP BY species, decimal_latitude, decimal_longitude, event_date, recorded_by
HAVING COUNT(*) > 1
ORDER BY rows_count DESC
FETCH FIRST 10 ROWS ONLY;




SELECT species, event_date,
       COUNT(*) AS rows_count,
       COUNT(DISTINCT catalog_number) AS catalog_numbers
FROM stg_gbif_raw
WHERE species IS NOT NULL AND event_date IS NOT NULL
  AND decimal_latitude IS NOT NULL AND decimal_longitude IS NOT NULL
  AND recorded_by IS NOT NULL
GROUP BY species, decimal_latitude, decimal_longitude, event_date, recorded_by
HAVING COUNT(*) > 1
ORDER BY rows_count DESC
FETCH FIRST 10 ROWS ONLY;



SELECT COUNT(*) AS duplicate_groups,
       NVL(SUM(cnt - 1), 0) AS extra_rows
FROM (
  SELECT COUNT(*) AS cnt
  FROM stg_gbif_raw
  WHERE species IS NOT NULL AND event_date IS NOT NULL
    AND decimal_latitude IS NOT NULL AND decimal_longitude IS NOT NULL
    AND recorded_by IS NOT NULL
  GROUP BY species, decimal_latitude, decimal_longitude, event_date, recorded_by,
           dataset_key, NVL(catalog_number, '~'), NVL(individual_count, '~')
  HAVING COUNT(*) > 1
);



SELECT COUNT(DISTINCT species)     AS distinct_species,
       COUNT(DISTINCT species_key) AS distinct_species_keys,
       SUM(CASE WHEN species <> TRIM(species) THEN 1 ELSE 0 END) AS padded_with_spaces,
       SUM(CASE WHEN species LIKE '%  %' THEN 1 ELSE 0 END)      AS double_spaces,
       SUM(CASE WHEN species IS NOT NULL
                 AND NOT REGEXP_LIKE(species, '^[A-Z][a-z-]+ [a-z-]+') THEN 1 ELSE 0 END) AS odd_format
FROM stg_gbif_raw;

SELECT gbif_id, species FROM stg_gbif_raw
WHERE species IS NOT NULL AND NOT REGEXP_LIKE(species, '^[A-Z][a-z-]+ [a-z-]+');





-- 04_reference_data_a.sql : roles, permissions, reject reasons, demo users

INSERT INTO roles (role_name, description) VALUES
  ('VISITOR_GUIDE', 'Logs and views sightings; cannot verify or change settings');
INSERT INTO roles (role_name, description) VALUES
  ('RANGER', 'Verifies sightings and handles alerts for assigned parks');
INSERT INTO roles (role_name, description) VALUES
  ('ADMIN', 'Manages users, thresholds and data loads');

-- VISITOR_GUIDE
INSERT INTO role_permissions (role_id, action_code)
  SELECT role_id, a.code FROM roles,
    (SELECT 'LOG_SIGHTING' code FROM dual UNION ALL
     SELECT 'VIEW_SIGHTINGS' FROM dual UNION ALL
     SELECT 'ASK_QUESTION' FROM dual) a
  WHERE role_name = 'VISITOR_GUIDE';

-- RANGER (everything a guide can do, plus verify and alerts)
INSERT INTO role_permissions (role_id, action_code)
  SELECT role_id, a.code FROM roles,
    (SELECT 'LOG_SIGHTING' code FROM dual UNION ALL
     SELECT 'VIEW_SIGHTINGS' FROM dual UNION ALL
     SELECT 'ASK_QUESTION' FROM dual UNION ALL
     SELECT 'VERIFY_SIGHTING' FROM dual UNION ALL
     SELECT 'VIEW_ALERTS' FROM dual UNION ALL
     SELECT 'ACKNOWLEDGE_ALERT' FROM dual) a
  WHERE role_name = 'RANGER';

-- ADMIN (everything a ranger can do, plus settings and loads)
INSERT INTO role_permissions (role_id, action_code)
  SELECT role_id, a.code FROM roles,
    (SELECT 'LOG_SIGHTING' code FROM dual UNION ALL
     SELECT 'VIEW_SIGHTINGS' FROM dual UNION ALL
     SELECT 'ASK_QUESTION' FROM dual UNION ALL
     SELECT 'VERIFY_SIGHTING' FROM dual UNION ALL
     SELECT 'VIEW_ALERTS' FROM dual UNION ALL
     SELECT 'ACKNOWLEDGE_ALERT' FROM dual UNION ALL
     SELECT 'SET_THRESHOLD' FROM dual UNION ALL
     SELECT 'MANAGE_USERS' FROM dual UNION ALL
     SELECT 'RUN_LOAD' FROM dual UNION ALL
     SELECT 'VIEW_AUDIT' FROM dual) a
  WHERE role_name = 'ADMIN';

-- The 7 reasons used by the cleaning loader
INSERT INTO reject_reasons VALUES ('NO_SPECIES',         'Species is missing (record identified only above species level)');
INSERT INTO reject_reasons VALUES ('NO_COORDINATES',     'Latitude or longitude is missing');
INSERT INTO reject_reasons VALUES ('OUTSIDE_RWANDA',     'Coordinates fall outside the Rwanda bounding box');
INSERT INTO reject_reasons VALUES ('NO_EVENT_DATE',      'Event date is missing');
INSERT INTO reject_reasons VALUES ('IMPLAUSIBLE_YEAR',   'Event year is before 1800');
INSERT INTO reject_reasons VALUES ('COUNT_NOT_POSITIVE', 'Individual count is zero or negative');
INSERT INTO reject_reasons VALUES ('DUPLICATE_SIGHTING', 'Same species, place, date, observer and dataset already loaded');

-- Demo users (one of them INACTIVE, to prove the block works)
INSERT INTO app_users (username, full_name, role_id, status)
  SELECT 'guide1',  'Demo Guide',   role_id, 'ACTIVE'   FROM roles WHERE role_name = 'VISITOR_GUIDE';
INSERT INTO app_users (username, full_name, role_id, status)
  SELECT 'ranger1', 'Demo Ranger',  role_id, 'ACTIVE'   FROM roles WHERE role_name = 'RANGER';
INSERT INTO app_users (username, full_name, role_id, status)
  SELECT 'admin1',  'Demo Admin',   role_id, 'ACTIVE'   FROM roles WHERE role_name = 'ADMIN';
INSERT INTO app_users (username, full_name, role_id, status)
  SELECT 'ranger2', 'Former Ranger', role_id, 'INACTIVE' FROM roles WHERE role_name = 'RANGER';

COMMIT;

SELECT r.role_name, COUNT(*) AS permissions
FROM roles r JOIN role_permissions p ON p.role_id = r.role_id
GROUP BY r.role_name ORDER BY r.role_name;

























-- 04_reference_data_b.sql : parks and ranger assignments

INSERT INTO parks (park_name, designation, area_km2, min_latitude, max_latitude, min_longitude, max_longitude)
VALUES ('Akagera National Park', 'National Park', 1122, -2.450000, -1.300000, 30.550000, 30.950000);

INSERT INTO parks (park_name, designation, area_km2, min_latitude, max_latitude, min_longitude, max_longitude)
VALUES ('Volcanoes National Park', 'National Park', 160, -1.600000, -1.400000, 29.400000, 29.650000);

INSERT INTO parks (park_name, designation, area_km2, min_latitude, max_latitude, min_longitude, max_longitude)
VALUES ('Nyungwe National Park', 'National Park', 1019, -2.850000, -2.350000, 29.000000, 29.500000);

-- Gishwati-Mukura is 34 km2 in total, in two separate forests, so two boxes
-- (individual areas not confirmed, left empty)
INSERT INTO parks (park_name, designation, area_km2, min_latitude, max_latitude, min_longitude, max_longitude)
VALUES ('Gishwati Forest (Gishwati-Mukura NP)', 'National Park', NULL, -1.950000, -1.700000, 29.300000, 29.450000);

INSERT INTO parks (park_name, designation, area_km2, min_latitude, max_latitude, min_longitude, max_longitude)
VALUES ('Mukura Forest (Gishwati-Mukura NP)', 'National Park', NULL, -2.400000, -2.200000, 29.350000, 29.550000);

-- Demo ranger manages two parks
INSERT INTO user_park_assignments (user_id, park_id)
  SELECT u.user_id, p.park_id FROM app_users u, parks p
  WHERE u.username = 'ranger1'
    AND p.park_name IN ('Akagera National Park', 'Volcanoes National Park');

COMMIT;

SELECT park_name, area_km2 FROM parks ORDER BY park_name;
SELECT COUNT(*) AS assignments FROM user_park_assignments;


SELECT park_name FROM parks ORDER BY park_name;




SELECT COUNT(*) FROM parks;
SELECT COUNT(*) FROM user_park_assignments;






SELECT (SELECT COUNT(*) FROM roles)                 AS roles,
       (SELECT COUNT(*) FROM role_permissions)      AS permissions,
       (SELECT COUNT(*) FROM reject_reasons)        AS reasons,
       (SELECT COUNT(*) FROM app_users)             AS users,
       (SELECT COUNT(*) FROM parks)                 AS parks,
       (SELECT COUNT(*) FROM user_park_assignments) AS assignments
FROM dual;














CREATE OR REPLACE PACKAGE pkg_wildlife_errors AS
  e_inactive_user     EXCEPTION;
  e_not_permitted     EXCEPTION;
  e_unknown_user      EXCEPTION;
  e_invalid_sighting  EXCEPTION;
  e_load_failed       EXCEPTION;

  PRAGMA EXCEPTION_INIT(e_inactive_user,    -20001);
  PRAGMA EXCEPTION_INIT(e_not_permitted,    -20002);
  PRAGMA EXCEPTION_INIT(e_unknown_user,     -20003);
  PRAGMA EXCEPTION_INIT(e_invalid_sighting, -20004);
  PRAGMA EXCEPTION_INIT(e_load_failed,      -20005);
END pkg_wildlife_errors;
/

SELECT object_name, status FROM user_objects WHERE object_name = 'PKG_WILDLIFE_ERRORS';










-- 06_fill_datasets_species.sql

-- Datasets: one row per distinct dataset key
INSERT INTO datasets (dataset_key, publishing_org_key)
SELECT dataset_key, MIN(publishing_org_key)
FROM   stg_gbif_raw
WHERE  dataset_key IS NOT NULL
GROUP  BY dataset_key;

-- Species: one row per species key (first name wins if a name repeats)
INSERT INTO species (species_key, species_name, scientific_name, genus,
                     family_name, order_name, class_name, phylum, kingdom)
SELECT species_key, species_name, scientific_name, genus,
       family, order_name, class_name, phylum, kingdom
FROM (
  SELECT TO_NUMBER(species_key)  AS species_key,
         MIN(species)            AS species_name,
         MIN(scientific_name)    AS scientific_name,
         MIN(genus)              AS genus,
         MIN(family)             AS family,
         MIN(order_name)         AS order_name,
         MIN(class_name)         AS class_name,
         MIN(phylum)             AS phylum,
         MIN(kingdom)            AS kingdom,
         ROW_NUMBER() OVER (PARTITION BY MIN(species)
                            ORDER BY TO_NUMBER(species_key)) AS rn
  FROM   stg_gbif_raw
  WHERE  species IS NOT NULL
    AND  VALIDATE_CONVERSION(species_key AS NUMBER) = 1
  GROUP  BY TO_NUMBER(species_key)
)
WHERE rn = 1;

COMMIT;

-- Checks
SELECT (SELECT COUNT(*) FROM datasets) AS datasets,
       (SELECT COUNT(*) FROM species)  AS species,
       (SELECT COUNT(DISTINCT species) FROM stg_gbif_raw
         WHERE species IS NOT NULL)    AS names_in_staging,
       (SELECT COUNT(DISTINCT s.species) FROM stg_gbif_raw s
         WHERE s.species IS NOT NULL
           AND NOT EXISTS (SELECT 1 FROM species sp
                           WHERE sp.species_name = s.species)) AS names_missing
FROM dual







SELECT COUNT(DISTINCT species_key) AS total_keys,
       COUNT(DISTINCT CASE WHEN VALIDATE_CONVERSION(species_key AS NUMBER) = 1
                           THEN species_key END) AS valid_keys
FROM   stg_gbif_raw
WHERE  species IS NOT NULL;











SELECT species_key, species, COUNT(*) AS rows_count
FROM   stg_gbif_raw
WHERE  species IS NOT NULL
  AND  VALIDATE_CONVERSION(species_key AS NUMBER) = 0
GROUP  BY species_key, species
FETCH FIRST 10 ROWS ONLY;













-- 06b_fix_species_key.sql

DELETE FROM species;
COMMIT;

ALTER TABLE species MODIFY (species_key VARCHAR2(30));

INSERT INTO species (species_key, species_name, scientific_name, genus,
                     family_name, order_name, class_name, phylum, kingdom)
SELECT species_key, species_name, scientific_name, genus,
       family, order_name, class_name, phylum, kingdom
FROM (
  SELECT species_key,
         MIN(species)         AS species_name,
         MIN(scientific_name) AS scientific_name,
         MIN(genus)           AS genus,
         MIN(family)          AS family,
         MIN(order_name)      AS order_name,
         MIN(class_name)      AS class_name,
         MIN(phylum)          AS phylum,
         MIN(kingdom)         AS kingdom,
         ROW_NUMBER() OVER (PARTITION BY MIN(species)
                            ORDER BY species_key) AS rn
  FROM   stg_gbif_raw
  WHERE  species IS NOT NULL
    AND  species_key IS NOT NULL
  GROUP  BY species_key
)
WHERE rn = 1;

COMMIT;

SELECT (SELECT COUNT(*) FROM species)  AS species,
       (SELECT COUNT(DISTINCT species) FROM stg_gbif_raw
         WHERE species IS NOT NULL)    AS names_in_staging,
       (SELECT COUNT(DISTINCT s.species) FROM stg_gbif_raw s
         WHERE s.species IS NOT NULL
           AND NOT EXISTS (SELECT 1 FROM species sp
                           WHERE sp.species_name = s.species)) AS names_missing
FROM dual













-- 07a_trigger_and_reasons.sql

-- Trigger 1: fills record_type automatically from basis_of_record
CREATE OR REPLACE TRIGGER trg_sightings_record_type
BEFORE INSERT OR UPDATE OF basis_of_record ON sightings
FOR EACH ROW
BEGIN
  :NEW.record_type :=
    CASE
      WHEN UPPER(:NEW.basis_of_record) IN
           ('HUMAN_OBSERVATION', 'MACHINE_OBSERVATION', 'OBSERVATION')
        THEN 'OBSERVATION'
      WHEN UPPER(:NEW.basis_of_record) IN
           ('PRESERVED_SPECIMEN', 'FOSSIL_SPECIMEN', 'LIVING_SPECIMEN')
        THEN 'SPECIMEN'
      ELSE 'OTHER'
    END;
END;
/

-- Make the duplicate description match the strict rule, add the safety reason
UPDATE reject_reasons
   SET description = 'Same species, coordinates, date, observer, dataset, catalog number and count as an earlier row'
 WHERE reason_code = 'DUPLICATE_SIGHTING';

INSERT INTO reject_reasons (reason_code, description)
VALUES ('LOAD_ERROR', 'Row passed the rules but the database refused the insert');

COMMIT;

SELECT status FROM user_objects WHERE object_name = 'TRG_SIGHTINGS_RECORD_TYPE';
SELECT COUNT(*) AS reasons FROM reject_reasons;