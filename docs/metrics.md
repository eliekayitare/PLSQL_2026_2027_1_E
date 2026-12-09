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

## Scenario allocation (SCENARIO_ALLOCATION, `pkg_scenario.allocate`, question Q2)

A scenario holds a budget, three **service shares** (health + education + water = 1) and
three **need weights** (poverty + health gap + WASH gap = 1). Decision D12 A.

| Metric | Formula |
|---|---|
| District need share (`need_share`) | w_poor x (district poor people / all poor people) + w_health x (district health-gap people / all) + w_water x (district WASH-gap people / all). Population-weighted counts as in V_DISTRICT_NEED. The 30 shares add up to 1 |
| Group amount | budget x share of the group, rounded (below) |
| District amount (`amount_rwf`) | group amount x district need share, rounded (below). 30 districts x 3 groups = 90 amounts |

**Rounding: largest remainder (Hamilton's method)**, used twice (budget to the 3 groups,
then each group to the 30 districts): round every exact amount down to a whole franc, then
give the francs left over, one each, to the amounts that lost the biggest fraction (ties:
group name, then district id). The amounts therefore add up to the budget **exactly**;
`allocate` checks it and refuses otherwise (R3, -20103). Tested on 10,000,000,000 and
1,000,001 RWF: difference 0.

**What the scenario values change (a property of D12 A):** every group uses the same
district share, so a district's total is budget x its need share, whatever the service
shares are. Changing the **service shares** (health 30 % -> 40 %) moves money between
budget lines inside every district, not between districts. Only the **need weights** move
money between districts. Q2 is therefore answered by two comparisons: A vs B (shares) and
A vs C (weights).

| Workflow step | Who | Allowed when | Error otherwise |
|---|---|---|---|
| create, update, allocate, submit | active ANALYST (R5) | update/allocate: DRAFT only (R6) | -20012, -20106 |
| approve, reject | another active ANALYST (four-eyes) | SUBMITTED | -20023, -20024 |
| new_version | active ANALYST | not DRAFT; copies values, next version number, `parent_id` = source | -20024 |

**Rank is not money.** `need_rank` (Q1) compares **rates**: how badly off the average
person in the district is. The allocation follows **counts**: how many people are in need.
A populous district with a medium rate can receive more than a small district with the
highest rate (first run, 10 billion RWF: Nyagatare, rank 6, 718.4 M; Gisagara, rank 1,
505.4 M). The budget serves people, not districts.

### First results (8 Dec 2026, 10,000,000,000 RWF)
- A (health 30 %) vs B (health 40 %): every district total unchanged; health amounts x 4/3
  everywhere, education and water lower.
- A vs C (weights 0.6 poverty / 0.2 / 0.2): Rubavu +20.1 %, Rusizi +17.8 %, Nyamagabe
  +11.2 %; Gatsibo -13.5 %, Kirehe -13.7 %, Muhanga -13.1 %.
- Workflow: creator's own approval refused (-20023); change of an approved scenario
  refused (-20106); new_version gave a DRAFT v2 with parent_id = v1.

## Mutuelle simulator (`pkg_mutuelle.simulate`, question Q3, rule R4)

A pipelined table function: a "what if" that stores nothing (one audit row per call).
Inputs: the contribution per person for each consumption quintile (default
MUTUELLE_CONTRIBUTION_PP for all five) and the most the government pays per household
(default and maximum MAX_SUBSIDY_PER_HH; above it: R4, -20104).

| Metric (per district, weighted households) | Formula |
|---|---|
| contribution | tier of the household's quintile x `hh_size` |
| can pay | AFFORDABILITY_THRESHOLD x GREATEST(`capacity_to_pay_rwf`, 0): nothing below the food poverty line |
| gap | GREATEST(contribution - can pay, 0) |
| `priced_out` | gap > 0. With a flat 3,000 RWF it equals the D11 rule of V_DISTRICT_NEED (1,594 sample households, 10.5 % of households) |
| `covered_by_subsidy` | 0 < gap <= subsidy offered |
| `still_priced_out` | gap > subsidy offered: the household does not enrol and pays nothing |
| `subsidy_cost_rwf` | SUM(weight x gap) over covered households: the government pays exactly the gap |
| `revenue_rwf` | SUM(weight x (contribution - gap)) over enrolled households (gap <= subsidy) |

Assumptions: households that can afford it all enrol; a priced-out household that the
subsidy does not cover does not enrol. Tiers by quintile in the demo are **example
values**, not the official Mutuelle categories.

First result (8 Dec 2026, flat 3,000 RWF): 343,816 households priced out (10.5 %). A
subsidy of up to 30,000 RWF per household covers 341,411 of them for about 3,563 million
RWF a year, and revenue rises from 35,338 to 37,003 million because more households enrol;
2,403 large households remain priced out.

What each subsidy level buys (flat 3,000 RWF per person): up to 5,000 RWF covers 92,934
households for 215 M; 10,000 covers 182,659 for 885 M; 20,000 covers 298,162 (87 %) for
2,568 M; 30,000 covers 341,411 (99.3 %) for 3,563 M. Diminishing returns: the last
households are the poorest and largest. Example tiers by quintile (0 / 2,000 / 3,000 /
5,000 / 7,000) price **no** household out and raise revenue to 46,060 M without any
subsidy: every household priced out at a flat 3,000 is in quintile 1. Most priced out
(flat 3,000): Rubavu 20.6 %, Nyamasheke 20.1 %, Nyanza 20.0 %.

## Support compared with need (views V_HOUSEHOLD_SUPPORT, V_SUPPORT_BY_QUINTILE, V_SUPPORT_VS_NEED, question Q5)

"Support" = the four transfers Q5 names: VUP Direct Support, VUP Classic and Expanded
Public Works, NSDS (a household is supported when it receives at least one). VUP Financial
Services is shown apart: a loan is not a transfer. Counts are **households** (`weight`),
the unit programmes target. Measures follow the World Bank ASPIRE definitions.

| Metric | Formula |
|---|---|
| `coverage_pct` (quintile) | supported households / households of the quintile |
| `share_of_support_pct` | supported households of the quintile / all supported households |
| `poor_covered_pct` | poor households supported / poor households |
| `exclusion_error_pct` | 100 - `poor_covered_pct`: poor households with no support |
| `inclusion_error_pct` | non-poor supported households / supported households |
| `need_share_pct`, `support_share_pct` | district share of Rwanda's poor households, and of its supported households |
| `support_to_need` | `support_share_pct` / `need_share_pct`; below 1 = under-served |
| `underserved_rank` | 1 = lowest `support_to_need` |

Limits: (1) programmes target by Ubudehe category, not by EICV consumption, so the errors
measure the distance between two definitions of "poor", not only mistakes; (2) EICV
consumption is measured **after** transfers, so support can lift a household above the
poverty line and make it look "not poor"; (3) only 1,888 sample households receive support
(about 60 per district, 8 in Kicukiro), so district results are indicative.

First results (8 Dec 2026): coverage falls from 14.5 % (quintile 1) to 2.6 % (quintile 5),
but quintile 2 receives slightly more of the support (25.2 %) than quintile 1 (24.1 %).
14.7 % of poor households are supported (exclusion error 85.3 %); 65.7 % of supported
households are not poor. Most under-served: Nyagatare (6.76 % of poor households, 1.55 %
of support, ratio 0.23), Kamonyi 0.33, Rwamagana 0.34. Most over-served: Gicumbi 4.41.

## Infrastructure (view V_INFRASTRUCTURE_GAP, `pkg_infrastructure.rank_connections`, question Q4)

| Metric | Formula |
|---|---|
| `no_water_households` | SUM(weight) of households **not piped into the dwelling or compound** (`s5cq1` not 1, 2): no household connection. Public-tap users count, unlike the water gap of Q1 |
| `no_grid_households` | SUM(weight) of households with `grid_electricity` = 'N' (`s5cq14` 2 or 4) |
| `*_poor` | the same, counting only poor households |
| cost per connection | SERVICE_COST, PER_CONNECTION, the latest `valid_from` not in the future. D13: water 20,000 RWF (WASAC connection fee), electricity 56,000 RWF (REG meter fee): **assumptions** from a web search, Dec 2026, unverified; minimum fees without pipes, poles or extensions |
| project | the unserved households of one district for one service (30 x 2 = 60) |
| `full_cost_rwf` | unserved households x cost per connection |
| `poor_per_million_rwf` | ranking value: 1,000,000 x poor unserved / full cost = poor households reached per million RWF |
| funding (greedy) | in order of the ranking value: FUNDED while the whole project fits, then PARTIAL (FLOOR(budget left / cost) connections), then NOT_FUNDED |
| `poor_reached` | poor unserved x funded / unserved (in proportion for a partial project) |

Why poor households per franc: with one price per connection, *households* per franc is the
same in every district (1 / cost), so it cannot rank districts. The greedy is the
**fractional knapsack** algorithm, optimal when projects may be funded in part. It is a
PL/SQL loop because each decision depends on the budget left by the decisions before it.

First result (8 Dec 2026, 10,000,000,000 RWF, BOTH): Nyamagabe, Rusizi, Nyamasheke, Nyanza
and Rubavu water funded in full, Gisagara water in part; 499,999 households connected,
about 218,000 of them poor; 0 RWF left. With BOTH, all water projects rank before any
electricity project, because a water connection is 2.8 times cheaper.

## Poverty forecast (POVERTY_HISTORY, `pkg_forecast`, views V_FORECAST_ACCURACY and V_DISTRICT_FORECAST, trigger T6)

**Data (D17).** Published district poverty rates (% of the population below the poverty line).
EICV7 introduced a **new poverty line**, and NISR re-modelled EICV5 on it. Rates on the two
lines cannot be compared, so they are two series and never meet in one calculation:

| Series | Rounds (mid-year) | Source | Precision |
|---|---|---|---|
| `OLD_2014` | EICV3 (2011), EICV4 (2014) | EICV4 Poverty Profile, Tables C3 and 8 | as published (0.1) |
| `OLD_2014` | EICV5 (2017) | EICV5 Poverty Profile, Figure 8: the bars are vector shapes in the PDF; their heights were converted with the scale that turns the EICV4 bars of the same chart back into Table 8 (mean error 0.15, max 0.5 point) | about ±0.5 point |
| `NEW_2024` | EICV5 re-modelled (2017), EICV7 (2024) | EICV7 Poverty Profile, Annex B | as published (0.1) |

`mid_year` is the year in which most of the fieldwork fell. Our own EICV7 national rate
(27.37 %) matches NISR Table A9.23 (27.36 %).

| Metric | Formula |
|---|---|
| step | (y3 − y2) / (y2 − y1): how many "gaps between rounds" ahead the forecast is |
| `LINEAR` | p3 = p2 + (p2 − p1) × step: the same number of points every year |
| `RELATIVE_CHANGE` | p3 = p2 × (p2 / p1)^step: the same percentage change every year; never below 0 |
| limits | both forecasts are kept between 0 and 100, rounded to 0.01 |
| backtest | old line: EICV3 and EICV4 predict EICV5 (already known) for each district |
| `backtest_error` | \|forecast − actual\| for one district, in percentage points |
| MAE | mean of the 30 errors; **the method with the lower MAE is selected** |
| RMSE | √(mean of the squared errors): punishes large misses more |
| benchmark `NO_CHANGE` | EICV4 used as the forecast of EICV5; not a method, the bar a method must beat |
| forecast | new line: EICV5 re-modelled (2017) and EICV7 (2024) give 2027 (D18), both methods; the selected one is used |
| `fall_per_year` | (rate 2024 − forecast 2027) / 3, in points per year; positive = improving |
| T6 alert (D19) | CRITICAL if forecast 2027 > rate 2024; WARNING if `fall_per_year` < FORECAST_STALL_PP_YEAR (0.5) |

Results (9 Dec 2026): MAE `LINEAR` 12.22 points (RMSE 15.52), `RELATIVE_CHANGE` 10.94
(13.59): **RELATIVE_CHANGE is selected**. But the benchmark "no change" has MAE 5.07: **both
methods are worse than assuming nothing changes.** Poverty fell fast from 2011 to 2014 and then
stalled from 2014 to 2017 (the EICV5 report finds the change not statistically significant),
and district samples are small, so a trend from two rounds mostly extends sampling noise.
The forecast therefore shows **direction, not a reliable number**. On the new line all 30
districts fell from 2017 to 2024, so no district is forecast to rise; with RELATIVE_CHANGE, five
are flagged as stalling (falling less than 0.5 point a year): Nyanza, Ngoma, Burera, Kicukiro,
Nyarugenge.

## Ask UHIS (phase 8, `PKG_ASK`, `PKG_ASK_DATA`)

| Metric | Definition |
|---|---|
| data area | one of 7 fixed areas chosen by the model (CLASSIFY prompt); NONE = refused without a second model call |
| facts | the live data of that area as JSON, read at the moment of the question, role-filtered (officer: own district only) |
| narrowing (D24) | named districts → only those rows; `sort_by` a numeric column → the top 5 by that column (`order` highest/lowest), district + that column only; unknown names/columns ignored |
| refused | `AI_QUERY_LOG.refused` = 'Y': area NONE, a role that may not see the area, or Ollama failed |
| model accuracy | answers containing the right district(s) **and** the exact value(s) from the live data, out of the 4 graded questions of `tests/phase8_checks.sql` (greatest need, worst water, compare Huye/Musanze, officer's own water gap) |
| latency | seconds per answer on this laptop's CPU (qwen2.5:3b, Q4, `num_ctx` 8192): two model calls |

Measured 9 Dec 2026 (qwen2.5:3b, temperature 0):
- **Prompts v1, the whole 30-row table sent:** 3 of 4 right in one run, and the
  wrong answers were plausible. "Greatest need" once gave Gisagara with Nyamagabe's index (0.3232)
  and "8th"; "worst water" named the 2nd district; the officer's "my district" was not
  recognised. The **same prompt gave different answers on different runs**: on CPU even
  temperature 0 is not fully repeatable.
- **Highest/lowest per column added to the 30 rows:** worse (the model read "highest need_rank =
  30" as the greatest need).
- **Prompts v2 + narrowing (D24):** routing (area, districts, column, direction) right in every
  run; ranking and comparison answers right and repeated identically over 2 runs; the
  officer question routed correctly 3 of 3 after the water/connection wording.
- **Latency:** first call about 20 s (model loading, hence `warm_up`), then about 20 to 45 s per
  answered question; a refusal needs one model call only.

Lesson: a small local model is reliable at **choosing** (area, names, a column) but not at
**reading** 30 rows or finding a maximum, so the database does the reading and computing and
the model only phrases the result. Every answer stays checkable against `facts_used` in
`AI_QUERY_LOG`.
