-- Phase 4.4 (Q5): does current support reach the poorest, and which districts are
-- under-served relative to need? Read-only views, from the imported support records.
-- Run as URUGO from the db folder:  sqlplus urugo@localhost:1521/XEPDB1 '@run_support.sql'
SET FEEDBACK OFF LINESIZE 200 PAGESIZE 100
COLUMN district FORMAT A14
COLUMN measure  FORMAT A50

PROMPT ===== 1. Rwanda: targeting of the four transfers (VUP DS, CPW, EPW, NSDS), households
SELECT 'poor households that receive support (coverage)' AS measure,
       ROUND(100 * SUM(weight * poor_flag * supported) / SUM(weight * poor_flag), 1) AS pct
  FROM v_household_support
UNION ALL
SELECT 'exclusion error: poor households with no support',
       ROUND(100 - 100 * SUM(weight * poor_flag * supported) / SUM(weight * poor_flag), 1)
  FROM v_household_support
UNION ALL
SELECT 'inclusion error: supported households not poor',
       ROUND(100 * SUM(weight * (1 - poor_flag) * supported) / SUM(weight * supported), 1)
  FROM v_household_support;

PROMPT ===== 2. Coverage by consumption quintile (1 = poorest 20 %), % of households
SELECT quintile AS q, sample_supported AS sample, supported, coverage_pct, share_of_support_pct,
       vup_ds_pct, vup_cpw_pct, vup_epw_pct, nsds_pct, vup_fs_pct AS loans_fs_pct
  FROM v_support_by_quintile ORDER BY quintile;

PROMPT ===== 3. The 10 most under-served districts (support share / need share; below 1 = under-served)
SELECT underserved_rank AS rk, district, sample_supported AS sample, poor_households,
       poor_covered_pct, exclusion_error_pct AS excl_pct, inclusion_error_pct AS incl_pct,
       need_share_pct, support_share_pct, support_to_need
  FROM v_support_vs_need WHERE underserved_rank <= 10 ORDER BY underserved_rank;

PROMPT ===== 4. Districts receiving the most support compared with need
SELECT underserved_rank AS rk, district, sample_supported AS sample,
       need_share_pct, support_share_pct, support_to_need
  FROM v_support_vs_need WHERE underserved_rank >= 26 ORDER BY underserved_rank DESC;
EXIT
