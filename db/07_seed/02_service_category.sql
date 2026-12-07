-- The 15 basic services of EICV7 section 5F (codes from the s5fq0 value labels) + grid electricity.
INSERT INTO service_category (code, name, service_group, eicv_service_code)
SELECT code, name, grp, eicv FROM (
  SELECT 'DRINKING_WATER'    code, 'Main drinking/clean water source' name, 'WATER'     grp,  1 eicv FROM dual UNION ALL
  SELECT 'FOOD_MARKET',          'Food market / shop',                    'MARKET',     2 FROM dual UNION ALL
  SELECT 'PRODUCE_MARKET',       'Market for selling farm produce',       'MARKET',     3 FROM dual UNION ALL
  SELECT 'TRANSPORT_STAGE',      'Public transport stage',                'TRANSPORT',  4 FROM dual UNION ALL
  SELECT 'ALL_WEATHER_ROAD',     'All-weather road',                      'TRANSPORT',  5 FROM dual UNION ALL
  SELECT 'PRE_PRIMARY',          'Pre-primary school',                    'EDUCATION',  6 FROM dual UNION ALL
  SELECT 'PRIMARY_SCHOOL',       'Primary school',                        'EDUCATION',  7 FROM dual UNION ALL
  SELECT 'SECONDARY_SCHOOL',     'Secondary school',                      'EDUCATION',  8 FROM dual UNION ALL
  SELECT 'DISTRICT_HOSPITAL',    'District hospital',                     'HEALTH',     9 FROM dual UNION ALL
  SELECT 'HEALTH_CENTRE',        'Health centre',                         'HEALTH',    10 FROM dual UNION ALL
  SELECT 'HEALTH_POST',          'Health post',                           'HEALTH',    11 FROM dual UNION ALL
  SELECT 'SECTOR_OFFICE',        'Sector office',                         'ADMIN',     12 FROM dual UNION ALL
  SELECT 'CELL_OFFICE',          'Cell office',                           'ADMIN',     13 FROM dual UNION ALL
  SELECT 'INTERNET_SERVICE',     'Internet services',                     'DIGITAL',   14 FROM dual UNION ALL
  SELECT 'SECRETARIAL_SERVICE',  'Secretarial services',                  'DIGITAL',   15 FROM dual UNION ALL
  SELECT 'GRID_ELECTRICITY',     'Connection to the electricity grid',    'ENERGY',  NULL FROM dual
);
COMMIT;
