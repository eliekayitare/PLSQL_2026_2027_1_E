-- Q5: does current support reach the poorest, and which districts are under-served?
-- "Support" = the four transfers Q5 names: VUP Direct Support, VUP Classic and Expanded
-- Public Works, NSDS. VUP Financial Services (loans) is shown apart: a loan is not a transfer.
-- Counts are HOUSEHOLDS (weight), the unit programmes target. Definitions: docs/metrics.md

-- 1. One row per household: which programmes it receives
CREATE OR REPLACE VIEW v_household_support AS
SELECT h.household_id, h.location_id, h.quintile, h.weight,
       CASE WHEN h.poverty_status IN ('EXTREME_POOR', 'POOR') THEN 1 ELSE 0 END AS poor_flag,
       MAX(CASE WHEN p.code = 'VUP_DS'  THEN 1 ELSE 0 END) AS vup_ds,
       MAX(CASE WHEN p.code = 'VUP_CPW' THEN 1 ELSE 0 END) AS vup_cpw,
       MAX(CASE WHEN p.code = 'VUP_EPW' THEN 1 ELSE 0 END) AS vup_epw,
       MAX(CASE WHEN p.code = 'NSDS'    THEN 1 ELSE 0 END) AS nsds,
       MAX(CASE WHEN p.code = 'VUP_FS'  THEN 1 ELSE 0 END) AS vup_fs,
       MAX(CASE WHEN p.code IN ('VUP_DS', 'VUP_CPW', 'VUP_EPW', 'NSDS') THEN 1 ELSE 0 END) AS supported
  FROM household h
  LEFT JOIN beneficiary_support b ON b.household_id = h.household_id
  LEFT JOIN government_program  p ON p.program_id   = b.program_id
 GROUP BY h.household_id, h.location_id, h.quintile, h.weight, h.poverty_status;

-- 2. By consumption quintile (1 = poorest 20 %): does support reach the poorest?
CREATE OR REPLACE VIEW v_support_by_quintile AS
SELECT quintile,
       COUNT(*)                                                     AS sample_households,
       SUM(supported)                                               AS sample_supported,
       ROUND(SUM(weight))                                           AS households,
       ROUND(SUM(weight * supported))                               AS supported,
       ROUND(100 * SUM(weight * supported) / SUM(weight), 1)        AS coverage_pct,
       -- of all supported households in Rwanda, the share in this quintile
       ROUND(100 * SUM(weight * supported) / SUM(SUM(weight * supported)) OVER (), 1) AS share_of_support_pct,
       ROUND(100 * SUM(weight * vup_ds)  / SUM(weight), 1)          AS vup_ds_pct,
       ROUND(100 * SUM(weight * vup_cpw) / SUM(weight), 1)          AS vup_cpw_pct,
       ROUND(100 * SUM(weight * vup_epw) / SUM(weight), 1)          AS vup_epw_pct,
       ROUND(100 * SUM(weight * nsds)    / SUM(weight), 1)          AS nsds_pct,
       ROUND(100 * SUM(weight * vup_fs)  / SUM(weight), 1)          AS vup_fs_pct
  FROM v_household_support
 GROUP BY quintile;

-- 3. By district: support compared with need (poor households)
CREATE OR REPLACE VIEW v_support_vs_need AS
WITH d AS (
  SELECT location_id,
         COUNT(*)                                  AS sample_households,
         SUM(supported)                            AS sample_supported,
         SUM(weight)                               AS households,
         SUM(weight * poor_flag)                   AS poor,
         SUM(weight * supported)                   AS supported,
         SUM(weight * poor_flag * supported)       AS poor_supported,
         SUM(weight * (1 - poor_flag) * supported) AS nonpoor_supported
    FROM v_household_support
   GROUP BY location_id
), shares AS (
  SELECT d.*,
         poor      / SUM(poor)      OVER () AS need_share,      -- share of Rwanda's poor households
         supported / SUM(supported) OVER () AS support_share    -- share of Rwanda's supported households
    FROM d
)
SELECT l.location_id                                              AS district_id,
       l.name                                                     AS district,
       pr.name                                                    AS province,
       s.sample_households, s.sample_supported,
       ROUND(s.households)                                        AS households,
       ROUND(s.poor)                                              AS poor_households,
       ROUND(s.supported)                                         AS supported_households,
       ROUND(100 * s.poor_supported / NULLIF(s.poor, 0), 1)       AS poor_covered_pct,
       ROUND(100 - 100 * s.poor_supported / NULLIF(s.poor, 0), 1) AS exclusion_error_pct,
       ROUND(100 * s.nonpoor_supported / NULLIF(s.supported, 0), 1) AS inclusion_error_pct,
       ROUND(100 * s.need_share, 2)                               AS need_share_pct,
       ROUND(100 * s.support_share, 2)                            AS support_share_pct,
       ROUND(s.support_share / NULLIF(s.need_share, 0), 2)        AS support_to_need,
       -- 1 = the most under-served district (lowest support compared with need)
       RANK() OVER (ORDER BY s.support_share / NULLIF(s.need_share, 0)) AS underserved_rank
  FROM shares s
  JOIN location l  ON l.location_id  = s.location_id
  JOIN location pr ON pr.location_id = l.parent_id;

COMMENT ON TABLE v_household_support   IS 'Q5: programmes received per household';
COMMENT ON TABLE v_support_by_quintile IS 'Q5: support coverage by consumption quintile';
COMMENT ON TABLE v_support_vs_need     IS 'Q5: support compared with need per district (docs/metrics.md)';
