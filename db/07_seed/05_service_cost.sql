-- Unit costs for Q4 (D13). ASSUMPTIONS: fees found by a student web search in December 2026,
-- not verified against an official tariff document. They are MINIMUM fees: pipes, poles and
-- network extensions cost more, so Q4 gives the minimum cost of connecting the unserved.
-- A BUDGET_OFFICER replaces them by adding a row with a later valid_from.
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
