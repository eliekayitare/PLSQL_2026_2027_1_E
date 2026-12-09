-- Default limits used by the rules and triggers: the ONE place to change a rule live.
-- Values marked is_assumption = 'Y' are not official figures; the source note says so.
INSERT INTO scenario_parameter (param_name, param_value, unit, source_note, is_assumption)
SELECT n, v, u, s, a FROM (
  SELECT 'CATASTROPHIC_HEALTH_SHARE' n, 0.10 v, 'ratio' u,
         'Health spending above 10% of consumption (WHO SDG 3.8.2 threshold)' s, 'N' a FROM dual UNION ALL
  SELECT 'AFFORDABILITY_THRESHOLD',   0.05, 'ratio',
         'Mutuelle contribution above 5% of capacity to pay = cannot afford (assumption)', 'Y' FROM dual UNION ALL
  SELECT 'MUTUELLE_CONTRIBUTION_PP',  3000, 'RWF/person/year',
         'Mutuelle contribution per person (assumption, to be confirmed with RSSB)', 'Y' FROM dual UNION ALL
  SELECT 'MAX_SUBSIDY_PER_HH',        30000, 'RWF/household/year',
         'Rule R4: maximum subsidy per household (assumption)', 'Y' FROM dual UNION ALL
  SELECT 'BUDGET_ALERT_SHARE',        0.90, 'ratio',
         'Trigger T4: alert when 90% of a programme''s budget is committed by approved scenarios', 'Y' FROM dual UNION ALL
  SELECT 'FORECAST_STALL_PP_YEAR',    0.5, 'points/year',
         'Trigger T6: warn when a district''s forecast poverty falls by less than 0.5 points a year (assumption, D19)', 'Y' FROM dual UNION ALL
  SELECT 'WATER_GAP_MINUTES',         30, 'minutes',
         'Water gap when the round trip to water takes more than 30 minutes (JMP basic service)', 'N' FROM dual UNION ALL
  SELECT 'HEALTH_GAP_MINUTES',        60, 'minutes',
         'Health gap when the nearest health facility is more than 60 minutes away (assumption)', 'Y' FROM dual UNION ALL
  SELECT 'FOOD_POVERTY_LINE_AE',      356432, 'RWF/adult eq/year',
         'NISR EICV7 extreme (food) poverty line, January 2024 prices (Extreme_line, poverty file)', 'N' FROM dual
);
COMMIT;
