-- Programmes. The EICV7 support modules S9D1-S9D5 map to the first five.
-- Budgets start at 0: the BUDGET_OFFICER sets them through the interface package.
INSERT INTO government_program (code, name, eicv_module)
SELECT code, name, mod FROM (
  SELECT 'VUP_DS'        code, 'VUP Direct Support'                    name, 'S9D1' mod FROM dual UNION ALL
  SELECT 'VUP_CPW',          'VUP Classic Public Works',                    'S9D2'     FROM dual UNION ALL
  SELECT 'VUP_EPW',          'VUP Expanded Public Works',                   'S9D3'     FROM dual UNION ALL
  SELECT 'NSDS',             'Nutrition Sensitive Direct Support',          'S9D4'     FROM dual UNION ALL
  SELECT 'VUP_FS',           'VUP Financial Services',                      'S9D5'     FROM dual UNION ALL
  SELECT 'MUTUELLE_SUBSIDY', 'Mutuelle de Sante contribution subsidy',      NULL       FROM dual UNION ALL
  SELECT 'WATER_ACCESS',     'Safe water connections',                      NULL       FROM dual UNION ALL
  SELECT 'ELECTRICITY_ACCESS','Grid electricity connections',               NULL       FROM dual UNION ALL
  SELECT 'DISTRICT_SERVICES', 'District service budget: health, education, water', NULL FROM dual
);
COMMIT;
