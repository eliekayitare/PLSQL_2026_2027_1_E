
CREATE TABLE province_aliases (
  raw_name       VARCHAR2(100) NOT NULL,
  province_name  VARCHAR2(30)  NOT NULL,
  CONSTRAINT pk_province_aliases PRIMARY KEY (raw_name),
  CONSTRAINT ck_province_name CHECK (province_name IN
    ('Kigali City', 'Eastern Province', 'Western Province',
     'Northern Province', 'Southern Province', 'Outside Rwanda', 'Unknown'))
);

INSERT ALL
  INTO province_aliases VALUES ('est', 'Eastern Province')
  INTO province_aliases VALUES ('iburasirazuba', 'Eastern Province')
  INTO province_aliases VALUES ('iburasirasuba', 'Eastern Province')
  INTO province_aliases VALUES ('east province', 'Eastern Province')
  INTO province_aliases VALUES ('eastern', 'Eastern Province')
  INTO province_aliases VALUES ('estern province', 'Eastern Province')
  INTO province_aliases VALUES ('ouest', 'Western Province')
  INTO province_aliases VALUES ('iburengerazuba', 'Western Province')
  INTO province_aliases VALUES ('western province', 'Western Province')
  INTO province_aliases VALUES ('rutsiro', 'Western Province')
  INTO province_aliases VALUES ('nord', 'Northern Province')
  INTO province_aliases VALUES ('amajyaruguru', 'Northern Province')
  INTO province_aliases VALUES ('majyaruguru', 'Northern Province')
  INTO province_aliases VALUES ('northern province', 'Northern Province')
  INTO province_aliases VALUES ('burera', 'Northern Province')
  INTO province_aliases VALUES ('gicumbi', 'Northern Province')
  INTO province_aliases VALUES ('sud', 'Southern Province')
  INTO province_aliases VALUES ('amajyepfo', 'Southern Province')
  INTO province_aliases VALUES ('amajvepfo', 'Southern Province')
  INTO province_aliases VALUES ('southern province', 'Southern Province')
  INTO province_aliases VALUES ('ville de kigali', 'Kigali City')
  INTO province_aliases VALUES ('umujyi wa kigali', 'Kigali City')
  INTO province_aliases VALUES ('umujwi wa kigali', 'Kigali City')
  INTO province_aliases VALUES ('kigali city', 'Kigali City')
  INTO province_aliases VALUES ('kagera', 'Outside Rwanda')
  INTO province_aliases VALUES ('kisoro', 'Outside Rwanda')
  INTO province_aliases VALUES ('unknown', 'Unknown')
  INTO province_aliases VALUES ('other', 'Unknown')
  INTO province_aliases VALUES ('south-east plateau', 'Unknown')
SELECT 1 FROM dual;

COMMIT;

CREATE OR REPLACE VIEW ai_sightings_clean AS
SELECT s.sighting_id,
       sp.species_name,
       sp.class_name,
       sp.family_name,
       NVL(p.park_name, 'Outside the parks')  AS park_name,
       s.event_date,
       EXTRACT(YEAR  FROM s.event_date)       AS event_year,
       EXTRACT(MONTH FROM s.event_date)       AS event_month,
       s.date_precision,
       NVL(pa.province_name, 'Unknown')       AS province,
       s.latitude,
       s.longitude,
       s.individual_count,
       s.verification_status,
       CASE WHEN ps.species_id IS NOT NULL THEN 'YES' ELSE 'NO' END AS is_protected
FROM   sightings s
JOIN   species sp ON sp.species_id = s.species_id
LEFT JOIN parks p ON p.park_id = s.park_id
LEFT JOIN protected_species ps ON ps.species_id = s.species_id
LEFT JOIN province_aliases pa ON pa.raw_name = LOWER(TRIM(s.state_province))
WHERE  s.record_type = 'OBSERVATION';

CREATE OR REPLACE VIEW ai_province_summary AS
SELECT province,
       COUNT(*)                     AS sightings,
       COUNT(DISTINCT species_name) AS species
FROM   ai_sightings_clean
GROUP  BY province;

SELECT province, sightings, species FROM ai_province_summary ORDER BY sightings DESC;