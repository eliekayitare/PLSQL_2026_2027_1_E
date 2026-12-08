# UHIS metrics

Every number UHIS shows is defined here: what it means, how it is calculated, which
EICV7 columns it comes from, which limit it uses, and the decision behind it
(decisions D1-D7: `data_quality.md`; D8-D13: below). Limits live in `SCENARIO_PARAMETER`
(`scenario_id IS NULL` = default), so a limit can be changed without changing code.

| Limit (SCENARIO_PARAMETER) | Value | Source | Assumption? |
|---|---:|---|---|
| WATER_GAP_MINUTES | 30 | WHO/UNICEF JMP "basic" drinking water service: round trip of 30 minutes or less | no |
| HEALTH_GAP_MINUTES | 60 | UHIS choice: one hour to the nearest health facility | yes |
| CATASTROPHIC_HEALTH_SHARE | 0.10 | WHO / World Bank SDG 3.8.2: out-of-pocket health spending above 10% of consumption | no |
| FOOD_POVERTY_LINE_AE | 356,432 RWF | NISR EICV7 extreme (food) poverty line per adult equivalent per year, January 2024 prices (`Extreme_line`) | no |
| MUTUELLE_CONTRIBUTION_PP | 3,000 RWF | Mutuelle de Sante contribution per person per year; to be confirmed with RSSB | yes |
| AFFORDABILITY_THRESHOLD | 0.05 | UHIS choice: the contribution may take at most 5% of capacity to pay | yes |

## Household metrics (VULNERABILITY_ASSESSMENT, `pkg_assessment.assess_households`)

One row per household (15,054). Recomputed in one `INSERT ... SELECT`, so a changed
limit gives a new result at the next run.

| Metric | Definition | Formula and source columns | Decision |
|---|---|---|---|
| `poor_flag` | The household is poor | 1 when `poverty_status` is EXTREME_POOR or POOR (NISR `poverty` 1 or 2) | NISR classification, unchanged |
| `water_gap` | No basic drinking water service | 1 when the main source (`s5cq1`) is unimproved (7 unprotected spring, 9 unprotected well, 12 river, 13 lake, 99 other), **or** the round trip (`s5cq2b`) is above WATER_GAP_MINUTES. Piped into the dwelling or compound (1, 2) is on the premises: 0 minutes. A missing time for any other source counts as a gap | D8: JMP "basic" service |
| `sanitation_gap` | No improved toilet | 1 unless the toilet (`s5cq25`) is flush to sewer, septic tank or pit (1-3), VIP (4), pit latrine with slab (5) or composting (6) | D9: JMP improved sanitation |
| WASH gap | Water or sanitation gap | GREATEST(`water_gap`, `sanitation_gap`) | D9: counts as one need, "water and sanitation" |
| `health_gap` | Health care is far | 1 when the nearest of hospital, health centre and health post (`s5fq3a` x 60 + `s5fq3b`, services 9-11) is more than HEALTH_GAP_MINUTES away | D10 |
| `health_spend_rwf` | Out-of-pocket health spending per year | Sum of HEALTH expenditure **without item 71** (insurance premiums are not out-of-pocket, WHO). S8A1 items 66-76 (12 months) + S8A2 items 55-65 x 13 (4 weeks) | D5, D6 |
| `is_catastrophic` | Catastrophic health spending | Y when `health_spend_rwf` > CATASTROPHIC_HEALTH_SHARE x `consumption` (nominal, per year) | WHO SDG 3.8.2 |
| `capacity_to_pay_rwf` | What is left after basic food needs, per year | (`real_cons_ae` - FOOD_POVERTY_LINE_AE) x `adult_equiv`. `real_cons_ae` = NISR `sol_jan`, the measure NISR compares with its poverty lines. Zero or negative = the household is below the food line (exactly the 628 extreme-poor households) | D11: WHO capacity-to-pay idea |
| `affordability_ratio` | Share of capacity to pay the Mutuelle would take | MUTUELLE_CONTRIBUTION_PP x `hh_size` / `capacity_to_pay_rwf`; NULL when capacity <= 0; capped at 9999.9999 | D11 |
| priced out (view) | Cannot afford the Mutuelle | capacity <= 0 **or** `affordability_ratio` > AFFORDABILITY_THRESHOLD | D11 |
| `need_score` | Neutral need of the household, 0 to 1 | (`poor_flag` + `health_gap` + WASH gap) / 3, equal weights; scenarios set their own weights | D12 |
| `needs_review` | Result should be checked by a person | Y when no health travel time is known (none of the 3 health services used, 489 households), the household is a consumption outlier (D4) or has no real consumption | D10 |

## District metrics (view V_DISTRICT_NEED, question Q1)

All rates are **population-weighted**: each household counts `weight x hh_size` people,
the same way NISR computes the poverty rate (27.37% nationally). A rate reads "share of
the district's people who live in a household with this need".

| Column | Formula |
|---|---|
| `households`, `people` | SUM(`weight`), SUM(`weight` x `hh_size`) |
| `poor_people`, `health_gap_people`, `wash_gap_people` | SUM(people x flag): the number of people with the need |
| `*_pct` | 100 x SUM(people x flag) / SUM(people) |
| `need_index` | (poor share + health gap share + WASH gap share) / 3, equal weights, 0 to 1 |
| `need_rank` | 1 = the district with the highest `need_index` |

### First results and limits (8 Dec 2026)

Rwanda, population-weighted: poor 27.37 % (equals the import, so the assessment reads the
data correctly), no basic water service 37.33 %, no improved toilet 4.88 %, more than 60
minutes from a health facility 8.02 %, catastrophic health spending 1.03 %. 984 households
need review (no health time, or consumption outlier).

Limits:
- Sanitation is likely **under**-estimated: EICV7 does not say whether a toilet is shared,
  and JMP does not count a shared toilet as a basic service.
- The WASH gap is driven mostly by the 30-minute water rule: many households use an improved
  source that is too far away.
- Health travel time exists only for services a household uses; 489 households use none of
  the three health services, get no health gap and are flagged for review (D10).
