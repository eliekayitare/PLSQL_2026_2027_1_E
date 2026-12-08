-- Phase 4.4 (Q4): the two connection costs (a fresh install gets them from the seed).
-- Run ONCE, as URUGO, from the db folder:  sqlplus urugo@localhost:1521/XEPDB1 '@migrate/phase4_04_service_cost.sql'
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
SET FEEDBACK ON
-- the same INSERT as 07_seed/05_service_cost.sql (written out here: calling a file through
-- a relative path can fail with SP2-0310, which WHENEVER SQLERROR does not catch)
INSERT INTO service_cost (service_category_id, cost_type, amount_rwf, source_note, is_assumption, valid_from)
SELECT c.service_category_id, 'PER_CONNECTION', x.amount, x.note, 'Y', DATE '2026-12-01'
  FROM (SELECT 'DRINKING_WATER' code, 20000 amount,
               'WASAC new water connection fee (IremboGov); web search Dec 2026, unverified; excludes pipes and fittings' note
          FROM dual UNION ALL
        SELECT 'GRID_ELECTRICITY', 56000,
               'REG standard meter connection fee; web search Dec 2026, unverified; excludes poles and extensions'
          FROM dual) x
  JOIN service_category c ON c.code = x.code;
COMMIT;
SELECT c.code, s.amount_rwf, s.is_assumption FROM service_cost s
  JOIN service_category c ON c.service_category_id = s.service_category_id ORDER BY c.code;
EXIT
