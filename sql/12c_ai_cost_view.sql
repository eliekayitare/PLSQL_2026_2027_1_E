-- 12c_ai_cost_view.sql  Let "Ask your system" answer questions about repair costs.
-- Run in the wildlife connection (F5). Only strikes where a repair cost was reported (> 0).
-- About 1.5% of strikes have a cost, so the answers say "reported" costs.

CREATE OR REPLACE VIEW v_ai_repair_costs AS
SELECT strike_year,
       airport_name,
       state,
       species_name,
       COUNT(*)          AS strikes_with_cost,
       SUM(cost_repairs) AS total_cost_usd
FROM   v_strike_facts
WHERE  cost_repairs > 0
GROUP  BY strike_year, airport_name, state, species_name;

-- The AI user may read it, like the other 6 views (now 7)
GRANT SELECT ON v_ai_repair_costs TO ai_reader;

-- Check: total reported repair cost and the 3 most expensive species
SELECT SUM(strikes_with_cost) AS strikes, SUM(total_cost_usd) AS total_usd FROM v_ai_repair_costs;

SELECT species_name, SUM(total_cost_usd) AS total_usd
FROM   v_ai_repair_costs
GROUP  BY species_name
ORDER  BY total_usd DESC
FETCH FIRST 3 ROWS ONLY;
